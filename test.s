// ============================================================================
// test_driver.asm  -  TEMPORARY main + stub battles for testing map_random.asm
// Delete this file once the real main and combat code exist.
//
// Build:
//   m4 map_random.asm > map_random.s
//   m4 test_driver.asm > test_driver.s
//   gcc -o dungeon_test map_random.s test_driver.s
// Run:
//   ./dungeon_test
// ============================================================================

                         // frame pointer
                         // link register

        .section .rodata
fmt_stub:       .asciz "\n[STUB BATTLE] %d enemy(ies), difficulty %d. Pretending you win!\n"
msg_stub_boss:  .asciz "\n[STUB BOSS BATTLE] Pretending you beat the boss!\n"
msg_win:        .asciz "\nYou conquered the dungeon!\n"

        .text

// ----------------------------------------------------------------------------
// start_battle
// Purpose : stand-in for the real combat code. Reads the shared variables
//           that map_play_floor sets.
// Inputs  : none (reads enemy_count and chosen_diff)        Outputs: none
// Overwrites: x0 - x18
// ----------------------------------------------------------------------------
alloc = -(16 + 0 * 8) & -16             // frame pointer + link register only
dealloc = -alloc

start_battle:
        stp     x29, x30, [sp, alloc]!
        mov     x29, sp

        ldr     x1, =enemy_count
        ldr     w1, [x1]               // %d = enemy_count
        ldr     x2, =chosen_diff
        ldr     w2, [x2]               // %d = chosen_diff
        ldr     x0, =fmt_stub
        bl      printf

        ldp     x29, x30, [sp], dealloc
        ret

// ----------------------------------------------------------------------------
// start_boss_battle
// Purpose : stand-in for the real boss fight
// Inputs  : none        Outputs: none
// Overwrites: x0 - x18
// ----------------------------------------------------------------------------
alloc = -(16 + 0 * 8) & -16             // frame pointer + link register only
dealloc = -alloc

start_boss_battle:
        stp     x29, x30, [sp, alloc]!
        mov     x29, sp

        ldr     x0, =msg_stub_boss
        bl      printf

        ldp     x29, x30, [sp], dealloc
        ret

// ----------------------------------------------------------------------------
// main
// Purpose : play floors until the boss is next, then fight the boss
// Inputs  : none        Outputs: w0 = 0
// Overwrites: x0 - x18
// ----------------------------------------------------------------------------
alloc = -(16 + 0 * 8) & -16             // frame pointer + link register only
dealloc = -alloc

        .global main
main:
        stp     x29, x30, [sp, alloc]!
        mov     x29, sp

        bl      map_init               // seed the random numbers, start on floor 1

floor_loop:
        bl      map_play_floor         // roll paths, show map, player chooses
        bl      start_battle           // (real combat goes here)
        bl      map_next_floor         // w0 = 1 when the boss is next
        cmp     w0, #1
        b.ne    floor_loop             // more floors to go

        bl      map_show_boss
        bl      start_boss_battle      // (real boss fight goes here)

        ldr     x0, =msg_win
        bl      printf

        mov     w0, #0                 // return 0 from main
        ldp     x29, x30, [sp], dealloc
        ret