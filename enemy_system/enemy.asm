.include "enemy.inc"

.global init_enemy

.text

// Pass enemy struct (x0), floor number (w1) and ID for enemy (x2)
init_enemy:
    cmp w1, #1      // Cmp floor number to decide enemy difficulty
    b.eq floor_one

    // Else floor two:
    mov w1, #80
    mov w3, #80
    mov w4, #20
    mov w5, #0

    strh w1, [x0, #ENEMY_HEALTH]
    strh w3, [x0, #ENEMY_MAX_HEALTH]
    strh w4, [x0, #ENEMY_DAMAGE]
    strb w5, [x0, #ENEMY_DEFENDING]
    str x2, [x0, #ENEMY_ID]

    ret

floor_one:
    mov w1, #50
    mov w3, #50
    mov w4, #10
    mov w5, #0

    strh w1, [x0, #ENEMY_HEALTH]
    strh w3, [x0, #ENEMY_MAX_HEALTH]
    strh w4, [x0, #ENEMY_DAMAGE]
    strb w5, [x0, #ENEMY_DEFENDING]
    str x2, [x0, #ENEMY_ID]

    ret


// Damage to enemy. 
// x0 - Enemy struct. w2 - Incoming damage
damage_enemy:
    ldrh w1, [x0, #ENEMY_HEALTH]
    ldrb w3, [x0, #ENEMY_DEFENDING]

    cmp w3, #1
    b.eq defending
    b apply_damage

// If enemy is defending, halve incoming damage
defending:
    lsr w2, w2, #1
    mov w3, #0
    strb w3, [x0, #ENEMY_DEFENDING]

// Apply damage to enemy health
apply_damage:
    sub w1, w1, w2      // Subtract from health
    cmp w1, #0          // Check if negative
    b.ge store_health 
    mov w1, #0

store_health:
    strh w1, [x0, #ENEMY_HEALTH]
    ret


// Set ENEMY_DEFENDING flag to 1 to indicate enemy is defending (takes 50% less damage from attack)
enemy_defend:
    mov w1, #1
    strb w1, [x0, #ENEMY_DEFENDING]
    ret

