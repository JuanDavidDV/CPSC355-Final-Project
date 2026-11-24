// main.asm - Runs the whole Dungeon Battle game (AArch64).
//
// Game flow:
//   1. Seed the random numbers and create the player.
//   2. For each floor: the player picks a path (map.asm), then fights
//      enemy_count enemies one after another (enemy.asm + combat.asm).
//      After the floor is cleared the player's HP is restored.
//   3. When map_next_floor says the boss is next, show the boss door
//      and run the final boss fight (boss.asm).
//   4. If the player loses any fight, or beats the boss, the game ends and
//      asks "Play again?". 1 starts a brand new game, 0 quits.
//
// Stopping the game: Ctrl+C quits at any time. Ctrl+D (end of input) at any
// prompt also quits, because every input routine exits on end of input.
//
// Functions used from other files:
//   map.asm    : map_init, map_play_floor, map_next_floor, map_show_boss
//                (also the shared variables current_floor and enemy_count)
//   player.asm : init_player, heal_player
//   enemy.asm  : init_enemy
//   combat.asm : combat_run   (w0 = 1 if the player won, 0 if the player lost)
//   boss.asm   : start_boss_battle   (w0 = 1 if the player won, 0 if the player lost)

define(fp, x29)                         // frame pointer
define(lr, x30)                         // link register

.include "player.inc"
.include "enemy.inc"

        .data
msg_title:      .asciz "\n===== DUNGEON BATTLE =====\n"
msg_cleared:    .asciz "\nFloor cleared! Your HP is restored.\n"
msg_again:      .asciz "\nPlay again? (1 = yes, 0 = no): "
msg_invalid:    .asciz "Invalid choice. Please type 1 or 0.\n"
msg_thanks:     .asciz "\nThanks for playing!\n"
fmt_int:        .asciz "%d"
fmt_char:       .asciz "%c"

        .text

define(player_reg, x19)                 // pointer to the player struct (lives in main's stack frame)
define(count_reg, w20)                  // enemies still left to fight on this floor
define(scan_ok_reg, w20)                // value returned by scanf (used after the game ends)

.equ PLAYER_OFF, 32                     // player struct at fp + 32 (16 bytes)
.equ ENEMY_OFF,  48                     // enemy struct at fp + 48 (16 bytes)
.equ SCAN_OFF,   64                     // scanf stores the "play again" number here (4 bytes)
.equ CHAR_OFF,   68                     // scanf stores one flushed character here (1 byte)

alloc = -(16 + 2 * 8 + PLAYER_SIZE + ENEMY_SIZE + 8) & -16     // fp + lr, x19 and x20, player, enemy, scanf slots = 80
dealloc = -alloc

        .global main
main:
        stp     fp, lr, [sp, alloc]!
        mov     fp, sp
        stp     x19, x20, [fp, 16]

new_game:
        ldr     x0, =msg_title
        bl      printf

        bl      map_init                        // seed the random numbers, start on floor 1

        add     player_reg, fp, #PLAYER_OFF
        mov     x0, player_reg
        bl      init_player                     // starting health, max health and damage

floor_loop:
        bl      map_play_floor                  // roll paths, show map, player chooses (sets enemy_count)

        ldr     x1, =enemy_count
        ldr     count_reg, [x1]                 // how many enemies are on this floor

enemy_loop:
        cmp     count_reg, #0
        b.le    floor_done                      // no enemies left: floor is cleared

        add     x0, fp, #ENEMY_OFF              // x0 = enemy struct
        ldr     x1, =current_floor
        ldr     w1, [x1]                        // w1 = floor number
        mov     w2, count_reg                   // x2 = enemy ID (counts down on each floor)
        bl      init_enemy

        mov     x0, player_reg
        add     x1, fp, #ENEMY_OFF
        bl      combat_run                      // w0 = 1 if the player won
        cmp     w0, #1
        b.ne    ask_again                       // the player lost: game over

        sub     count_reg, count_reg, #1
        b       enemy_loop

floor_done:
        mov     x0, player_reg
        ldrh    w3, [player_reg, #PLAYER_MAX_HEALTH]
        bl      heal_player                     // healing by max health always refills to max
        ldr     x0, =msg_cleared
        bl      printf

        bl      map_next_floor                  // w0 = 1 when the boss is next
        cmp     w0, #1
        b.ne    floor_loop                      // more floors to go

        bl      map_show_boss
        mov     x0, player_reg
        bl      start_boss_battle               // the boss fight prints its own victory / defeat message

ask_again:
        ldr     x0, =msg_again
        bl      printf

        ldr     x0, =fmt_int
        add     x1, sp, #SCAN_OFF               // sp = fp here, scanf stores the number here
        bl      scanf                           // w0 = 1 if a number was read, 0 if not, -1 at end of input
        cmp     w0, #0
        b.lt    main_done                       // end of input: quit
        mov     scan_ok_reg, w0

flush_loop:                                     // drop the rest of the line, one character at a time
        ldr     x0, =fmt_char
        add     x1, fp, #CHAR_OFF
        bl      scanf
        cmp     w0, #1
        b.ne    flush_done                      // end of input: stop flushing
        ldrb    w0, [fp, #CHAR_OFF]
        cmp     w0, #10                         // newline?
        b.ne    flush_loop
flush_done:

        cmp     scan_ok_reg, #1
        b.ne    again_bad                       // the player did not type a number

        ldr     w0, [fp, #SCAN_OFF]
        cmp     w0, #1
        b.eq    new_game                        // 1: start again from the beginning
        cmp     w0, #0
        b.eq    main_done                       // 0: quit

again_bad:
        ldr     x0, =msg_invalid
        bl      printf
        b       ask_again

main_done:
        ldr     x0, =msg_thanks
        bl      printf

        mov     w0, #0                          // return 0 from main
        ldp     x19, x20, [fp, 16]
        ldp     fp, lr, [sp], dealloc
        ret