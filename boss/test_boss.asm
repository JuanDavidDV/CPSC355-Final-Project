// test_boss.asm - Temporary main for testing the boss fight on its own.
//
// The boss fight is played ROUNDS times (once for each player build below).
// You play every fight yourself with the keyboard. After each fight the test
// checks that the result makes sense:
//   - start_boss_battle must return 1 (win) or 0 (lose)
//   - after a win the player must still be alive (HP > 0)
//   - after a loss the player must be dead (HP == 0)
// At the end it prints how many rounds passed.
//
// The three builds are the players you can have after 2 upgrades:
//   Weapon x2 = 45 attack, 100 HP    Mixed = 35 attack, 120 HP    Armor x2 = 25 attack, 140 HP
// To test only one fight, change ROUNDS to 1 (it uses the first build).
//
// Build (run from the project folder):
//   cd boss
//mkdir -p build
//m4 ../map/map.asm > build/map.s
//m4 ../player/player.asm > build/player.s
//m4 boss.asm > build/boss.s
//m4 test_boss.asm > build/test_boss.s
//gcc -Wa,-I../player -Wa,-I. -o build/boss_test build/map.s build/player.s build/boss.s build/test_boss.s
//./build/boss_test


define(fp, x29)                       // Register used as the frame pointer.
define(lr, x30)                       // Stores the return address for function.

.include "player.inc"

.extern printf
.extern map_init
.extern init_player
.extern start_boss_battle

.equ ROUNDS, 3                        // number of player builds to test (1 to 3)

        .section .rodata
        .balign 4
msg_header:     .asciz "\nBoss Fight Test (you play each fight)\n"
fmt_round:      .asciz "\n===== ROUND: %s build =====\nPlayer: %d HP, %d attack\n"
fmt_result:     .asciz "\n[TEST] start_boss_battle returned %d (1 = win, 0 = lose)\n"
fmt_pass:       .asciz "Pass: boss fight with the %s build\n"
fmt_fail:       .asciz "Fail: boss fight with the %s build\n"
fmt_summary:    .asciz "\n%d of %d boss tests passed.\n"

// The names are 16 bytes apart, so name number n is at name_table + n * 16
        .balign 16
name_table:
        .asciz "Weapon x2"
        .balign 16
        .asciz "Mixed"
        .balign 16
        .asciz "Armor x2"
        .balign 16

// Builds: 2 words each (attack, max HP), so build number n is at build_table + n * 8
        .balign 4
build_table:
        .word 45, 100                 // Weapon x2: 25 + 10 + 10 attack, 100 HP
        .word 35, 120                 // Mixed: one weapon and one armor upgrade
        .word 25, 140                 // Armor x2: 25 attack, 100 + 20 + 20 HP

        .data
        .balign 4
tests_run:      .word 0
tests_passed:   .word 0

        .text

//=====================================
// report_test
// Purpose : print Pass or Fail for one round and update the counters.
// Inputs  : w0 = 1 if the round passed, 0 if it failed     x1 = address of the build name
// Outputs : none
// Overwrites: x0 - x3
//=====================================
define(report_ok_reg, w19)            // 1 = passed, 0 = failed
define(report_name_reg, x20)          // address of the build name

alloc = -(16 + 2 * 8) & -16           // frame pointer + link register, x19 and x20
dealloc = -alloc

report_test:
        stp     fp, lr, [sp, alloc]!
        mov     fp, sp
        stp     x19, x20, [fp, 16]

        mov     report_ok_reg, w0
        mov     report_name_reg, x1

        ldr     x2, =tests_run        // tests_run = tests_run + 1
        ldr     w3, [x2]
        add     w3, w3, #1
        str     w3, [x2]

        cmp     report_ok_reg, #1
        b.ne    rt_fail

        ldr     x2, =tests_passed     // tests_passed = tests_passed + 1
        ldr     w3, [x2]
        add     w3, w3, #1
        str     w3, [x2]
        ldr     x0, =fmt_pass
        b       rt_print
rt_fail:
        ldr     x0, =fmt_fail
rt_print:
        mov     x1, report_name_reg   // %s = build name
        bl      printf

        ldp     x19, x20, [fp, 16]
        ldp     fp, lr, [sp], dealloc
        ret

//=====================================
// main
// Purpose : play the boss fight once for each build and check each result.
// Inputs  : none        Outputs: w0 = 0 if every round passed, 1 otherwise
//=====================================
define(round_reg, x19)                // which build we are on (0 to ROUNDS - 1)
define(result_reg, w20)               // value returned by start_boss_battle

.equ PLAYER_OFF, 32                   // player struct at fp + 32 (16 bytes)

alloc = -(16 + 2 * 8 + PLAYER_SIZE) & -16   // fp + lr, x19 and x20, player struct = 48
dealloc = -alloc

        .global main
main:
        stp     fp, lr, [sp, alloc]!
        mov     fp, sp
        stp     x19, x20, [fp, 16]

        ldr     x0, =msg_header
        bl      printf

        bl      map_init              // Initialize the random number generator. (boss uses rng_range)

        mov     round_reg, #0         // start with the first build

round_loop:
        cmp     round_reg, #ROUNDS
        b.ge    rounds_done

        add     x0, fp, #PLAYER_OFF   // player struct lives at fp + 32 (is stored in this stack.)
        bl      init_player           // a fresh player for every round

        ldr     x1, =build_table
        add     x1, x1, round_reg, lsl #3   // x1 = this build (8 bytes each)
        ldr     w2, [x1]              // attack of this build
        ldr     w3, [x1, #4]          // max HP of this build
        add     x4, fp, #PLAYER_OFF
        strh    w2, [x4, #PLAYER_DAMAGE]
        strh    w3, [x4, #PLAYER_MAX_HEALTH]
        strh    w3, [x4, #PLAYER_HEALTH]    // the player starts the fight at full HP

        ldrh    w2, [x4, #PLAYER_MAX_HEALTH]    // %d = HP
        ldrh    w3, [x4, #PLAYER_DAMAGE]        // %d = attack
        ldr     x1, =name_table
        add     x1, x1, round_reg, lsl #4       // %s = build name (16 bytes each)
        ldr     x0, =fmt_round
        bl      printf

        add     x0, fp, #PLAYER_OFF
        bl      start_boss_battle     // w0 = 1 :Returns 1 if the player wins.
        mov     result_reg, w0

        mov     w1, result_reg
        ldr     x0, =fmt_result
        bl      printf

        // check the result: w0 = 1 if it makes sense, 0 if not
        mov     w0, #0                // assume the round fails
        add     x4, fp, #PLAYER_OFF
        ldrh    w5, [x4, #PLAYER_HEALTH]        // player HP after the fight
        cmp     result_reg, #1
        b.eq    check_win
        cmp     result_reg, #0
        b.ne    check_done            // not 0 and not 1: fail
        cmp     w5, #0
        b.ne    check_done            // lost, but the player is still alive: fail
        mov     w0, #1
        b       check_done
check_win:
        cmp     w5, #0
        b.le    check_done            // won, but the player is dead: fail
        mov     w0, #1
check_done:

        ldr     x1, =name_table
        add     x1, x1, round_reg, lsl #4       // x1 = build name for the report
        bl      report_test

        add     round_reg, round_reg, #1        // next build
        b       round_loop

rounds_done:
        ldr     x1, =tests_passed
        ldr     w1, [x1]              // %d = rounds passed
        ldr     x2, =tests_run
        ldr     w2, [x2]              // %d = rounds played
        ldr     x0, =fmt_summary
        bl      printf

        ldr     x1, =tests_passed
        ldr     w1, [x1]
        ldr     x2, =tests_run
        ldr     w2, [x2]
        mov     w0, #0                // exit code 0 if all passed
        cmp     w1, w2
        b.eq    main_done
        mov     w0, #1                // exit code 1: something failed
main_done:
        ldp     x19, x20, [fp, 16]
        ldp     fp, lr, [sp], dealloc
        ret