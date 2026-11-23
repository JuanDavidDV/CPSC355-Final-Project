// boss.asm - APP -Final boss battle in Dungeon Battle (AArch64).
//
// Public function:
//   start_boss_battle
//      Input : x0 points to the player struct (In player.inc).
//      Return: w0 = 1 if the player wins, 0 if the player is defeated.
//
// The fight is turn based. The battle runs one turn at a time.
// During each round:
//   1. Player chooses to ATTACK, DEFEND or HEAL.
//   2. If the boss is still alive, it takes its turn and boss acts:
//        - every 3rd turn: DRAGON FIRE special attack (a special attack that deals double damage
//          and cannot be blocked also ignores the player's defense [armorer if added to the game]).
//        - Otherwise the boss randomly attacks, defends, or heal (heal only if hurt and heals remain).
//   3.  The current status is showed and the fight continues until either the player or the boss reaches 0 HP.
//
// Uses from other files: This file also uses functions from other modules, including 
// damage_player() and heal_player() from player.asm, and rng_range() from map.asm.

define(fp, x29)                         // frame pointer (Keeps track of the current stack frame).
define(lr, x30)                         // link register (Stores the return address when calling functions).

.include "player.inc"                    // Contains the player struct layout.
.include "boss.inc"                     // Contains boss stats, struct offsets and balance values.

.extern printf
.extern scanf
.extern getchar
.extern exit
.extern damage_player
.extern heal_player
.extern rng_range

        .section .rodata
msg_intro:      .asciz "\n=====================================\n  THE DUNGEON LORD blocks your way!\n=====================================\n"
fmt_status:     .asciz "\n--- STATUS ---\nPlayer HP: %d/%d   Attack: %d\nBoss HP:   %d/%d\n"
msg_menu:       .asciz "\n[1] ATTACK\n[2] DEFEND\n[3] HEAL\n"
fmt_prompt:     .asciz "Choose your action (1-3): "
fmt_int:        .asciz "%d"
msg_invalid:    .asciz "Invalid choice. Please type 1, 2 or 3.\n"
msg_no_potions: .asciz "You have no heals left! Choose another action.\n"

msg_boss_blocks:  .asciz "The boss is defending, your attack is halved!\n"
fmt_player_atk:   .asciz "PLAYER: ATTACK (%d damage) -> BOSS HP: %d -> %d\n"
msg_player_def:   .asciz "PLAYER: DEFEND -> you brace for the next hit\n"
fmt_player_heal:  .asciz "PLAYER: HEAL -> PLAYER HP: %d -> %d (heals left: %d)\n"

msg_halved:       .asciz "You are defending, the hit is halved!\n"
fmt_boss_atk:     .asciz "BOSS: ATTACK (%d damage) -> PLAYER HP: %d -> %d\n"
fmt_boss_special: .asciz "BOSS: DRAGON FIRE (%d damage, cannot be blocked!) -> PLAYER HP: %d -> %d\n"
msg_boss_def:     .asciz "BOSS: DEFEND -> the boss raises its guard\n"
fmt_boss_heal:    .asciz "BOSS: HEAL -> BOSS HP: %d -> %d\n"

msg_victory:    .asciz "\n*** VICTORY! The Dungeon Lord falls. You conquered the dungeon! ***\n"
msg_defeat:     .asciz "\n*** DEFEAT. The Dungeon Lord stands over you... GAME OVER ***\n"

        .text

//=====================================
// boss_init
// Purpose : Set up the boss with its starting stats before the fight begins.
// Inputs  : x0 = pointer to the boss struct       Outputs: none
// Overwrites: w1  (Uses w1 as a temporary register while storing the initial values.)
//=====================================

        .global boss_init
boss_init:
        mov     w1, #BOSS_START_HEALTH
        str     w1, [x0, #BOSS_HEALTH]
        str     w1, [x0, #BOSS_MAX_HEALTH]
        mov     w1, #BOSS_START_DAMAGE
        str     w1, [x0, #BOSS_DAMAGE]
        str     wzr, [x0, #BOSS_DEFENDING]
        mov     w1, #BOSS_START_HEALS
        str     w1, [x0, #BOSS_HEALS_LEFT]
        str     wzr, [x0, #BOSS_TURN]
        ret

//=====================================
// show_status
// Purpose : print the current health and stats for both the player and the boss.
// Inputs  : x0 = player pointer    x1 = boss pointer     Outputs: none
// Overwrites: x0 - x6  (Uses registers x0 through x6 while preparing the values for printf.)
//=====================================

alloc = -(16 + 0 * 8) & -16            // to save frame pointer + link register only.
dealloc = -alloc

show_status:
        stp     fp, lr, [sp, alloc]!
        mov     fp, sp

        ldr     w5, [x1, #BOSS_HEALTH]          // Load boss stats first, x1 is reused below.
        ldr     w6, [x1, #BOSS_MAX_HEALTH]
        ldrh    w1, [x0, #PLAYER_HEALTH]
        ldrh    w2, [x0, #PLAYER_MAX_HEALTH]
        ldrh    w3, [x0, #PLAYER_DAMAGE]
        mov     w4, w5                          // %d = boss health. (Pass boss HP to printf).
        mov     w5, w6                          // %d = boss max health (Pass boss max HP to printf).
        ldr     x0, =fmt_status
        bl      printf

        ldp     fp, lr, [sp], dealloc
        ret

//=====================================
// flush_boss_line
// Purpose : Clear any leftover characters from the input buffer until a newline is found.
// =====================================

alloc = -(16 + 0 * 8) & -16
dealloc = -alloc

flush_boss_line:
        stp     fp, lr, [sp, alloc]!
        mov     fp, sp
fbl_loop:
        bl      getchar                      // w0 = next character, -1 at end of input (Read one character at a time.)
        cmp     w0, #10                      // Stop when we reach a newline.
        b.eq    fbl_done
        cmp     w0, #-1                      // stop if end of input is reached.
        b.ne    fbl_loop
fbl_done:
        ldp     fp, lr, [sp], dealloc
        ret

//=====================================
// get_player_action
// Purpose : show the menu, read a valid choice and the action menu, keep asking until the player enters a valid choice.
// Inputs  : none           Outputs: w0 = 1 (attack), 2 (defend) or 3 (heal)
//=====================================

define(scan_ok_reg, w19)                // Stores scanf's and value returned by scanf.

alloc = -(16 + 8 + 8) & -16             // Space for fp/lr, saved x19, and one local.
dealloc = -alloc

get_player_action:
        stp     fp, lr, [sp, alloc]!
        mov     fp, sp
        str     x19, [fp, 16]

        ldr     x0, =msg_menu
        bl      printf
gpa_ask:
        ldr     x0, =fmt_prompt
        bl      printf

        ldr     x0, =fmt_int
        add     x1, fp, #24                     // Store the player's input in this.
        bl      scanf                           // w0 = 1 if a number was read, 0 if not, -1 at end.
        cmp     w0, #0
        b.lt    gpa_eof                         // Exit the game if there is no more input.
        mov     scan_ok_reg, w0
        bl      flush_boss_line

        cmp     scan_ok_reg, #1
        b.ne    gpa_bad                         // The input was not a valid number.

        ldr     w0, [fp, 24]                    // w0 = number typed and Load the player's choice.
        cmp     w0, #1
        b.lt    gpa_bad
        cmp     w0, #3
        b.gt    gpa_bad
        b       gpa_done

gpa_bad:
        ldr     x0, =msg_invalid
        bl      printf
        b       gpa_ask

gpa_eof:
        mov     w0, #1
        bl      exit

gpa_done:
        ldr     x19, [fp, 16]
        ldp     fp, lr, [sp], dealloc
        ret

// =====================================
// boss_turn
// Purpose : Handles the boss's turn and performs its chosen action.
// Inputs  : x0 = boss pointer, x1 = player pointer
//           w2 = 1 if the player is defending this round, else 0
// Outputs : none (Updates the boss and player data based on the action taken.)
// =====================================

define(bt_boss, x19)                    // boss pointer.
define(bt_player, x20)                  // player pointer.
define(bt_pdef, w21)                    // player is defending.
define(bt_dmg, w22)                     // damage this turn.
define(bt_special, w23)                 // 1 if this turn is the special attack.
define(bt_old, w24)                     // player health before the hit.

alloc = -(16 + 3 * 16) & -16            // fp + lr, x19 to x24 (48 bytes) = 64.
dealloc = -alloc

        .global boss_turn
boss_turn:
        stp     fp, lr, [sp, alloc]!
        mov     fp, sp
        stp     x19, x20, [fp, 16]
        stp     x21, x22, [fp, 32]
        stp     x23, x24, [fp, 48]

        mov     bt_boss, x0
        mov     bt_player, x1
        mov     bt_pdef, w2
        mov     bt_special, #0

        ldr     w1, [bt_boss, #BOSS_TURN]       // turn = turn + 1. (Move to the next boss turn.)
        add     w1, w1, #1
        str     w1, [bt_boss, #BOSS_TURN]

        mov     w2, #BOSS_SPECIAL_EVERY         // special attack when turn mod 3 == 0. (Check if it's time for that.)
        udiv    w3, w1, w2
        msub    w3, w3, w2, w1                  // w3 = turn mod 3. (Get the remainder of turn /3.)
        cmp     w3, #0
        b.ne    bt_random
        mov     bt_special, #1
        b       bt_attack

bt_random:
        mov     w0, #4
        bl      rng_range                       // w0 = 0..3. (Pick a random action (0-3).)
        cmp     w0, #2
        b.lt    bt_attack                       // 0 or 1: attack.
        b.eq    bt_defend                       // 2: defend.

        // 3: try to heal (only if hurt and heals remain), else attack instead:

        ldr     w1, [bt_boss, #BOSS_HEALS_LEFT]
        cmp     w1, #0
        b.le    bt_attack
        ldr     w2, [bt_boss, #BOSS_HEALTH]
        ldr     w3, [bt_boss, #BOSS_MAX_HEALTH]
        cmp     w2, w3
        b.ge    bt_attack

        sub     w1, w1, #1
        str     w1, [bt_boss, #BOSS_HEALS_LEFT]
        add     w4, w2, #BOSS_HEAL_AMOUNT
        cmp     w4, w3
        b.le    bt_heal_store
        mov     w4, w3                          // Do not heal past the maximum HP.
bt_heal_store:
        str     w4, [bt_boss, #BOSS_HEALTH]
        mov     w1, w2                          // Boss HP before healing.
        mov     w2, w4                          // Boss HP after healing.
        ldr     x0, =fmt_boss_heal
        bl      printf
        b       bt_done

bt_defend:
        mov     w1, #1
        str     w1, [bt_boss, #BOSS_DEFENDING]
        ldr     x0, =msg_boss_def
        bl      printf
        b       bt_done

bt_attack:
        ldr     bt_dmg, [bt_boss, #BOSS_DAMAGE]
        cmp     bt_special, #1
        b.ne    bt_normal
        lsl     bt_dmg, bt_dmg, #1              // special move: double damage and defend is ignored.
        b       bt_apply
bt_normal:
        cmp     bt_pdef, #0
        b.eq    bt_apply
        ldr     x0, =msg_halved
        bl      printf
        lsr     bt_dmg, bt_dmg, #1              // defending halves the damage.
bt_apply:
        ldrh    bt_old, [bt_player, #PLAYER_HEALTH]
        mov     x0, bt_player
        mov     w2, bt_dmg
        bl      damage_player                            // Apply damage to the player.
        ldrh    w3, [bt_player, #PLAYER_HEALTH]          // Player HP after taking damage.
        mov     w1, bt_dmg
        mov     w2, bt_old
        cmp     bt_special, #1
        b.eq    bt_print_special
        ldr     x0, =fmt_boss_atk
        b       bt_print
bt_print_special:
        ldr     x0, =fmt_boss_special
bt_print:
        bl      printf

bt_done:
        ldp     x23, x24, [fp, 48]
        ldp     x21, x22, [fp, 32]
        ldp     x19, x20, [fp, 16]
        ldp     fp, lr, [sp], dealloc
        ret

// =====================================
// start_boss_battle
// Purpose : run the whole boss fight and Controls the entire boss battle from start to finish.
// Inputs  : x0 = pointer to the player struct
// Outputs : w0 = Returns 1 if the player wins the fight, otherwise returns 0.
// Stack space is used to store the boss data, remaining heals and whether the player is defending this turn.
// Locals (stack): boss struct at fp+48, heals left at fp+72, player defending at fp+76.
// ======================================

define(sb_player, x19)                  // player pointer (Keeps track of the player struct.)
define(sb_boss, x20)                    // boss pointer (Points to the boss data stored on the stack.)
define(sb_action, w21)                  // action the player chose.
define(sb_dmg, w22)                     // Used for damage values and combat messages printout.

.equ SB_BOSS_OFF,    48                 // Location of the boss struct in the stack (24 bytes).
.equ SB_POTIONS_OFF, 72                 // Stores the player's remaining heals.
.equ SB_PDEF_OFF,    76                 // 1 if the player is defending

alloc = -(16 + 2 * 16 + BOSS_SIZE + 8) & -16     // fp + lr, x19 to x22, boss struct, 2 locals = 80 (Reserve space for saved registers.)
dealloc = -alloc                                 

        .global start_boss_battle
start_boss_battle:
        stp     fp, lr, [sp, alloc]!
        mov     fp, sp
        stp     x19, x20, [fp, 16]
        stp     x21, x22, [fp, 32]

        mov     sb_player, x0
        add     sb_boss, fp, #SB_BOSS_OFF
        mov     x0, sb_boss
        bl      boss_init

        mov     w1, #START_POTIONS
        str     w1, [fp, #SB_POTIONS_OFF]
        str     wzr, [fp, #SB_PDEF_OFF]

        ldr     x0, =msg_intro
        bl      printf

sb_loop:
        mov     x0, sb_player
        mov     x1, sb_boss
        bl      show_status

sb_ask:
        bl      get_player_action
        mov     sb_action, w0
        cmp     sb_action, #3
        b.ne    sb_act                          // only the healing  needs a check.
        ldr     w1, [fp, #SB_POTIONS_OFF]
        cmp     w1, #0
        b.gt    sb_act
        ldr     x0, =msg_no_potions
        bl      printf
        b       sb_ask

sb_act:
        str     wzr, [fp, #SB_PDEF_OFF]         // Defend only stays active for one round.
        cmp     sb_action, #1
        b.eq    sb_attack
        cmp     sb_action, #2
        b.eq    sb_defend

        // HEAL
        ldrh    sb_dmg, [sb_player, #PLAYER_HEALTH]     // Player HP before healing.
        mov     x0, sb_player
        mov     w3, #PLAYER_HEAL_AMOUNT
        bl      heal_player                             // Heal the player without exceeding.
        ldrh    w3, [sb_player, #PLAYER_HEALTH]         // Player HP after healing
        ldr     w4, [fp, #SB_POTIONS_OFF]
        sub     w4, w4, #1
        str     w4, [fp, #SB_POTIONS_OFF]
        mov     w1, sb_dmg
        mov     w2, w3
        mov     w3, w4
        ldr     x0, =fmt_player_heal
        bl      printf
        b       sb_after_player

sb_defend:
        mov     w1, #1
        str     w1, [fp, #SB_PDEF_OFF]
        ldr     x0, =msg_player_def
        bl      printf
        b       sb_after_player

sb_attack:
        ldrh    sb_dmg, [sb_player, #PLAYER_DAMAGE]
        ldr     w1, [sb_boss, #BOSS_DEFENDING]
        cmp     w1, #0
        b.eq    sb_hit
        ldr     x0, =msg_boss_blocks
        bl      printf
        lsr     sb_dmg, sb_dmg, #1              // Reduce damage because the boss is defending.
sb_hit:
        ldr     w2, [sb_boss, #BOSS_HEALTH]     // Boss HP before taking damage.
        sub     w3, w2, sb_dmg
        cmp     w3, #0
        b.ge    sb_hit_store
        mov     w3, #0                          // Prevent boss HP from going below.(never below 0.)
sb_hit_store:
        str     w3, [sb_boss, #BOSS_HEALTH]
        str     wzr, [sb_boss, #BOSS_DEFENDING]      // Boss loses its defend status after blocking one attack.
        mov     w1, sb_dmg
        ldr     x0, =fmt_player_atk
        bl      printf

sb_after_player:
        ldr     w1, [sb_boss, #BOSS_HEALTH]
        cmp     w1, #0
        b.le    sb_win                     // boss is dead, no turn.(Skip the boss turn if the boss has been defeated.)

        mov     x0, sb_boss
        mov     x1, sb_player
        ldr     w2, [fp, #SB_PDEF_OFF]
        bl      boss_turn

        ldrh    w1, [sb_player, #PLAYER_HEALTH]
        cmp     w1, #0
        b.le    sb_lose
        b       sb_loop

sb_win:
        ldr     x0, =msg_victory
        bl      printf
        mov     w0, #1
        b       sb_done

sb_lose:
        ldr     x0, =msg_defeat
        bl      printf
        mov     w0, #0

sb_done:
        ldp     x21, x22, [fp, 32]
        ldp     x19, x20, [fp, 16]
        ldp     fp, lr, [sp], dealloc
        ret