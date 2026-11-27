// main.asm - Runs the whole Dungeon Battle game (AArch64).
//
// Structure:
//   play_game          plays ONE complete game from floor 1 to the boss and returns
//                      w0 = 1 if the player beat the boss, 0 if the player lost.
//   main               prints the title, calls play_game, then asks "Play again?"
//                      (1 = start a fresh game, 0 = quit).
//   show_player_status prints the player's HP, attack and heals left. It is called
//                      from map.asm (between the dungeon map and the path choices).
//
// One game:
//   1. Seed the random numbers, create the player, give the player all heals
//      and show the player's info.
//   2. For each floor: the map is shown with the player's status, the player
//      picks a path (map.asm), then fights enemy_count enemies one after
//      another (enemy.asm + combat.asm).
//   3. After a floor is cleared the player chooses an upgrade (combat.asm) and
//      the player's HP is restored to full. Unused heals carry over to the next floor.
//   4. When map_next_floor says the boss is next, show the boss door. The boss
//      fight has its own supply of heals, so the heals are set to BOSS_HEALS.
//   5. If the player loses any fight the game ends right away.
//
// Stopping the game: Ctrl+C quits at any time. Ctrl+D (end of input) at any
// prompt also quits.
//
// To change which boss fight runs, change the name in the next line:
//   combat_boss_run    = boss fight in combat.asm (Sergio, uses boss_init / boss_turn)
//   start_boss_battle  = boss fight in boss.asm   (Parsa)
define(boss_fight, combat_boss_run)

// Functions used from other files:
//   map.asm    : map_init, map_play_floor, map_next_floor, map_show_boss
//                (also the shared variables current_floor and enemy_count)
//   player.asm : init_player, heal_player
//   enemy.asm  : init_enemy
//   combat.asm : combat_run, combat_choose_upgrade, combat_boss_run
//                (also the shared variable heals_left, which must be .global in combat.asm)
//   boss.asm   : start_boss_battle  (only if selected above)

define(fp, x29)                         // frame pointer
define(lr, x30)                         // link register

.include "player.inc"
.include "enemy.inc"

.equ MAX_HEALS,  7                      // heals for floors 1 and 2 together (must match MAX_HEALS in combat.asm)
.equ BOSS_HEALS, 3                      // heals in the boss fight (must match START_POTIONS in boss.inc)

        .data
        .balign 8
player_ptr:     .quad 0                 // address of the player struct while a game is running, otherwise 0

msg_title:      .asciz "\n===== DUNGEON BATTLE =====\n"
fmt_hero:       .asciz "\n--- YOUR HERO ---\nHP: %d/%d\nAttack: %d\nHealing potions: %d/%d (shared by floors 1 and 2)\nClear every floor and defeat the Dungeon Lord to win!\n"
fmt_status:     .asciz "\n--- PLAYER STATUS ---\nHP: %d/%d | Attack: %d | Healing potions left: %d/%d\n"
fmt_rest:       .asciz "\nFloor %d cleared! You rest, and your HP is restored to full (%d/%d).\n"
fmt_carry:      .asciz "Healing potions left: %d/%d (potions you did not use carry over to the next floor).\n"
fmt_boss_heals: .asciz "Your healing potions are now %d/%d. The Dungeon Lord's fight has its own fixed supply of potions, so everyone starts it with the same number: if you had none left you get them back, and any extra you saved on floors 1 and 2 do not carry over.\n"
msg_again:      .asciz "\nPlay again? (1 = yes, 0 = no): "
msg_invalid:    .asciz "Invalid choice. Please type 1 or 0.\n"
msg_thanks:     .asciz "\nThanks for playing!\n"
fmt_int:        .asciz "%d"
fmt_char:       .asciz "%c"

        .text

//=====================================
// status_print
// Purpose : print the player's HP, max HP, attack and heals.
//           Prints nothing if no game is running (player_ptr is 0).
// Inputs  : w0 = heals left       w1 = heals at the start
// Outputs : none
// Overwrites: x0 - x7
//=====================================

alloc = -(16 + 0 * 8) & -16             // frame pointer + link register only
dealloc = -alloc

status_print:
        stp     fp, lr, [sp, alloc]!
        mov     fp, sp

        mov     w4, w0                          // %d = heals left
        mov     w5, w1                          // %d = heals at the start
        ldr     x7, =player_ptr
        ldr     x7, [x7]                        // x7 = player struct, or 0 if no game is running
        cmp     x7, #0
        b.eq    sp_done

        ldrh    w1, [x7, #PLAYER_HEALTH]        // %d = current HP
        ldrh    w2, [x7, #PLAYER_MAX_HEALTH]    // %d = max HP
        ldrh    w3, [x7, #PLAYER_DAMAGE]        // %d = attack
        ldr     x0, =fmt_status
        bl      printf
sp_done:
        ldp     fp, lr, [sp], dealloc
        ret

//=====================================
// show_player_status
// Purpose : print the player's status with the heals of floors 1 and 2.
//           map.asm calls this between the dungeon map and the path choices.
// Inputs  : none        Outputs: none
// Overwrites: x0 - x7
//=====================================

alloc = -(16 + 0 * 8) & -16             // frame pointer + link register only
dealloc = -alloc

        .global show_player_status
show_player_status:
        stp     fp, lr, [sp, alloc]!
        mov     fp, sp

        ldr     x0, =heals_left
        ldr     w0, [x0]                        // heals the player still has (combat.asm)
        mov     w1, #MAX_HEALS
        bl      status_print

        ldp     fp, lr, [sp], dealloc
        ret

//=====================================
// play_game
// Purpose : play one complete game (all floors, upgrades and the boss).
// Inputs  : none
// Outputs : w0 = 1 if the player beat the boss, 0 if the player lost
//=====================================

define(player_reg, x19)                 // pointer to the player struct (lives in this stack frame)
define(count_reg, w20)                  // enemies still left to fight on this floor

.equ PLAYER_OFF, 32                     // player struct at fp + 32 (16 bytes)
.equ ENEMY_OFF,  48                     // enemy struct at fp + 48 (16 bytes)

alloc = -(16 + 2 * 8 + PLAYER_SIZE + ENEMY_SIZE) & -16     // fp + lr, x19 and x20, player, enemy = 64
dealloc = -alloc

        .global play_game
play_game:
        stp     fp, lr, [sp, alloc]!
        mov     fp, sp
        stp     x19, x20, [fp, 16]

        bl      map_init                        // seed the random numbers, start on floor 1

        add     player_reg, fp, #PLAYER_OFF
        mov     x0, player_reg
        bl      init_player                     // starting health, max health and damage

        ldr     x1, =player_ptr
        str     player_reg, [x1]                // lets status_print find the player

        ldr     x1, =heals_left
        mov     w2, #MAX_HEALS
        str     w2, [x1]                        // a new game starts with all heals

        ldrh    w1, [player_reg, #PLAYER_HEALTH]
        ldrh    w2, [player_reg, #PLAYER_MAX_HEALTH]
        ldrh    w3, [player_reg, #PLAYER_DAMAGE]
        mov     w4, #MAX_HEALS                  // %d = healing potions the player starts with
        mov     w5, #MAX_HEALS                  // %d = most potions for floors 1 and 2 (7/7 at the start)
        ldr     x0, =fmt_hero
        bl      printf                          // show the player's starting info and potions

floor_loop:
        bl      map_play_floor                  // roll paths, show map + player status, player chooses (sets enemy_count)

        ldr     x1, =enemy_count
        ldr     count_reg, [x1]                 // how many enemies are on this floor

enemy_loop:
        cmp     count_reg, #0
        b.le    floor_done                      // no enemies left: floor is cleared

        add     x0, fp, #ENEMY_OFF              // x0 = enemy struct
        ldr     x1, =current_floor
        ldr     w1, [x1]                        // w1 = floor number
        mov     w2, count_reg                   // x2 = enemy ID (counts down on each floor)
        bl      init_enemy

        mov     x0, player_reg
        add     x1, fp, #ENEMY_OFF
        bl      combat_run                      // w0 = 1 if the player won
        cmp     w0, #1
        b.ne    game_lost                       // the player lost: game over

        sub     count_reg, count_reg, #1
        b       enemy_loop

floor_done:
        mov     x0, player_reg
        bl      combat_choose_upgrade           // weapon or armour upgrade

        mov     x0, player_reg
        ldrh    w3, [player_reg, #PLAYER_MAX_HEALTH]
        bl      heal_player                     // healing by max health always refills to max

        ldr     x1, =current_floor
        ldr     w1, [x1]                        // %d = the floor that was just cleared
        ldrh    w2, [player_reg, #PLAYER_HEALTH]
        ldrh    w3, [player_reg, #PLAYER_MAX_HEALTH]
        ldr     x0, =fmt_rest
        bl      printf

        bl      map_next_floor                  // w0 = 1 when the boss is next
        cmp     w0, #1
        b.eq    boss_next

        ldr     x1, =heals_left
        ldr     w1, [x1]                        // %d = heals the player kept for the next floor
        mov     w2, #MAX_HEALS
        ldr     x0, =fmt_carry
        bl      printf
        b       floor_loop                      // more floors to go

boss_next:
        mov     w1, #BOSS_HEALS                 // %d = potions now
        mov     w2, #BOSS_HEALS                 // %d = potions at the start of the boss fight
        ldr     x0, =fmt_boss_heals
        bl      printf                          // right after "You rest": why the potions are 3/3 for the boss fight

        bl      map_show_boss

        mov     w0, #BOSS_HEALS
        mov     w1, #BOSS_HEALS
        bl      status_print                    // status before the boss fight

        mov     x0, player_reg
        bl      boss_fight                      // w0 = 1 if the player beat the boss
        b       game_done

game_lost:
        mov     w0, #0

game_done:
        ldr     x1, =player_ptr
        str     xzr, [x1]                       // the game is over: the player struct is about to disappear
        ldp     x19, x20, [fp, 16]
        ldp     fp, lr, [sp], dealloc
        ret

//=====================================
// main
// Purpose : run games until the player chooses to quit.
// Inputs  : none        Outputs: w0 = 0
//=====================================

define(scan_ok_reg, w19)                // value returned by scanf

.equ SCAN_OFF, 24                       // scanf stores the "play again" number here (4 bytes)
.equ CHAR_OFF, 28                       // scanf stores one flushed character here (1 byte)

alloc = -(16 + 8 + 8) & -16             // fp + lr, saved x19, scanf slots = 32
dealloc = -alloc

        .global main
main:
        stp     fp, lr, [sp, alloc]!
        mov     fp, sp
        str     x19, [fp, 16]

new_game:
        ldr     x0, =msg_title
        bl      printf

        bl      play_game                       // the boss fight prints its own victory / defeat message

ask_again:
        ldr     x0, =msg_again
        bl      printf

        ldr     x0, =fmt_int
        add     x1, fp, #SCAN_OFF               // scanf stores the number here
        bl      scanf                           // w0 = 1 if a number was read, 0 if not, -1 at end of input
        cmp     w0, #0
        b.lt    main_done                       // end of input: quit
        mov     scan_ok_reg, w0

flush_loop:                                     // drop the rest of the line, one character at a time
        ldr     x0, =fmt_char
        add     x1, fp, #CHAR_OFF
        bl      scanf
        cmp     w0, #1
        b.ne    flush_done                      // end of input: stop flushing
        ldrb    w0, [fp, #CHAR_OFF]
        cmp     w0, #10                         // newline?
        b.ne    flush_loop
flush_done:

        cmp     scan_ok_reg, #1
        b.ne    again_bad                       // the player did not type a number

        ldr     w0, [fp, #SCAN_OFF]
        cmp     w0, #1
        b.eq    new_game                        // 1: start again from the beginning
        cmp     w0, #0
        b.eq    main_done                       // 0: quit

again_bad:
        ldr     x0, =msg_invalid
        bl      printf
        b       ask_again

main_done:
        ldr     x0, =msg_thanks
        bl      printf

        mov     w0, #0                          // return 0 from main
        ldr     x19, [fp, 16]
        ldp     fp, lr, [sp], dealloc
        ret