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