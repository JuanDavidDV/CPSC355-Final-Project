// combat.asm - combat loop, boss fight and upgrades (Sergio)
//
// PUBLIC FUNCTIONS
//   combat_run(x0 = player ptr, x1 = enemy ptr)  -> w0 = 1 player won, 0 player lost
//       Shows and decrements the global enemy_count (map.asm): the enemies left on
//       this floor, counting the one being fought. Main loops while enemy_count > 0.
//   combat_boss_run(x0 = player ptr)             -> w0 = 1 player won, 0 player lost
//   combat_choose_upgrade(x0 = player ptr)       -> w0 = 1 (weapon) or 2 (armor)
//
// HEAL LIMITS
//   Floors 1 and 2 share ONE pool of MAX_HEALS heals. The counter (heals_left) keeps
//   its value from one fight to the next. The boss fight has its own 3 potions.
//   The pool refills by itself for a new game ("Play again" in main): after a defeat,
//   and whenever combat_run sees the floor number go DOWN (floors only go up inside
//   one game, so a lower floor means map_init started a new game).
//
// ROUTINES FROM OTHER FILES THAT THIS FILE CALLS
//   player.asm (Dennis):  damage_player(x0 = player, w2 = damage)
//                         heal_player(x0 = player, w3 = amount)
//                         increase_damage(x0 = player, w2 = amount)
//                         increase_max_health(x0 = player, w2 = amount)
//   enemy.asm  (Olivia):  damage_enemy(x0 = enemy, w2 = damage)   // halves damage if enemy is defending
//                         enemy_defend(x0 = enemy)
//   map.asm    (Juan):    rng_range(w0 = n) -> w0 = random 0..n-1
//                         enemy_count (global word) = enemies left on this floor
//
// Health is read straight from the structs with PLAYER_HEALTH / ENEMY_HEALTH
// (offsets come from player.inc and enemy.inc), so no extra getter routines are needed.

define(fp, x29)     // frame pointer
define(lr, x30)     // link register

.include "player.inc"
.include "enemy.inc"
.include "boss.inc"

.equ ACTION_ATTACK,       1
.equ ACTION_DEFEND,       2 
.equ ACTION_HEAL,         3
.equ HEAL_AMOUNT,         20     // TODO: agree on the final value with the group
.equ ENEMY_DEFEND_CHANCE, 4      // enemy defends when rng_range(4) == 0 (1 in 4 turns)
.equ MAX_HEALS,           7      // heals the player has for floors 1 and 2 together
.equ UPGRADE_DAMAGE,      10     // Stronger weapon: +10 damage
.equ UPGRADE_MAX_HEALTH,  20     // Tougher armor: +20 max HP

    .data
    .balign 4
player_defending: .word 0        // 1 if the player defended this turn (halves enemy damage)
    .global heals_left                   // main.asm reads this, so it must be visible to the linker
heals_left:       .word MAX_HEALS    // heals left for floors 1 and 2 (kept between fights)
last_floor_seen:  .word 0            // floor of the previous fight, used to spot a new game

msg_start:      .asciz "\n=== COMBAT START ===\n"
fmt_status:     .asciz "\nPlayer HP: %d/%d | Attack: %d | Enemy HP: %d/%d\n"
msg_menu:       .asciz "[1] Attack  [2] Defend  [3] Heal\nChoose an action: "
fmt_int:        .asciz "%d"
fmt_char:       .asciz "%c"
fmt_status2:    .asciz "Healing potions left: %d/%d | Enemies left: %d\n"
msg_invalid:    .asciz "Invalid choice. Please type a number from the list.\n"
msg_no_heals:   .asciz "You have no healing potions left! Choose another action.\n"
fmt_enemies_left: .asciz "Enemies left on this floor: %d\n"
msg_attack:     .asciz "You attack!\n"
msg_enemy_guard: .asciz "The enemy is guarding, so your attack is halved!\n"
fmt_player_hit:  .asciz "You hit the enemy for %d damage.\n"
msg_defend:     .asciz "You brace for the next hit.\n"
msg_heal:       .asciz "You drink a healing potion.\n"
fmt_enemy_hit:  .asciz "The enemy hits you for %d damage!\n"
msg_enemy_def:  .asciz "The enemy raises its guard.\n"
msg_win:        .asciz "\nThe enemy falls. Victory!\n"
msg_lose:       .asciz "\nYou have fallen... Game over.\n"

// upgrade menu
msg_upgrade_menu: .ascii "\n=== CHOOSE ONE UPGRADE ===\n"
                  .ascii "[1] Stronger weapon (+10 DMG)\n"
                  .asciz "[2] Tougher armor (+20 max HP)\nYour choice: "
fmt_got_weapon:   .asciz "Your weapon grows stronger! Attack is now %d.\n"
fmt_got_armor:    .asciz "Your armor is tougher! Max HP is now %d.\n"

// messages for the boss fight (same wording as boss.asm where possible)
msg_boss_intro:     .asciz "\n=====================================\n  THE DUNGEON LORD blocks your way!\n=====================================\n"
fmt_boss_status:    .asciz "\nPlayer HP: %d/%d | Attack: %d | Potions: %d/%d | Boss HP: %d/%d\n"
msg_boss_blocks:    .asciz "The boss is defending, your attack is halved!\n"
fmt_boss_player_atk: .asciz "You attack for %d damage! Boss HP: %d -> %d\n"
fmt_boss_player_heal: .asciz "You drink a potion. Potions left: %d\n"
msg_no_potions:     .asciz "You have no potions left! Choose another action.\n"
msg_boss_win:       .asciz "\n*** VICTORY! The Dungeon Lord falls. You conquered the dungeon! ***\n"
msg_boss_lose:      .asciz "\n*** DEFEAT. The Dungeon Lord stands over you... GAME OVER ***\n"

.text

// ---------------------------------------------------------------
// combat_run(x0 = player ptr, x1 = enemy ptr) -> w0 = 1 win / 0 lose
// ---------------------------------------------------------------
define(player_reg, x19)                 // player struct pointer
define(enemy_reg, x20)                  // enemy struct pointer

alloc = -(16 + 2 * 8) & -16             // frame pointer + link register, x19 and x20
dealloc = -alloc

.global combat_run

combat_run:
    stp fp, lr, [sp, alloc]!
    mov fp, sp
    stp x19, x20, [fp, 16]

    mov player_reg, x0
    mov enemy_reg, x1

    ldr x1, =current_floor              // a lower floor than last time = a new game started
    ldr w1, [x1]
    ldr x2, =last_floor_seen
    ldr w3, [x2]
    cmp w1, w3
    b.ge cr_same_game
    ldr x4, =heals_left                 // new game: all heals are back
    mov w5, #MAX_HEALS
    str w5, [x4]
cr_same_game:
    str w1, [x2]                        // remember this floor for the next fight

    ldr x0, =msg_start
    bl printf

combat_loop:
    mov x0, player_reg
    mov x1, enemy_reg
    bl display_status

    mov x0, player_reg
    mov x1, enemy_reg
    bl player_turn

    ldrh w0, [enemy_reg, #ENEMY_HEALTH]
    cmp w0, #0
    b.eq combat_win                     // enemy is dead

    mov x0, player_reg
    mov x1, enemy_reg
    bl enemy_turn

    ldrh w0, [player_reg, #PLAYER_HEALTH]
    cmp w0, #0
    b.eq combat_lose                    // player is dead
    b combat_loop

combat_win:
    ldr x0, =msg_win
    bl printf

    ldr x1, =enemy_count                // one enemy less on this floor (never below 0)
    ldr w2, [x1]
    cmp w2, #0
    b.le cw_show
    sub w2, w2, #1
    str w2, [x1]
cw_show:
    ldr x0, =fmt_enemies_left
    mov w1, w2
    bl printf

    mov w0, #1
    b combat_end

combat_lose:
    ldr x0, =msg_lose
    bl printf

    ldr x1, =heals_left                 // the game is over: the next game starts with all heals
    mov w2, #MAX_HEALS
    str w2, [x1]
    ldr x1, =last_floor_seen
    str wzr, [x1]

    mov w0, #0

combat_end:
    ldp x19, x20, [fp, 16]
    ldp fp, lr, [sp], dealloc
    ret

// display_status(x0 = player ptr, x1 = enemy ptr)

alloc = -(16 + 0 * 8) & -16             // frame pointer + link register only
dealloc = -alloc

display_status:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    ldrh w4, [x1, #ENEMY_HEALTH]        // read enemy values before x1 is reused
    ldrh w5, [x1, #ENEMY_MAX_HEALTH]
    ldrh w3, [x0, #PLAYER_DAMAGE]       // player's attack strength
    ldrh w2, [x0, #PLAYER_MAX_HEALTH]
    ldrh w1, [x0, #PLAYER_HEALTH]
    ldr x0, =fmt_status
    bl printf

    ldr x1, =heals_left
    ldr w1, [x1]                        // heals the player still has
    mov w2, #MAX_HEALS
    ldr x3, =enemy_count
    ldr w3, [x3]                        // enemies left on this floor (map.asm)
    ldr x0, =fmt_status2
    bl printf

    ldp fp, lr, [sp], dealloc
    ret

// read_choice(x0 = prompt text, w1 = highest valid choice) -> w0 = 1..w1
// Prints the prompt, reads a number and asks again until it is from 1 to w1.

define(scan_ok_reg, w19)                // value returned by scanf
define(prompt_reg, x20)                 // prompt text
define(max_reg, w21)                    // highest valid choice

alloc = -(16 + 3 * 8 + 8) & -16         // fp/lr, x19-x21, scanf slots (number at 40, character at 44)
dealloc = -alloc

read_choice:
    stp fp, lr, [sp, alloc]!
    mov fp, sp
    stp x19, x20, [fp, 16]
    str x21, [fp, 32]

    mov prompt_reg, x0
    mov max_reg, w1

rc_ask:
    mov x0, prompt_reg
    bl printf

    ldr x0, =fmt_int
    add x1, fp, #40                     // scanf stores the number here
    bl scanf                            // w0 = 1 ok, 0 not a number, -1 end of input
    cmp w0, #0
    b.lt rc_eof
    mov scan_ok_reg, w0

rc_flush:                               // drop the rest of the input line, one character at a time
    ldr x0, =fmt_char
    add x1, fp, #44                     // scanf stores the character here
    bl scanf                            // w0 = 1 if a character was read, otherwise end of input
    cmp w0, #1
    b.ne rc_flushed                     // end of input: stop flushing
    ldrb w0, [fp, 44]
    cmp w0, #10                         // newline?
    b.ne rc_flush
rc_flushed:

    cmp scan_ok_reg, #1
    b.ne rc_bad                         // the player did not type a number

    ldr w0, [fp, 40]
    cmp w0, #1
    b.lt rc_bad
    cmp w0, max_reg
    b.gt rc_bad
    b rc_done

rc_bad:
    ldr x0, =msg_invalid
    bl printf
    b rc_ask

rc_eof:                                 // no more input at all: quit the game
    mov w0, #1
    bl exit

rc_done:
    ldr x21, [fp, 32]
    ldp x19, x20, [fp, 16]
    ldp fp, lr, [sp], dealloc
    ret

// player_turn(x0 = player ptr, x1 = enemy ptr)

define(hp_before_reg, w21)              // enemy HP before the player's attack

alloc = -(16 + 3 * 8) & -16             // frame pointer + link register, x19 to x21 (40, rounded up to 48)
dealloc = -alloc

player_turn:
    stp fp, lr, [sp, alloc]!
    mov fp, sp
    stp x19, x20, [fp, 16]
    str x21, [fp, 32]

    mov player_reg, x0
    mov enemy_reg, x1

    ldr x1, =player_defending           // the defend flag only lasts one turn
    str wzr, [x1]

pt_ask:
    ldr x0, =msg_menu
    mov w1, #3
    bl read_choice                      // w0 = action 1..3

    cmp w0, #ACTION_HEAL
    b.ne pt_dispatch                    // only healing needs a heal left
    ldr x1, =heals_left
    ldr w1, [x1]
    cmp w1, #0
    b.gt pt_dispatch
    ldr x0, =msg_no_heals
    bl printf
    b pt_ask

pt_dispatch:
    cmp w0, #ACTION_ATTACK
    b.eq pt_attack
    cmp w0, #ACTION_DEFEND
    b.eq pt_defend
    b pt_heal

pt_attack:
    ldr x0, =msg_attack
    bl printf
    ldrb w1, [enemy_reg, #ENEMY_DEFENDING]  // 1 if the enemy raised its guard last turn
    cmp w1, #0
    b.eq pt_hit
    ldr x0, =msg_enemy_guard            // tell the player that the attack will be halved
    bl printf
pt_hit:
    ldrh hp_before_reg, [enemy_reg, #ENEMY_HEALTH]  // enemy HP before the hit
    mov x0, enemy_reg
    ldrh w2, [player_reg, #PLAYER_DAMAGE]
    bl damage_enemy                     // enemy.asm applies defense and updates its own HP
    ldrh w2, [enemy_reg, #ENEMY_HEALTH] // enemy HP after the hit
    sub w1, hp_before_reg, w2           // damage that was really dealt
    ldr x0, =fmt_player_hit
    bl printf
    b pt_done

pt_defend:
    ldr x0, =msg_defend
    bl printf
    ldr x1, =player_defending
    mov w2, #1
    str w2, [x1]
    b pt_done

pt_heal:
    ldr x0, =msg_heal
    bl printf
    ldr x1, =heals_left                 // use up one of the shared heals
    ldr w2, [x1]
    sub w2, w2, #1
    str w2, [x1]
    mov x0, player_reg
    mov w3, #HEAL_AMOUNT
    bl heal_player

pt_done:
    ldr x21, [fp, 32]
    ldp x19, x20, [fp, 16]
    ldp fp, lr, [sp], dealloc
    ret


// enemy_turn(x0 = player ptr, x1 = enemy ptr)
// The enemy defends 1 turn in ENEMY_DEFEND_CHANCE, otherwise it attacks.

define(dmg_reg, w21)                    // damage the enemy deals this turn

alloc = -(16 + 3 * 8) & -16             // frame pointer + link register, x19 to x21 (40, rounded up to 48)
dealloc = -alloc

enemy_turn:
    stp fp, lr, [sp, alloc]!
    mov fp, sp
    stp x19, x20, [fp, 16]
    str x21, [fp, 32]

    mov player_reg, x0
    mov enemy_reg, x1

    mov w0, #ENEMY_DEFEND_CHANCE
    bl rng_range                        // w0 = 0 .. ENEMY_DEFEND_CHANCE-1
    cmp w0, #0
    b.eq et_defend

    ldrh dmg_reg, [enemy_reg, #ENEMY_DAMAGE]
    ldr x1, =player_defending
    ldr w1, [x1]
    cmp w1, #0
    b.eq et_apply
    lsr dmg_reg, dmg_reg, #1            // the player defended: half damage
et_apply:
    ldr x0, =fmt_enemy_hit
    mov w1, dmg_reg
    bl printf

    mov x0, player_reg
    mov w2, dmg_reg                     // damage_player expects the damage in w2
    bl damage_player
    b et_done

et_defend:
    ldr x0, =msg_enemy_def
    bl printf
    mov x0, enemy_reg
    bl enemy_defend                     // sets the flag; damage_enemy halves the next hit

et_done:
    ldr x21, [fp, 32]
    ldp x19, x20, [fp, 16]
    ldp fp, lr, [sp], dealloc
    ret

// ===============================================================
// BOSS FIGHT
// ===============================================================
// The boss struct has 4-byte fields (boss.inc), unlike the enemy and player
// structs (2-byte fields), so the boss gets its own loop and reads its health
// with ldr instead of ldrh.
//
// Routines from boss.asm (Parsa) that this part calls. Both must be .global:
//   boss_init(x0 = boss struct ptr)
//   boss_turn(x0 = boss ptr, x1 = player ptr, w2 = 1 if the player defended)
//
// Boss fight rules (taken from boss.inc): the player has START_POTIONS potions,
// each one heals PLAYER_HEAL_AMOUNT. Defending halves the next boss hit
// (but not Dragon Fire). The boss defending halves the player's next attack.

// ---------------------------------------------------------------
// display_boss_status(x0 = player ptr, x1 = boss ptr, w2 = potions left)
// ---------------------------------------------------------------
alloc = -(16 + 0 * 8) & -16             // frame pointer + link register only
dealloc = -alloc

display_boss_status:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    mov w4, w2                          // %d = potions left
    mov w5, #START_POTIONS              // %d = potions at the start (3/3)
    ldr w6, [x1, #BOSS_HEALTH]          // boss values first, x1 is reused below
    ldr w7, [x1, #BOSS_MAX_HEALTH]
    ldrh w3, [x0, #PLAYER_DAMAGE]       // player's attack strength
    ldrh w2, [x0, #PLAYER_MAX_HEALTH]
    ldrh w1, [x0, #PLAYER_HEALTH]
    ldr x0, =fmt_boss_status
    bl printf

    ldp fp, lr, [sp], dealloc
    ret

// ---------------------------------------------------------------
// combat_boss_run(x0 = player ptr) -> w0 = 1 win / 0 lose
// The boss struct lives on this function's stack frame.
// ---------------------------------------------------------------
define(boss_reg, x20)                   // boss struct pointer (points into this frame)
define(potions_reg, w21)                // potions the player has left
define(action_reg, w22)                 // action chosen, later reused for the attack damage

.equ BOSS_OFF, 48                       // where the boss struct starts inside the frame

alloc = -(16 + 2 * 16 + BOSS_SIZE) & -16    // fp/lr, x19-x22, boss struct (72, rounded up to 80)
dealloc = -alloc

    .global combat_boss_run
combat_boss_run:
    stp fp, lr, [sp, alloc]!
    mov fp, sp
    stp x19, x20, [fp, 16]
    stp x21, x22, [fp, 32]

    mov player_reg, x0
    add boss_reg, fp, #BOSS_OFF
    mov x0, boss_reg
    bl boss_init

    mov potions_reg, #START_POTIONS

    ldr x0, =msg_boss_intro
    bl printf

boss_loop:
    mov x0, player_reg
    mov x1, boss_reg
    mov w2, potions_reg
    bl display_boss_status

boss_ask:
    ldr x0, =msg_menu
    mov w1, #3
    bl read_choice                      // w0 = 1..3
    mov action_reg, w0
    cmp action_reg, #ACTION_HEAL
    b.ne boss_act                       // only healing needs a potion
    cmp potions_reg, #0
    b.gt boss_act
    ldr x0, =msg_no_potions
    bl printf
    b boss_ask

boss_act:
    ldr x1, =player_defending           // the defend flag only lasts one turn
    str wzr, [x1]

    cmp action_reg, #ACTION_ATTACK
    b.eq boss_attack
    cmp action_reg, #ACTION_DEFEND
    b.eq boss_defend

    // heal
    mov x0, player_reg
    mov w3, #PLAYER_HEAL_AMOUNT
    bl heal_player                      // heal_player expects the amount in w3
    sub potions_reg, potions_reg, #1
    ldr x0, =fmt_boss_player_heal
    mov w1, potions_reg
    bl printf
    b boss_after_player

boss_defend:
    ldr x0, =msg_defend
    bl printf
    ldr x1, =player_defending
    mov w2, #1
    str w2, [x1]
    b boss_after_player

boss_attack:
    ldrh action_reg, [player_reg, #PLAYER_DAMAGE]   // action_reg now holds the damage
    ldr w1, [boss_reg, #BOSS_DEFENDING]
    cmp w1, #0
    b.eq boss_hit
    ldr x0, =msg_boss_blocks
    bl printf
    lsr action_reg, action_reg, #1      // the boss was defending: half damage
boss_hit:
    ldr w2, [boss_reg, #BOSS_HEALTH]    // boss HP before the hit
    sub w3, w2, action_reg
    cmp w3, #0
    b.ge boss_hit_store
    mov w3, #0                          // boss HP never goes below 0
boss_hit_store:
    str w3, [boss_reg, #BOSS_HEALTH]
    str wzr, [boss_reg, #BOSS_DEFENDING]    // the guard only blocks one attack
    ldr x0, =fmt_boss_player_atk
    mov w1, action_reg
    bl printf                           // w2 = HP before, w3 = HP after

boss_after_player:
    ldr w0, [boss_reg, #BOSS_HEALTH]
    cmp w0, #0
    b.le boss_win                       // boss is dead, it does not get a turn

    mov x0, boss_reg
    mov x1, player_reg
    ldr x2, =player_defending
    ldr w2, [x2]
    bl boss_turn                        // boss picks and performs its action

    ldrh w0, [player_reg, #PLAYER_HEALTH]
    cmp w0, #0
    b.eq boss_lose                      // player is dead
    b boss_loop

boss_win:
    ldr x0, =msg_boss_win
    bl printf
    mov w0, #1
    b boss_end

boss_lose:
    ldr x0, =msg_boss_lose
    bl printf
    mov w0, #0

boss_end:
    ldp x21, x22, [fp, 32]
    ldp x19, x20, [fp, 16]
    ldp fp, lr, [sp], dealloc
    ret


// ===============================================================
// UPGRADES
// ===============================================================
// combat_choose_upgrade(x0 = player ptr) -> w0 = 1 (weapon) or 2 (armor)
// Main calls this once after each cleared floor. The player picks one:
//   [1] Stronger weapon (+10 DMG)   -> increase_damage(player, 10)
//   [2] Tougher armor   (+20 max HP) -> increase_max_health(player, 20)
// Both functions are Dennis's (player.asm) and take the amount in w2.
// Note: Tougher armor raises MAX HP only. Current HP is not changed here.

define(choice_reg, w20)                 // 1 = weapon, 2 = armor

alloc = -(16 + 2 * 8) & -16             // frame pointer + link register, x19 and x20
dealloc = -alloc

    .global combat_choose_upgrade
combat_choose_upgrade:
    stp fp, lr, [sp, alloc]!
    mov fp, sp
    stp x19, x20, [fp, 16]

    mov player_reg, x0

    ldr x0, =msg_upgrade_menu
    mov w1, #2
    bl read_choice                      // w0 = 1 or 2
    mov choice_reg, w0

    cmp choice_reg, #1
    b.ne cu_armor

    mov x0, player_reg                  // Stronger weapon
    mov w2, #UPGRADE_DAMAGE
    bl increase_damage
    ldrh w1, [player_reg, #PLAYER_DAMAGE]
    ldr x0, =fmt_got_weapon
    bl printf
    b cu_done

cu_armor:
    mov x0, player_reg                  // Tougher armor
    mov w2, #UPGRADE_MAX_HEALTH
    bl increase_max_health
    ldrh w1, [player_reg, #PLAYER_MAX_HEALTH]
    ldr x0, =fmt_got_armor
    bl printf

cu_done:
    mov w0, choice_reg
    ldp x19, x20, [fp, 16]
    ldp fp, lr, [sp], dealloc
    ret