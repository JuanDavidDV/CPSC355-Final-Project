// test_boss.asm - Temporary main for testing the boss fight on its own.

// Build:
//   m4 map.asm > map.s
//   m4 player.asm > player.s
//   m4 boss.asm > boss.s
//   m4 test_boss.asm > test_boss.s
//   gcc -o boss_test map.s player.s boss.s test_boss.s

// Run:
//   ./boss_test

define(fp, x29)                       // Register used as the frame pointer.
define(lr, x30)                      // Stores the return address for function.

.include "player.inc"

.extern printf
.extern map_init
.extern init_player
.extern start_boss_battle

        .section .rodata
fmt_result:     .asciz "\n[TEST] start_boss_battle returned %d (1 = win, 0 = lose)\n"

        .text

alloc = -(16 + PLAYER_SIZE) & -16       // fp + lr, then the player struct (16 bytes) = 32, (Reserve space for fp,lr and the player.)
dealloc = -alloc

        .global main
main:
        stp     fp, lr, [sp, alloc]!
        mov     fp, sp

        bl      map_init                // Initialize the random number generator. (boss uses rng_range)

        add     x0, fp, #16             // player struct lives at fp + 16 (is stored in this stack.)
        bl      init_player

        add     x0, fp, #16
        bl      start_boss_battle       // w0 = 1 :Returns 1 if the player wins.

        mov     w1, w0
        ldr     x0, =fmt_result
        bl      printf

        mov     w0, #0
        ldp     fp, lr, [sp], dealloc
        ret