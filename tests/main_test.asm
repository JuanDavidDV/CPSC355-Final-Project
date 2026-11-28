//to run this test file please create a folder called build in this same location/directory "mkdir build"
//please run the following commands to execute main_test.asm

//mkdir -p build_test
//m4 -Dmain=game_main main.asm > build_test/game_main.s
//m4 tests/main_test.asm > build_test/main_test.s
//m4 map/map.asm > build_test/map.s
//m4 player/player.asm > build_test/player.s
//m4 enemy/enemy.asm > build_test/enemy.s
//gcc -Wa,-Iplayer -Wa,-Ienemy -o build_test/main_test build_test/game_main.s build_test/main_test.s build_test/map.s build_test/player.s build_test/enemy.s
//printf '1\n1\n0\n1\n0\n' | ./build_test/main_test

//in this test we are simulating 2 main tests: Player wins and player loss

define(fp, x29) //frame pointer
define(lr, x30) //link register

.include "player.inc"

    .section .rodata
message_header: .asciz "\nMain Test\n"
message_input_note: .asciz "\nNote that the game below is played with fake fights. Your input is only used for the paths"
fmt_pass: .asciz "Pass: %s\n"
fmt_fail: .asciz "Fail: %s\n"
fmt_summary: .asciz "\n%d of %d tests passed\n"

name_win: .asciz "player wins, floors are cleared, boss fought once, HP restored"
name_loss: .asciz "player losses, game ends after the loss fight"

    .data
    .balign 4
tests_run: .word 0
tests_passed: .word 0
combat_calls: .word 0
boss_calls: .word 0
boss_saw_full_hp: .word 0
fake_combat_result: .word 1 //1 for win, 0 for lose

    .global heals_left          //main.asm reads this, it normally lives in combat.asm
heals_left: .word 7

    .text
//combat_run 
//this test counts the fight and decides its result
    .global combat_run
combat_run:
    ldr x2, =combat_calls               //combat_calls = combat_calls + 1
    ldr w3, [x2]
    add w3, w3, #1
    str w3, [x2]

    ldr x2, =fake_combat_result
    ldr w4, [x2]                        //w4 = 1 (win) or 0 (lose)
    cmp w4, #1
    b.ne fcr_done

    mov w3, #1
    strh w3, [x0, #PLAYER_HEALTH]        //a won fight leaves the player with 1 HP
fcr_done:
    mov w0, w4                          //return the result
    ret

//combat_choose_upgrade test
//main.asm calls this after each cleared floor. The fake does nothing and returns 1 which is weapon
    .global combat_choose_upgrade
combat_choose_upgrade:
    mov w0, #1
    ret

//combat_boss_run test
//this test simulates when the player fights against the boss
    .global combat_boss_run
combat_boss_run:
    ldr x2, =boss_calls //boss_calls = boss_calls + 1
    ldr w3, [x2]
    add w3, w3, #1
    str w3, [x2]

    ldrh w3, [x0, #PLAYER_HEALTH]
    ldrh w4, [x0, #PLAYER_MAX_HEALTH]
    mov w5, #0      //assumes HP is not full
    cmp w3, w4
    b.ne sbb_store
    mov w5, #1      //HP is full

sbb_store:
    ldr x2, =boss_saw_full_hp
    str w5, [x2]
    mov w0, #1
    ret 

//report_test 
//this test prints PASS or FAIL for the tests and updates counters
define(result_register, w19)     //1=PASS, 0=FAIL
define(name_register, x20)      //addresses of the test name

alloc = -(16 + 2 * 8) &-16  //frame pointer and link registerx19 and x20
dealloc = -alloc

report_test:
    stp fp, lr, [sp, alloc]!
    mov fp, sp
    stp x19, x20, [fp, 16]

    mov result_register, w0
    mov name_register, x1

    ldr x2, =tests_run                  //tests_run = tests_run + 1
    ldr w3, [x2]
    add w3, w3, #1
    str w3, [x2]

    cmp result_register, #1
    b.ne rt_fail

    ldr x2, =tests_passed               //tests_passed = tests_passed + 1
    ldr w3, [x2]
    add w3, w3, #1
    str w3, [x2]
    ldr x0, =fmt_pass
    b rt_print
rt_fail:
    ldr  x0, =fmt_fail
rt_print:
    mov x1, name_register                    //%s = test name
    bl printf

    ldp x19, x20, [fp, 16]
    ldp fp, lr, [sp], dealloc
    ret

//test_player_wins
//tests every fight resulting in a win
alloc = -(16 + 0 * 8) & -16             //frame pointer + link register only
dealloc = -alloc

test_player_wins:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    ldr x1, =combat_calls               //start with all the counters at 0
    str wzr, [x1]
    ldr x1, =boss_calls
    str wzr, [x1]
    ldr x1, =boss_saw_full_hp
    str wzr, [x1]
    ldr x1, =fake_combat_result
    mov w2, #1
    str w2, [x1]                        //the player wins every fight

    bl      game_main                       //play the whole game

    mov     w0, #0                          //assume the test fails
    ldr     x1, =combat_calls
    ldr     w1, [x1]
    cmp     w1, #2
    b.lt    twin_done                       //fewer than 2 fights: a floor was skipped

    ldr     x1, =boss_calls
    ldr     w1, [x1]
    cmp     w1, #1
    b.ne    twin_done                       //the boss was not fought exactly once

    ldr     x1, =boss_saw_full_hp
    ldr     w1, [x1]
    cmp     w1, #1
    b.ne    twin_done                       //the HP was not restored before the boss

    ldr     x1, =current_floor
    ldr     w1, [x1]
    cmp     w1, #3
    b.ne    twin_done                       //the player did not reach the boss floor

    mov     w0, #1                          //all checks passed
twin_done:
    ldp     fp, lr, [sp], dealloc
    ret

//test_player_loses
//player loses a fight
alloc = -(16 + 0 * 8) & -16             // frame pointer + link register only
dealloc = -alloc

test_player_loses:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    ldr x1, =combat_calls               // start with all the counters at 0
    str wzr, [x1]
    ldr x1, =boss_calls
    str wzr, [x1]
    ldr x1, =boss_saw_full_hp
    str wzr, [x1]
    ldr x1, =fake_combat_result
    str wzr, [x1]                       // the player loses every fight

    bl game_main                       // play the whole game

    mov w0, #0                          // assume the test fails
    ldr x1, =combat_calls
    ldr w1, [x1]
    cmp w1, #1
    b.ne tlose_done                      // the game did not stop after the lost fight

    ldr x1, =boss_calls
    ldr w1, [x1]
    cmp w1, #0
    b.ne tlose_done                      // the boss was fought after a loss

    ldr x1, =current_floor
    ldr w1, [x1]
    cmp w1, #1
    b.ne tlose_done                      // the player moved past floor 1

    mov w0, #1                          // all checks passed
tlose_done:
    ldp fp, lr, [sp], dealloc
    ret

//main
//this function runs the tests one by one and geenrates output execution
alloc = -(16 + 0 * 8) & -16             // frame pointer + link register only
dealloc = -alloc

    .global main
main:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    ldr x0, =message_header
    bl printf
    ldr x0, =message_input_note
    bl printf

    bl test_player_wins                // test 1
    ldr x1, =name_win
    bl report_test

    bl test_player_loses               // test 2
    ldr x1, =name_loss
    bl report_test

    ldr x1, =tests_passed
    ldr w1, [x1]                        // %d = tests passed
    ldr x2, =tests_run
    ldr w2, [x2]                        // %d = tests run
    ldr x0, =fmt_summary
    bl printf

    ldr x1, =tests_passed
    ldr w1, [x1]
    ldr x2, =tests_run
    ldr w2, [x2]
    mov w0, #0                          // exit code 0 if all passed
    cmp w1, w2
    b.eq main_done
    mov w0, #1                          // exit code 1: something failed
main_done:
    ldp fp, lr, [sp], dealloc
    ret