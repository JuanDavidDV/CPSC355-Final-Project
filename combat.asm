//combat_run(x0 = player struct ptr, x1 = enemy struct ptr)
//w0 = 1 if the player won, 0 if the player lost
//
// ROUTINES FROM OTHER FILES THAT THIS FILE CALLS
//   player.asm (Dennis):  damage_player(x0 = player, w2 = damage)
//                         heal_player(x0 = player, w3 = amount)
//   enemy.asm  (Olivia):  damage_enemy(x0 = enemy, w2 = damage)   // halves damage if enemy is defending
//                         enemy_defend(x0 = enemy)
//   map.asm    (Juan):    rng_range(w0 = n) -> w0 = random 0..n-1
//
// Health is read straight from the structs with PLAYER_HEALTH / ENEMY_HEALTH
// (offsets come from player.inc and enemy.inc), so no extra getter routines are needed.

define(fp, x29)     // frame pointer
define(lr, x30)     // link register

.include "player.inc"
.include "enemy.inc"

.equ ACTION_ATTACK,       1
.equ ACTION_DEFEND,       2 
.equ ACTION_HEAL,         3
.equ HEAL_AMOUNT,         20     // TODO: agree on the final value with the group
.equ ENEMY_DEFEND_CHANCE, 4      // enemy defends when rng_range(4) == 0 (1 in 4 turns)

    .data
    .balign 4
player_defending: .word 0        // 1 if the player defended this turn (halves enemy damage)

msg_start:      .asciz "\n=== COMBAT START ===\n"
fmt_status:     .asciz "\nPlayer HP: %d/%d | Enemy HP: %d/%d\n"
msg_menu:       .asciz "[1] Attack  [2] Defend  [3] Heal\nChoose an action: "
fmt_int:        .asciz "%d"
fmt_char:       .asciz "%c"
msg_invalid:    .asciz "Invalid choice. Please type 1, 2 or 3.\n"
msg_attack:     .asciz "You attack!\n"
msg_defend:     .asciz "You brace for the next hit.\n"
msg_heal:       .asciz "You heal yourself.\n"
fmt_enemy_hit:  .asciz "The enemy hits you for %d damage!\n"
msg_enemy_def:  .asciz "The enemy raises its guard.\n"
msg_win:        .asciz "\nThe enemy falls. Victory!\n"
msg_lose:       .asciz "\nYou have fallen... Game over.\n"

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
    mov w0, #1
    b combat_end

combat_lose:
    ldr x0, =msg_lose
    bl printf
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

    ldrh w3, [x1, #ENEMY_HEALTH]        // read enemy values before x1 is reused
    ldrh w4, [x1, #ENEMY_MAX_HEALTH]
    ldrh w2, [x0, #PLAYER_MAX_HEALTH]
    ldrh w1, [x0, #PLAYER_HEALTH]
    ldr x0, =fmt_status
    bl printf

    ldp fp, lr, [sp], dealloc
    ret

// prompt_action() -> w0 = 1..3 (asks again until the input is valid)

define(scan_ok_reg, w19)                // value returned by scanf

alloc = -(16 + 8 + 8) & -16             // frame pointer + link register, saved x19, scanf slot
dealloc = -alloc

prompt_action:
    stp fp, lr, [sp, alloc]!
    mov fp, sp
    str x19, [fp, 16]

pa_ask:
    ldr x0, =msg_menu
    bl printf

    ldr x0, =fmt_int
    add x1, fp, #24                     // scanf stores the number here
    bl scanf                            // w0 = 1 ok, 0 not a number, -1 end of input
    cmp w0, #0
    b.lt pa_eof
    mov scan_ok_reg, w0

pa_flush:                               // drop the rest of the input line, one character at a time
    ldr x0, =fmt_char
    add x1, fp, #28                     // scanf stores the character here
    bl scanf                            // w0 = 1 if a character was read, otherwise end of input
    cmp w0, #1
    b.ne pa_flushed                     // end of input: stop flushing
    ldrb w0, [fp, 28]
    cmp w0, #10                         // newline?
    b.ne pa_flush
pa_flushed:

    cmp scan_ok_reg, #1
    b.ne pa_bad                         // the player did not type a number

    ldr w0, [fp, 24]
    cmp w0, #ACTION_ATTACK
    b.lt pa_bad
    cmp w0, #ACTION_HEAL
    b.gt pa_bad
    b pa_done

pa_bad:
    ldr x0, =msg_invalid
    bl printf
    b pa_ask

pa_eof:                                 // no more input at all: quit the game
    mov w0, #1
    bl exit

pa_done:
    ldr x19, [fp, 16]
    ldp fp, lr, [sp], dealloc
    ret

// player_turn(x0 = player ptr, x1 = enemy ptr)

alloc = -(16 + 2 * 8) & -16             // frame pointer + link register, x19 and x20
dealloc = -alloc

player_turn:
    stp fp, lr, [sp, alloc]!
    mov fp, sp
    stp x19, x20, [fp, 16]

    mov player_reg, x0
    mov enemy_reg, x1

    ldr x1, =player_defending           // the defend flag only lasts one turn
    str wzr, [x1]

    bl prompt_action                    // w0 = action

    cmp w0, #ACTION_ATTACK
    b.eq pt_attack
    cmp w0, #ACTION_DEFEND
    b.eq pt_defend
    b pt_heal

pt_attack:
    ldr x0, =msg_attack
    bl printf
    mov x0, enemy_reg
    ldrh w2, [player_reg, #PLAYER_DAMAGE]
    bl damage_enemy                     // enemy.asm applies defense and updates its own HP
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
    mov x0, player_reg
    mov w3, #HEAL_AMOUNT
    bl heal_player

pt_done:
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