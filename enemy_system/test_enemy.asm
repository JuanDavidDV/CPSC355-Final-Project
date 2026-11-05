// To compile & run:
// m4 enemy.asm > enemy.s
// m4 test_enemy.asm > test_enemy.s
// gcc enemy.s test_enemy.s -o test_enemy
// ./test_enemy


.include "enemy.inc"

.global main
.extern printf
.extern init_enemy
.extern damage_enemy
.extern enemy_defend

.data
    fmt_health: .string "Enemy Health: %d\n"
    fmt_is_defending: .string "Enemy is defending: %d\n"
    fmt_damage: .string "Enemy Damage: %d\n"

.bss
.balign 8
    test_enemy: .skip ENEMY_SIZE

.text

main:
    stp x29, x30, [sp, -16]!
    mov x29, sp

    // Initialize enemy to Floor 1 and print health, expected output: 50
    ldr x0, =test_enemy
    mov w1, #1
    mov x2, #1
    bl init_enemy

    ldr x0, =test_enemy
    ldrh w1, [x0, #ENEMY_HEALTH]
    ldr x0, =fmt_health
    bl printf

    // Print Floor 1 Enemy damage, expected output: 10
    ldr x0, =test_enemy
    ldrh w1, [x0, #ENEMY_DAMAGE]
    ldr x0, =fmt_damage
    bl printf


    // Apply 10 damage to enemy and print, expected output: 40
    ldr x0, =test_enemy
    mov w2, #10
    bl damage_enemy

    ldr x0, =test_enemy
    ldrh w1, [x0, #ENEMY_HEALTH]
    ldr x0, =fmt_health
    bl printf


    // Initialize enemy defending, expected output: 1
    ldr x0, =test_enemy
    bl enemy_defend

    ldr x0, =test_enemy
    ldrb w1, [x0, #ENEMY_DEFENDING]
    ldr x0, =fmt_is_defending
    bl printf


    // Apply 10 more damage, expected output: 35 (5 damage taken due to defending)
    ldr x0, =test_enemy
    mov w2, #10
    bl damage_enemy

    ldr x0, =test_enemy
    ldrh w1, [x0, #ENEMY_HEALTH]
    ldr x0, =fmt_health
    bl printf


    // Check Defending flag, expected output: 0 (no longer defending)
    ldr x0, =test_enemy
    ldrb w1, [x0, #ENEMY_DEFENDING]
    ldr x0, =fmt_is_defending
    bl printf


    // Kill enemy-- print health, expected output: 0
    ldr x0, =test_enemy
    mov w2, #50
    bl damage_enemy

    ldr x0, =test_enemy
    ldrh w1, [x0, #ENEMY_HEALTH]
    ldr x0, =fmt_health
    bl printf


    // Initialize enemy to Floor 2 and print health, expected output: 80
    ldr x0, =test_enemy
    mov w1, #2
    mov x2, #1
    bl init_enemy

    ldr x0, =test_enemy
    ldrh w1, [x0, #ENEMY_HEALTH]
    ldr x0, =fmt_health
    bl printf

    // Print Floor 2 Enemy damage, expected output: 20
    ldr x0, =test_enemy
    ldrh w1, [x0, #ENEMY_DAMAGE]
    ldr x0, =fmt_damage
    bl printf


    ldp x29, x30, [sp], #16
    mov w0, #0
    ret
