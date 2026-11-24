define(fp, x29)     //define frame pointer
define(lr, x30)     //define link register

//constant variables
.equ NUM_PATHS, 3    //constant value for number of paths, front, left, straight
.equ BOSS_FLOOR, 3   
.equ USE_FIXED_SEED, 0   
.equ FIXED_SEED, 12345       //randomnier

    .data
    .balign 4

     .global current_floor
current_floor:  .word 1
        .global chosen_diff
chosen_diff:    .word 1
        .global enemy_count
enemy_count:    .word 1
 
rng_state:      .word 1                //current state of the random generator
path_diff:      .word 1, 1, 1          //difficulty of path 0, 1, 2 this floor

.balign 16
path_names:
    .asciz "Left"
    .balign 16
    .asciz "Straight"
    .balign 16
    .asciz "Right"
    .balign 16
diff_names:
    .asciz "Easy"
    .balign 16
    .asciz "Medium"
    .balign 16
    .asciz "Hard"

str_cleared: .asciz "CLEARED"
str_here: .asciz "<== YOU ARE HERE"
str_locked: .asciz "locked"

msg_map_title:  .asciz "\nDUNGEON MAP\n"
fmt_map_floor:  .asciz "[ Floor %d ]%s\n"
fmt_map_boss:   .asciz "[ FINAL BOSS ]%s\n"

msg_fork:
    .ascii "\n[1] LEFT trench (difficulty: ?)\n"
    .ascii "You stand here [2] STRAIGHT trench  (difficulty: ?)\n"
    .asciz "[3] RIGHT trench (difficulty: ?)\n\n"

fmt_choose: .asciz "Which path do you take (1-%d)? "
msg_invalid: .asciz "Invalid choice. Please type a number from the list.\n"
fmt_int: .asciz "%d"

fmt_resolve: 
    .ascii "\nYou take the %s trench...\n"
    .ascii "The trench feels %s.\n"
    .asciz "Enemies ahead: %d\n"

msg_boss:       
    .asciz "\nThe trenches end. A huge door opens... the FINAL BOSS awaits!\n"
 
    .text

define(state_addr_reg, x1) //address of rng_state
define(state_reg, w2)      //the generator state
define(mult_reg, w3)       //multiplier
define(incr_reg, w4)       //increment

rng_next:
    ldr state_addr_reg, =rng_state
    ldr state_reg, [state_addr_reg]       // old state
    ldr mult_reg, =1664525
    ldr incr_reg, =1013904223
    mul state_reg, state_reg, mult_reg    // state * multiplier
    add state_reg, state_reg, incr_reg    // + increment
    str state_reg, [state_addr_reg]       // save new state
    lsr w0, state_reg, #16                // keep the top 16 bits
    ret

define(range_n_reg, w5) // the n we were given
define(quotient_reg, w6) // random / n
 
alloc = -(16 + 0 * 8) & -16 // frame pointer + link register only
dealloc = -alloc

    .global rng_range
rng_range:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    mov range_n_reg, w0                   // keep n (rng_next only uses x0-x4)
    bl rng_next                          // w0 = random 0..65535
    udiv quotient_reg, w0, range_n_reg     // quotient = w0 / n
    msub w0, quotient_reg, range_n_reg, w0 // w0 = w0 - quotient * n  =  w0 mod n

    ldp fp, lr, [sp], dealloc
    ret

alloc = -(16 + 0 * 8) & -16             // frame pointer + link register only
dealloc = -alloc
 
rng_seed:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    .if USE_FIXED_SEED
    mov w0, #FIXED_SEED
    .else
    mov x0, #0
    bl time                   // x0 = seconds since 1970
    .endif

    ldr x1, =rng_state
    str w0, [x1]

    ldp fp, lr, [sp], dealloc
    ret

alloc = -(16 + 0 * 8) & -16             // frame pointer + link register only
dealloc = -alloc
 
    .global map_init
map_init:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    bl rng_seed

    ldr x1, =current_floor
    mov w2, #1
    str w2, [x1]

    ldp fp, lr, [sp], dealloc
    ret

    define(diff_base_reg, x19)              // address of path_diff
define(path_count_reg, x20)             // loop counter: which path we are rolling
 
alloc = -(16 + 2 * 8) & -16             // frame pointer + link register, x19 and x20
dealloc = -alloc
 
roll_path_difficulties:
        stp     fp, lr, [sp, alloc]!
        mov     fp, sp
        stp     x19, x20, [fp, 16]
 
        ldr     diff_base_reg, =path_diff
        mov     path_count_reg, #0              // start with path 0
rpd_loop:
    cmp path_count_reg, #NUM_PATHS
    b.ge rpd_done                        // stop after the last path

    mov w0, #3
    bl rng_range                       // w0 = 0, 1 or 2
    add w0, w0, #1                      // w0 = 1, 2 or 3
    str w0, [diff_base_reg, path_count_reg, lsl #2]  // path_diff[i] = w0 (4 bytes each)

    add path_count_reg, path_count_reg, #1           // next path
    b rpd_loop
rpd_done:
    ldp x19, x20, [fp, 16]
    ldp fp, lr, [sp], dealloc
    ret

define(cur_floor_reg, w19)              // the floor the player is on
define(draw_floor_reg, w20)             // the floor being drawn right now
define(status_reg, x21)                 // address of the status text for that floor
 
alloc = -(16 + 3 * 8) & -16             // frame pointer + link register, x19 to x21 (40, rounded up to 48)
dealloc = -alloc
 
show_map:
    stp fp, lr, [sp, alloc]!
    mov fp, sp
    stp x19, x20, [fp, 16]
    str x21, [fp, 32]

    ldr x0, =msg_map_title
    bl printf

    ldr x1, =current_floor
    ldr cur_floor_reg, [x1]
    mov draw_floor_reg, #1              // start drawing at floor 1
 
map_loop:
    cmp draw_floor_reg, #BOSS_FLOOR
    b.gt map_done                        // drew floors 1 .. BOSS_FLOOR

    // choose the status text for this floor
    cmp draw_floor_reg, cur_floor_reg
    b.lt map_cleared                     // drawn floor < current floor
    b.eq map_here                        // drawn floor == current floor
    ldr status_reg, =str_locked       // otherwise it is still ahead
    b map_print
map_cleared:
    ldr status_reg, =str_cleared
    b map_print
map_here:
    ldr status_reg, =str_here

map_print:
    cmp draw_floor_reg, #BOSS_FLOOR
    b.eq map_print_boss
    ldr x0, =fmt_map_floor
    mov w1, draw_floor_reg              // %d = floor number
    mov x2, status_reg                  // %s = status text
    bl printf
    b map_next
map_print_boss:
    ldr x0, =fmt_map_boss
    mov x1, status_reg                  // %s = status text
    bl printf

map_next:
    add draw_floor_reg, draw_floor_reg, #1
    b map_loop

map_done:
    ldr x21, [fp, 32]
    ldp x19, x20, [fp, 16]
    ldp fp, lr, [sp], dealloc
    ret

alloc = -(16 + 0 * 8) & -16             // frame pointer + link register only
dealloc = -alloc
 
flush_line:
    stp fp, lr, [sp, alloc]!
    mov fp, sp
fl_loop:
    bl getchar                // w0 = next character, or -1 at end of input
    cmp w0, #10                // newline?
    b.eq fl_done
    cmp w0, #-1                // end of input?
    b.ne fl_loop
fl_done:
    ldp fp, lr, [sp], dealloc
    ret

define(scan_result_reg, w19)            // value returned by scanf
 
alloc = -(16 + 8 + 8) & -16             // frame pointer + link register, saved x19, one 8-byte slot for scanf
dealloc = -alloc
 
choose_path:
    stp fp, lr, [sp, alloc]!
    mov fp, sp
    str x19, [fp, 16]

cp_ask:
    ldr x0, =fmt_choose
    mov w1, #NUM_PATHS
    bl printf

    ldr x0, =fmt_int
    add x1, fp, #24            // scanf stores the number here
    bl scanf                  // w0 = 1 if a number was read,
                                    //0 if not a number, -1 at end of input
    cmp w0, #0
    b.lt cp_eof                 // no more input at all: quit the game
    mov scan_result_reg, w0    // remember the scanf result
    bl flush_line             // drop the rest of the line (once!)

    cmp scan_result_reg, #1
    b.ne cp_bad                 // the player did not type a number

    ldr w1, [fp, 24]           // w1 = the number typed
    cmp w1, #1
    b.lt cp_bad                 // below 1
    cmp w1, #NUM_PATHS
    b.gt cp_bad                 // above the number of paths

    sub w0, w1, #1             // convert 1..3 to 0..2
    b cp_done

cp_bad:
    ldr x0, =msg_invalid
    bl printf
    b cp_ask

cp_eof:
    mov w0, #1
    bl exit

cp_done:
    ldr x19, [fp, 16]
    ldp fp, lr, [sp], dealloc
    ret

define(path_num_w_reg, w19) // the chosen path (32-bit view)
define(path_num_reg, x19) // the chosen path (64-bit view, used for addressing)
define(diff_reg, w20) // difficulty of the chosen path
define(enemies_reg, w21) // number of enemies
 
alloc = -(16 + 3 * 8) & -16 // frame pointer + link register, x19 to x21 (40, rounded up to 48)
dealloc = -alloc
 
resolve_path:
    stp fp, lr, [sp, alloc]!
    mov fp, sp
    stp x19, x20, [fp, 16]
    str x21, [fp, 32]

    mov path_num_w_reg, w0 // upper half of x19 becomes zero

    ldr x1, =path_diff
    ldr diff_reg, [x1, path_num_reg, lsl #2]   // difficulty = path_diff[path]
    ldr x1, =chosen_diff
    str diff_reg, [x1]
    
    ldr x1, =current_floor
    ldr enemies_reg, [x1]                      // current floor
    add enemies_reg, enemies_reg, diff_reg     // + difficulty
    add enemies_reg, enemies_reg, #1           // + 1
    lsr enemies_reg, enemies_reg, #1           // / 2
    ldr x1, =enemy_count
    str enemies_reg, [x1]

    // printf(fmt_resolve, path name, difficulty name, enemy count)
    ldr x0, =fmt_resolve
    ldr x1, =path_names
    add x1, x1, path_num_reg, lsl #4           // path name = table + number * 16
    ldr x2, =diff_names
    sub w3, diff_reg, #1 // difficulty 1..3 -> 0..2
    add x2, x2, x3, lsl #4 // difficulty name = table + number * 16
    mov w3, enemies_reg  // enemy count
    bl printf

    ldr x21, [fp, 32]
    ldp x19, x20, [fp, 16]
    ldp fp, lr, [sp], dealloc
    ret

alloc = -(16 + 0 * 8) & -16             // frame pointer + link register only
dealloc = -alloc
 
    .global map_play_floor
map_play_floor:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    bl roll_path_difficulties
    bl show_map
    ldr x0, =msg_fork
    bl printf
    bl choose_path            // w0 = path number
    bl resolve_path           // uses w0 from choose_path

    ldp fp, lr, [sp], dealloc
    ret

    .global map_next_floor
map_next_floor:
    ldr x1, =current_floor
    ldr w2, [x1]
    add w2, w2, #1             // current_floor++
    str w2, [x1]

    mov w0, #0                 // assume the boss is not next yet
    cmp w2, #BOSS_FLOOR
    b.lt mnf_done
    mov w0, #1                 // reached the boss floor
mnf_done:
    ret

alloc = -(16 + 0 * 8) & -16             // frame pointer + link register only
dealloc = -alloc
 
    .global map_show_boss
map_show_boss:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    bl show_map
    ldr x0, =msg_boss
    bl printf

    ldp fp, lr, [sp], dealloc
    ret
