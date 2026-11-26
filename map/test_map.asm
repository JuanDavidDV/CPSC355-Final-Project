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
