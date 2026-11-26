//tests: 
//1) map_init puts player back on floor 1
//2) map_next_floor moves up one floor and flags when the boss is next
//3) map_play_floor on floor 1
//4) map_play_floor on floor 2
//5) map_play_floor accepts accepts path 1, path 2 and path 3
//6) map_show_boss prints the map and does not change the floor
//for some of these tests you must enter your input direclty from your keyboard

//to run this test make sure you are inside the map folder, create a folder inside map called build, and enter the following commands:
//m4 map.asm > build/map.s
//m4 test_map.asm > build/test_map.s
//gcc -o build/map_test build/map.s build/test_map.s
//example use this commands: printf '9\nabc\n0\n2\n3\n1\n2\n3\n' | ./build/map_test

define(fp, x29)     //frame pointer
define(lr, x30)     //link register

.equ PATH_CHOICES, 3    //creates constant value 3 for path choices

    .section .rodata
    .balign 4

message_header: .asciz "\nMap Tests\n"
message_input_note: .asciz "\n(Tests 3 to 5 run the real map code and read your path choices.)\n"
fmt_pass: .asciz "Pass: %s\n"
fmt_fail: .asciz "Fail: %s\n"
fmt_summary: .asciz "\n%d of %d test passed.\n"
name_map_init: .asciz "map_init puts the player back on floor 1"
name_next_floor: .asciz "map_next_flor moves up and flags the boss"
name_play_one: .asciz "map_play_floor on floor 1 (invalid input rejected)"
name_play_two: .asciz "map_play_floor on floor 2"
name_play_all: .asciz "map_play_floor accepts paths 1, 2, and 3"
name_show_boss: .asciz "map_show_boss prints the map, floor unchanged"

    .data 
    .balign 4
tests_run: .word 0      //creates a memory variable (not constant)
tests_passed: .word 0   

    .text

//report test
//this tests keeps trrack of the tests ran and prints PASS or FAIL for one test and update the counters
//overwrites register x0-x3
define(result_reg, w19)     // 1 = passed and 0 = failed
define(name_reg, x20)       //address of the test name

alloc = -(16 + 2 * 8) & -16
dealloc = -alloc

report_test:
    stp fp, lr, [sp, alloc]!
    mov fp, sp
    stp x19, x20, [fp, 16]

    mov result_reg, w0
    mov name_reg, x1

    ldr x2, =tests_run      //tests_run = tests_run + 1
    ldr w3, [x2]
    add w3, w3, #1
    str w3, [x2]

    cmp result_reg, #1
    b.ne rt_fail

    ldr x2, =tests_passed
    ldr w3, [x2]
    add w3, w3, #1
    str w3, [x2]
    ldr x0, =fmt_pass
    b rt_print

rt_fail:
    ldr x0, =fmt_fail

rt_print: 
    mov x1, name_reg    //%s = test name
    bl printf

    ldp x19, x20, [fp, 16]
    ldp fp, lr, [sp], dealloc
    ret

//check_floor_result 
//this test check the result that map_play_floor leaves in memory. Chosen_diff must be 1, 2, or 3
define(check_floor_register, w2)    //current floor
define(check_different_register, w3)    //chosen different
define(check_count_register, w4)    //enemy count
define(check_expect_register, w5)       //the enemy count to expect

check_floor_result:
    ldr x1, =current_floor
    ldr check_floor_register, [x1]
    ldr x1, =chosen_diff
    ldr check_different_register, [x1]
    ldr x1, =enemy_count
    ldr check_count_register, [x1]

    mov w0, #0                          //assume the check fails
    cmp check_different_register, #1
    b.lt cfr_done                        //difficulty below 1
    cmp check_different_register, #3
    b.gt cfr_done                        //difficulty above 3

    add check_expect_register, check_floor_register, check_different_register
    add check_expect_register, check_expect_register, #1
    lsr check_expect_register, check_expect_register, #1      // (floor + difficulty + 1) / 2
    cmp check_count_register, check_expect_register
    b.ne cfr_done                        //wrong number of enemies

    mov w0, #1
cfr_done:
    ret

//test_map_init
//sets the floor to 3 by hand, call map_init and floor must be 1 again
alloc = -(16 + 0 * 8) & -16             //frame pointer + link register only
dealloc = -alloc

test_map_init:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    ldr x1, =current_floor
    mov w2, #3
    str w2, [x1]                        //pretend we are on floor 3

    bl map_init

    ldr x1, =current_floor
    ldr w1, [x1]
    mov w0, #0                          //assume the test fails
    cmp w1, #1
    b.ne tmi_done
    mov w0, #1                          //floor is 1 again: pass
tmi_done:
    ldp fp, lr, [sp], dealloc
    ret

//test_next_floor
//starts on floor 1. The first map?_next_floor must return 0 and put the player om floor 2. The second must return 1 (boss is next) and put the player on floor 3
define(next_ok_register, w19)                // stays 1 until a check fails

alloc = -(16 + 1 * 8) & -16             //frame pointer + link register, x19 (24, rounded up to 32)
dealloc = -alloc

test_next_floor:
    stp fp, lr, [sp, alloc]!
    mov fp, sp
    str x19, [fp, 16]

    mov next_ok_register, #1
    bl map_init                        //floor 1

    bl map_next_floor                  //floor 1 to floor 2
    cmp w0, #0
    b.eq tnf_floor_two
    mov next_ok_register, #0                 //it said the boss is next too early
tnf_floor_two:
    ldr x1, =current_floor
    ldr w1, [x1]
    cmp w1, #2
    b.eq tnf_second_call
    mov next_ok_register, #0                 // the floor is not 2

tnf_second_call:
    bl map_next_floor                  // floor 2 to floor 3 (the boss)
    cmp w0, #1
    b.eq tnf_floor_three
    mov next_ok_register, #0                 // it did not flag the boss
tnf_floor_three:
    ldr x1, =current_floor
    ldr w1, [x1]
    cmp w1, #3
    b.eq tnf_done
    mov next_ok_register, #0                 // the floor is not 3

tnf_done:
    mov w0, next_ok_register

    ldr x19, [fp, 16]
    ldp fp, lr, [sp], dealloc
    ret

//test_play_floor_one
//play floor 1 with the real map_play_floor then check the results
alloc = -(16 + 0 * 8) & -16             // frame pointer + link register only
dealloc = -alloc

test_play_floor_one:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    bl map_init                        //floor 1
    bl map_play_floor                  //asks for a path, sets chosen_diff and enemy_count
    bl check_floor_result              //w0 = 1 if correct

    ldp fp, lr, [sp], dealloc
    ret

//test_play_floor_two
//move to floor 2, plays it, and then check the results
alloc = -(16 + 0 * 8) & -16             //frame pointer + link register only
dealloc = -alloc

test_play_floor_two:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    bl map_init                        //floor 1
    bl map_next_floor                  //floor 2
    bl map_play_floor
    bl check_floor_result              //w0 = 1 if correct

    ldp fp, lr, [sp], dealloc
    ret

//test_play_all_paths
//play floor 1 three times. Manual input entry between 1, 2, 3
define(paths_ok_register, w19)  //stays 1 until a check fails
define(paths_i_register, w20)   //how many floors we played

alloc = -(16 + 2 * 8) & -16             //frame pointer + link register, x19 and x20
dealloc = -alloc

test_play_all_paths:
    stp fp, lr, [sp, alloc]!
    mov fp, sp
    stp x19, x20, [fp, 16]

    mov paths_ok_register, #1
    mov paths_i_register, #0

tpa_loop:
    cmp paths_i_register, #PATH_CHOICES
    b.ge tpa_done

    bl map_init                        //floor 1 again
    bl map_play_floor
    bl check_floor_result
    cmp w0, #1
    b.eq tpa_next
    mov paths_ok_register, #0                //this floor gave wrong results
tpa_next:
    add paths_i_register, paths_i_register, #1
    b tpa_loop

tpa_done:
    mov w0, paths_ok_register

    ldp x19, x20, [fp, 16]
    ldp fp, lr, [sp], dealloc
    ret

//test_show_boss
//put the player on floor 3 and call map_show_boss
alloc = -(16 + 0 * 8) & -16             //frame pointer + link register only
dealloc = -alloc

test_show_boss:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    ldr x1, =current_floor
    mov w2, #3
    str w2, [x1]                        //put the player on floor 3

    bl map_show_boss

    ldr x1, =current_floor
    ldr w1, [x1]
    mov w0, #0                          //assume the test fails
    cmp w1, #3
    b.ne tsb_done
    mov w0, #1                          //floor is still 3: pass
tsb_done:
    ldp fp, lr, [sp], dealloc
    ret

//main
//run every test, report each one, then prints results
alloc = -(16 + 0 * 8) & -16             // frame pointer + link register only
dealloc = -alloc

    .global main
main:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    ldr x0, =message_header
    bl printf

    bl test_map_init                   //test 1
    ldr x1, =name_map_init
    bl report_test

    bl test_next_floor                 //test 2
    ldr x1, =name_next_floor
    bl report_test

    ldr x0, =message_input_note
    bl printf

    bl test_play_floor_one             //test 3
    ldr x1, =name_play_one
    bl report_test

    bl test_play_floor_two             //test 4
    ldr x1, =name_play_two
    bl report_test

    bl test_play_all_paths             //test 5
    ldr x1, =name_play_all
    bl report_test

    bl test_show_boss                  //test 6
    ldr x1, =name_show_boss
    bl report_test

    ldr x1, =tests_passed
    ldr w1, [x1]                        //%d = tests passed
    ldr x2, =tests_run
    ldr w2, [x2]                        //%d = tests run
    ldr x0, =fmt_summary
    bl printf

    ldr x1, =tests_passed
    ldr w1, [x1]
    ldr x2, =tests_run
    ldr w2, [x2]
    mov w0, #0                          //exit code 0 if all passed
    cmp w1, w2
    b.eq main_done
    mov w0, #1                          //exit code 1: something failed
main_done:
    ldp fp, lr, [sp], dealloc
    ret
