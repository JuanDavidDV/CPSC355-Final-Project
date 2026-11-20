//Simple player system in ARM64 assembly
// Player struct contains health, max health, damage, and an ID
// health: Current health of the player (2 bytes)
// max_health: Maximum health the player can have (2 bytes)
// damage: Damage the player can inflict (2 bytes)
// id: Unique identifier for the player (8 bytes)

.global init_player
.global damage_player
.global heal_player
.global increase_max_health
.global increase_damage

.include "player.inc" // Include the player.inc file for struct offsets and sizes

.text

init_player:
    mov     w1, #100              // Initial health = 100
    mov     w2, #100              // Max health = 100
    mov     w3, #25               // Damage = 25
    mov     x4, #42               // ID = 42

    // Note: Since main passed the struct pointer in x0, we use x0 here!
    strh    w1, [x0, #PLAYER_HEALTH]     
    strh    w2, [x0, #PLAYER_MAX_HEALTH] 
    strh    w3, [x0, #PLAYER_DAMAGE]     
    str     x4, [x0, #PLAYER_ID]         

    ret

//Function to apply damage to the player. It takes the player struct pointer in x0 and the damage amount in w2.
damage_player:
    //damage stored in w2
    ldrh    w1, [x0, #PLAYER_HEALTH]     // Load current health

    sub     w1, w1, w2                   // Subtract damage from health

    // Ensure health doesn't drop below 0
    cmp     w1, #0
    b.ge    store_health                 // If health >= 0, skip clamping
    mov     w1, #0                       // Otherwise, clamp health to 0

    store_health:
        strh    w1, [x0, #PLAYER_HEALTH]     // Store updated health back
        ret

//Function to heal the player. It takes the player struct pointer in x0 and the healing amount in w3.
heal_player:
    // healing amount stored in w3
    ldrh    w1, [x0, #PLAYER_HEALTH]     // Load current health
    ldrh    w2, [x0, #PLAYER_MAX_HEALTH] // Load max health

    add     w1, w1, w3                   // Add healing amount (w3) to current health

    // Ensure health doesn't exceed max health
    cmp     w1, w2
    ble     store_heal                    // If health <= max health, skip clamping
    mov     w1, w2                        // Otherwise, clamp health to max health

    store_heal:
        strh    w1, [x0, #PLAYER_HEALTH]     // Store updated health back
        ret

// Function to increase the player's max health. It takes the player struct pointer in x0 and the increase amount in w2.
increase_max_health:
    // increase amount stored in w2
    ldrh    w1, [x0, #PLAYER_MAX_HEALTH] // Load current max health

    add     w1, w1, w2                   // Add increase amount (w2) to max health

    strh    w1, [x0, #PLAYER_MAX_HEALTH] // Store updated max health back
    ret

// Function to increase the player's damage. It takes the player struct pointer in x0 and the increase amount in w2.
increase_damage:
    // increase amount stored in w2
    ldrh    w1, [x0, #PLAYER_DAMAGE]     // Load current damage

    add     w1, w1, w2                   // Add increase amount (w2) to damage

    strh    w1, [x0, #PLAYER_DAMAGE]     // Store updated damage back
    ret
