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
//   mkdir -p build_boss
//   m4 map/map.asm > build_boss/map.s
//   m4 player/player.asm > build_boss/player.s
//   m4 boss/boss.asm > build_boss/boss.s
//   m4 boss/test_boss.asm > build_boss/test_boss.s
//   gcc -Wa,-Iplayer -Wa,-Iboss -o build_boss/boss_test build_boss/map.s build_boss/player.s build_boss/boss.s build_boss/test_boss.s
//
// Run:
//   ./build_boss/boss_test

                       // Register used as the frame pointer.
                       // Stores the return address for function.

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
            // 1 = passed, 0 = failed
          // address of the build name

alloc = -(16 + 2 * 8) & -16           // frame pointer + link register, x19 and x20
dealloc = -alloc

report_test:
        stp     x29, x30, [sp, alloc]!
        mov     x29, sp
        stp     x19, x20, [x29, 16]

        mov     w19, w0
        mov     x20, x1

        ldr     x2, =tests_run        // tests_run = tests_run + 1
        ldr     w3, [x2]
        add     w3, w3, #1
        str     w3, [x2]

        cmp     w19, #1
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
        mov     x1, x20   // %s = build name
        bl      printf

        ldp     x19, x20, [x29, 16]
        ldp     x29, x30, [sp], dealloc
        ret

//=====================================
// main
// Purpose : play the boss fight once for each build and check each result.
// Inputs  : none        Outputs: w0 = 0 if every round passed, 1 otherwise
//=====================================
                // which build we are on (0 to ROUNDS - 1)
               // value returned by start_boss_battle

.equ PLAYER_OFF, 32                   // player struct at x29 + 32 (16 bytes)

alloc = -(16 + 2 * 8 + PLAYER_SIZE) & -16   // x29 + x30, x19 and x20, player struct = 48
dealloc = -alloc

        .global main
main:
        stp     x29, x30, [sp, alloc]!
        mov     x29, sp
        stp     x19, x20, [x29, 16]

        ldr     x0, =msg_header
        bl      printf

        bl      map_init              // Initialize the random number generator. (boss uses rng_range)

        mov     x19, #0         // start with the first build

round_loop:
        cmp     x19, #ROUNDS
        b.ge    rounds_done

        add     x0, x29, #PLAYER_OFF   // player struct lives at fp + 32 (is stored in this stack.)
        bl      init_player           // a fresh player for every round

        ldr     x1, =build_table
        add     x1, x1, x19, lsl #3   // x1 = this build (8 bytes each)
        ldr     w2, [x1]              // attack of this build
        ldr     w3, [x1, #4]          // max HP of this build
        add     x4, x29, #PLAYER_OFF
        strh    w2, [x4, #PLAYER_DAMAGE]
        strh    w3, [x4, #PLAYER_MAX_HEALTH]
        strh    w3, [x4, #PLAYER_HEALTH]    // the player starts the fight at full HP

        ldrh    w2, [x4, #PLAYER_MAX_HEALTH]    // %d = HP
        ldrh    w3, [x4, #PLAYER_DAMAGE]        // %d = attack
        ldr     x1, =name_table
        add     x1, x1, x19, lsl #4       // %s = build name (16 bytes each)
        ldr     x0, =fmt_round
        bl      printf

        add     x0, x29, #PLAYER_OFF
        bl      start_boss_battle     // w0 = 1 :Returns 1 if the player wins.
        mov     w20, w0

        mov     w1, w20
        ldr     x0, =fmt_result
        bl      printf

        // check the result: w0 = 1 if it makes sense, 0 if not
        mov     w0, #0                // assume the round fails
        add     x4, x29, #PLAYER_OFF
        ldrh    w5, [x4, #PLAYER_HEALTH]        // player HP after the fight
        cmp     w20, #1
        b.eq    check_win
        cmp     w20, #0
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
        add     x1, x1, x19, lsl #4       // x1 = build name for the report
        bl      report_test

        add     x19, x19, #1        // next build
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
        ldp     x19, x20, [x29, 16]
        ldp     x29, x30, [sp], dealloc
        ret