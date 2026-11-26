//tests: 
//1) map_init puts player back on floor 1
//2) map_next_floor moves up one floor and flags when the boss is next
//3) map_play_floor on floor 1
//4) map_play_floor on floor 2
//5) map_play_floor accepts accepts path 1, path 2 and path 3
//6) map_show_boss prints the map and does not change the floor
//for some of these tests you must enter your input direclty from your keyboard

define(fp, x29)     //frame pointer
define(lr, x30)     //link register

.equ PATH_CHOICES, 3    //creates constant value 3 for path choices

    .section .rodata
    .balign 4

messgae_header: .asciz "\nMap Tests\n"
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

report_test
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


