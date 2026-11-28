//1. Run m4 on both files to expand the .include macros into .s files
// m4 player/player.asm > build_test/player.s
// m4 tests/test_player.asm > build_test/test_player.s
// gcc -Wa,-Iplayer build_test/player.s build_test/test_player.s -o build_test/test_player
// ./build_test/test_player

//2. Compile the generated .s files together with gcc
//gcc test.s player.s -o game

//# 3. Run program
//./game

.global main
.extern printf
.extern init_player
.extern damage_player
.extern heal_player
.extern increase_max_health
.extern increase_damage

.include "player.inc" // Include the player.inc file for struct offsets and sizes

.section .data
    fmt_out:        .string "Player Health: %d\n"
    
.text

// Main function: Initializes a player struct, applies damage, heals, and prints health values.
//Mainly for testing the player system functions.
main:

    sub     sp, sp, #32
    stp     x29, x30, [sp, #16]   // Save fp and lr in the upper 16 bytes
    mov     x29, sp               // Set frame pointer

    //  Pass the address of the player struct (located at sp + 0) to init_player
    mov     x0, sp             
    bl      init_player

    // Pass the player pointer to damage_player
    mov     x0, sp    
    mov    w2, #50               // Set damage amount to 50     
    bl      damage_player      

    // Print player health after damage (health should be 50)
    ldr     x0, =fmt_out  // Load format string
    ldrh     w1, [sp, #PLAYER_HEALTH]  // Load player health
    bl      printf                     // Call printf with the health value

    // Pass the player pointer to upgrade player max health (should be set to 110)
    mov    x0, sp
    mov w2, #10 //set health upgrade amount to 10
    bl      increase_max_health

    // Pass the player pointer to heal player
    mov    x0, sp
    mov    w3, #60               // Set healing amount to 60
    bl      heal_player

    // Print player health after healing (health should be 110)
    ldr    x0, =fmt_out  // Load format string
    ldrh   w1, [sp, #PLAYER_HEALTH]  // Load player health
    bl      printf                     // Call printf with the health value

    ldp     x29, x30, [sp, #16]
    add     sp, sp, #32         

    mov     x0, #0               
    ret
