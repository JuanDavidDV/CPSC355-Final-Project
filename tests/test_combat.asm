// test_combat.asm - tests for combat.asm
//
// Tests (they run in this order, the order matters because of the keyboard input):
//  1) combat_choose_upgrade, option 1: weapon +10 attack, returns 1
//  2) combat_choose_upgrade, option 2: armor +20 max HP, returns 2, current HP unchanged
//  3) combat_choose_upgrade rejects bad input (9, abc, 0) and asks again until it gets a 2
//  4) combat_run win: returns 1, enemy HP is 0, enemy_count goes down by 1
//  5) combat_run win with enemy_count already 0: enemy_count stays 0 (never below 0)
//  6) heal: HP goes up by HEAL_AMOUNT and heals_left goes down by 1
//  7) heals_left keeps its value from one fight to the next on the same floor
//  8) no heals left: choosing Heal is refused, no HP is gained and the player asks again
//  9) floor goes DOWN (new game): heals_left is refilled to MAX_HEALS
// 10) defend: the enemy hit is halved (HP is 95 or 100, never 90). 6 fights
// 11) combat_boss_run win: returns 1, boss never gets a turn if it dies on the first hit
// 12) combat_boss_run heal: +PLAYER_HEAL_AMOUNT HP, then the boss hits for BOSS_START_DAMAGE or defends
// 13) combat_run lose: returns 0, player HP = 0, heals_left refilled, enemy_count unchanged
// 14) combat_boss_run lose: returns 0, player HP = 0
//
// How the fights are controlled (so the result does not depend on luck):
//   - the test builds the player and the enemy by hand (setup_player / setup_enemy)
//   - the enemy gets 1 HP and 0 damage in the tests that only need a quick win
//   - tests 13 and 14 end when the player dies, that takes a random number of turns,
//     so they are the LAST tests and the input ends with a lot of "2" (defend) lines
//
// The menu choices come from the keyboard (or from a pipe). Input needed, in order:
//   tests 1-9   : 1 | 2 | 9 abc 0 2 | 1 | 1 | 3 1 | 1 | 3 1 | 1 1
//   test 10     : (2 1) six times
//   tests 11-12 : 1 | 3 1
//   tests 13-14 : many lines with 2
//
// Build (from inside the combat folder):
//   mkdir -p build
//   m4 ../map/map.asm > build/map.s
//   m4 ../player/player.asm > build/player.s
//   m4 ../enemy/enemy.asm > build/enemy.s
//   m4 ../boss/boss.asm > build/boss.s
//   m4 combat.asm > build/combat.s
//   m4 test_combat.asm > build/test_combat.s
//   gcc -Wa,-I../player -Wa,-I../enemy -Wa,-I../boss -Wa,-I. -o build/combat_test build/map.s build/player.s build/enemy.s build/boss.s build/combat.s build/test_combat.s
//
// Run (all the input is sent automatically):
//   { printf '1\n2\n9\nabc\n0\n2\n1\n1\n3\n1\n1\n3\n1\n1\n1\n'; printf '2\n1\n%.0s' 1 2 3 4 5 6; printf '1\n3\n1\n'; yes 2 | head -200; } | ./build/combat_test

define(fp, x29)     // frame pointer
define(lr, x30)     // link register

.include "player/player.inc"
.include "enemy/enemy.inc"
.include "boss/boss.inc"

// values the tests expect. If the group changes them in combat.asm, change them here too.
.equ TEST_MAX_HEALS,   7        // MAX_HEALS in combat.asm
.equ TEST_HEAL_AMOUNT, 20       // HEAL_AMOUNT in combat.asm
.equ TEST_UPGRADE_DMG, 10       // UPGRADE_DAMAGE in combat.asm
.equ TEST_UPGRADE_HP,  20       // UPGRADE_MAX_HEALTH in combat.asm
.equ START_HP,         100      // player HP / max HP used by the tests
.equ START_ATTACK,     25       // player attack used by the tests
.equ ENEMY_FULL_HP,    50       // max HP given to the test enemy
.equ DEFEND_ROUNDS,    6        // fights played by the defend test

// HP the player must have after boss heal test (50 HP + potion, then the boss hits or defends)
.equ BOSS_HEAL_START,  50
.equ BOSS_HEAL_HI,     BOSS_HEAL_START + PLAYER_HEAL_AMOUNT                      // boss defended
.equ BOSS_HEAL_LO,     BOSS_HEAL_START + PLAYER_HEAL_AMOUNT - BOSS_START_DAMAGE  // boss attacked

    .section .rodata
    .balign 4

message_header:     .asciz "\nCombat Tests\n"
message_input_note: .asciz "\n(The menu choices are read from the keyboard. See the top of this file for the input.)\n"
fmt_pass:           .asciz "\nPass: %s\n"
fmt_fail:           .asciz "\nFail: %s\n"
fmt_summary:        .asciz "\n%d of %d tests passed.\n"

name_weapon:        .asciz "combat_choose_upgrade option 1: +10 attack, returns 1"
name_armor:         .asciz "combat_choose_upgrade option 2: +20 max HP, returns 2"
name_bad_input:     .asciz "combat_choose_upgrade rejects 9, abc and 0, then takes 2"
name_win:           .asciz "combat_run win: returns 1, enemy dead, enemy_count - 1"
name_count_zero:    .asciz "combat_run win: enemy_count never goes below 0"
name_heal:          .asciz "heal: +HEAL_AMOUNT HP and one heal less"
name_heals_kept:    .asciz "heals_left keeps its value between fights (same game)"
name_no_heals:      .asciz "no heals left: heal is refused, no HP gained"
name_new_game:      .asciz "floor goes down (new game): heals_left is refilled"
name_defend:        .asciz "defend halves the enemy hit (HP 95 or 100, never 90)"
name_boss_win:      .asciz "combat_boss_run win: returns 1, HP unchanged"
name_boss_heal:     .asciz "combat_boss_run heal: +PLAYER_HEAL_AMOUNT HP"
name_lose:          .asciz "combat_run lose: returns 0, HP 0, heals refilled"
name_boss_lose:     .asciz "combat_boss_run lose: returns 0, HP 0"

    .data
    .balign 4
tests_run:      .word 0         // creates a memory variable (not constant)
tests_passed:   .word 0

    .bss
    .balign 8
player_struct:  .skip PLAYER_SIZE
enemy_struct:   .skip ENEMY_SIZE

    .text

// report_test
// prints PASS or FAIL for one test and updates the counters
// In:  w0 = 1 (pass) or 0 (fail), x1 = test name
// Clobbers x0-x3
define(result_reg, w19)         // 1 = passed and 0 = failed
define(name_reg, x20)           // address of the test name

alloc = -(16 + 2 * 8) & -16
dealloc = -alloc

report_test:
    stp fp, lr, [sp, alloc]!
    mov fp, sp
    stp x19, x20, [fp, 16]

    mov result_reg, w0
    mov name_reg, x1

    ldr x2, =tests_run              // tests_run = tests_run + 1
    ldr w3, [x2]
    add w3, w3, #1
    str w3, [x2]

    cmp result_reg, #1
    b.ne rt_fail

    ldr x2, =tests_passed           // tests_passed = tests_passed + 1
    ldr w3, [x2]
    add w3, w3, #1
    str w3, [x2]
    ldr x0, =fmt_pass
    b rt_print

rt_fail:
    ldr x0, =fmt_fail

rt_print:
    mov x1, name_reg                // %s = test name
    bl printf

    ldp x19, x20, [fp, 16]
    ldp fp, lr, [sp], dealloc
    ret

// ---------------------------------------------------------------
// Small helpers (no frame needed, they do not call anything)
// ---------------------------------------------------------------

// setup_player(w1 = HP, w2 = max HP, w3 = attack)  -> fills player_struct
setup_player:
    ldr x0, =player_struct
    strh w1, [x0, #PLAYER_HEALTH]
    strh w2, [x0, #PLAYER_MAX_HEALTH]
    strh w3, [x0, #PLAYER_DAMAGE]
    ret

// setup_enemy(w1 = HP, w2 = damage)  -> fills enemy_struct (not defending)
setup_enemy:
    ldr x0, =enemy_struct
    strh w1, [x0, #ENEMY_HEALTH]
    mov w3, #ENEMY_FULL_HP
    strh w3, [x0, #ENEMY_MAX_HEALTH]
    strh w2, [x0, #ENEMY_DAMAGE]
    strb wzr, [x0, #ENEMY_DEFENDING]
    ret

// set_floor(w1 = floor)      -> current_floor (map.asm)
set_floor:
    ldr x2, =current_floor
    str w1, [x2]
    ret

// set_count(w1 = enemies)    -> enemy_count (map.asm)
set_count:
    ldr x2, =enemy_count
    str w1, [x2]
    ret

// set_heals(w1 = heals)      -> heals_left (combat.asm)
set_heals:
    ldr x2, =heals_left
    str w1, [x2]
    ret

// run_fight() -> w0 = result of combat_run(player_struct, enemy_struct)
alloc = -(16 + 0 * 8) & -16             // frame pointer + link register only
dealloc = -alloc

run_fight:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    ldr x0, =player_struct
    ldr x1, =enemy_struct
    bl combat_run

    ldp fp, lr, [sp], dealloc
    ret

// quick_win_setup()
// full HP player, enemy with 1 HP and 0 damage, floor 1. Used by the tests that only need a quick win.
alloc = -(16 + 0 * 8) & -16
dealloc = -alloc

quick_win_setup:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    mov w1, #1
    bl set_floor
    mov w1, #START_HP
    mov w2, #START_HP
    mov w3, #START_ATTACK
    bl setup_player
    mov w1, #1
    mov w2, #0
    bl setup_enemy

    ldp fp, lr, [sp], dealloc
    ret

// ---------------------------------------------------------------
// Test 1: weapon upgrade. Input: 1
// ---------------------------------------------------------------
alloc = -(16 + 0 * 8) & -16
dealloc = -alloc

test_upgrade_weapon:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    mov w1, #START_HP
    mov w2, #START_HP
    mov w3, #START_ATTACK
    bl setup_player

    ldr x0, =player_struct
    bl combat_choose_upgrade
    cmp w0, #1                          // must return 1 = weapon
    b.ne tuw_fail

    ldr x1, =player_struct
    ldrh w2, [x1, #PLAYER_DAMAGE]
    cmp w2, #(START_ATTACK + TEST_UPGRADE_DMG)
    b.ne tuw_fail                       // attack must be 25 + 10
    ldrh w2, [x1, #PLAYER_MAX_HEALTH]
    cmp w2, #START_HP
    b.ne tuw_fail                       // max HP must not change

    mov w0, #1
    b tuw_done
tuw_fail:
    mov w0, #0
tuw_done:
    ldp fp, lr, [sp], dealloc
    ret

// ---------------------------------------------------------------
// Test 2: armor upgrade. Input: 2
// ---------------------------------------------------------------
alloc = -(16 + 0 * 8) & -16
dealloc = -alloc

test_upgrade_armor:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    mov w1, #START_HP
    mov w2, #START_HP
    mov w3, #START_ATTACK
    bl setup_player

    ldr x0, =player_struct
    bl combat_choose_upgrade
    cmp w0, #2                          // must return 2 = armor
    b.ne tua_fail

    ldr x1, =player_struct
    ldrh w2, [x1, #PLAYER_MAX_HEALTH]
    cmp w2, #(START_HP + TEST_UPGRADE_HP)
    b.ne tua_fail                       // max HP must be 100 + 20
    ldrh w2, [x1, #PLAYER_HEALTH]
    cmp w2, #START_HP
    b.ne tua_fail                       // current HP is not changed by the armor
    ldrh w2, [x1, #PLAYER_DAMAGE]
    cmp w2, #START_ATTACK
    b.ne tua_fail                       // attack must not change

    mov w0, #1
    b tua_done
tua_fail:
    mov w0, #0
tua_done:
    ldp fp, lr, [sp], dealloc
    ret

// ---------------------------------------------------------------
// Test 3: bad input in the upgrade menu. Input: 9, abc, 0, 2
// read_choice must reject all three and finally take the 2
// ---------------------------------------------------------------
alloc = -(16 + 0 * 8) & -16
dealloc = -alloc

test_upgrade_bad_input:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    mov w1, #START_HP
    mov w2, #START_HP
    mov w3, #START_ATTACK
    bl setup_player

    ldr x0, =player_struct
    bl combat_choose_upgrade
    cmp w0, #2                          // after the bad lines the 2 must be accepted
    b.ne tub_fail

    ldr x1, =player_struct
    ldrh w2, [x1, #PLAYER_MAX_HEALTH]
    cmp w2, #(START_HP + TEST_UPGRADE_HP)
    b.ne tub_fail                       // the armor was applied exactly once
    ldrh w2, [x1, #PLAYER_DAMAGE]
    cmp w2, #START_ATTACK
    b.ne tub_fail                       // no weapon upgrade slipped in

    mov w0, #1
    b tub_done
tub_fail:
    mov w0, #0
tub_done:
    ldp fp, lr, [sp], dealloc
    ret

// ---------------------------------------------------------------
// Test 4: win. Input: 1
// enemy has 1 HP, so the first attack kills it and the enemy never gets a turn
// ---------------------------------------------------------------
alloc = -(16 + 0 * 8) & -16
dealloc = -alloc

test_win:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    bl quick_win_setup
    mov w1, #3
    bl set_count                        // 3 enemies on the floor

    bl run_fight
    cmp w0, #1                          // must return 1 = player won
    b.ne tw_fail

    ldr x1, =enemy_struct
    ldrh w2, [x1, #ENEMY_HEALTH]
    cmp w2, #0
    b.ne tw_fail                        // enemy must be dead
    ldr x1, =player_struct
    ldrh w2, [x1, #PLAYER_HEALTH]
    cmp w2, #START_HP
    b.ne tw_fail                        // the enemy never acted, HP unchanged
    ldr x1, =enemy_count
    ldr w2, [x1]
    cmp w2, #2
    b.ne tw_fail                        // 3 - 1 = 2

    mov w0, #1
    b tw_done
tw_fail:
    mov w0, #0
tw_done:
    ldp fp, lr, [sp], dealloc
    ret

// ---------------------------------------------------------------
// Test 5: enemy_count is 0 before the win, it must stay 0. Input: 1
// ---------------------------------------------------------------
alloc = -(16 + 0 * 8) & -16
dealloc = -alloc

test_count_zero:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    bl quick_win_setup
    mov w1, #0
    bl set_count

    bl run_fight
    cmp w0, #1
    b.ne tcz_fail

    ldr x1, =enemy_count
    ldr w2, [x1]
    cmp w2, #0
    b.ne tcz_fail                       // must not go to -1

    mov w0, #1
    b tcz_done
tcz_fail:
    mov w0, #0
tcz_done:
    ldp fp, lr, [sp], dealloc
    ret

// ---------------------------------------------------------------
// Test 6: heal. Input: 3, 1
// player 50/100 HP drinks a potion (+HEAL_AMOUNT), then attacks and kills the enemy.
// The enemy has 0 damage, so the HP after the fight is exactly 50 + HEAL_AMOUNT.
// ---------------------------------------------------------------
alloc = -(16 + 0 * 8) & -16
dealloc = -alloc

test_heal:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    bl quick_win_setup
    mov w1, #50
    mov w2, #START_HP
    mov w3, #START_ATTACK
    bl setup_player                     // 50 / 100 HP
    mov w1, #TEST_MAX_HEALS
    bl set_heals

    bl run_fight
    cmp w0, #1
    b.ne th_fail

    ldr x1, =player_struct
    ldrh w2, [x1, #PLAYER_HEALTH]
    cmp w2, #(50 + TEST_HEAL_AMOUNT)
    b.ne th_fail                        // 50 + 20
    ldr x1, =heals_left
    ldr w2, [x1]
    cmp w2, #(TEST_MAX_HEALS - 1)
    b.ne th_fail                        // one heal was used

    mov w0, #1
    b th_done
th_fail:
    mov w0, #0
th_done:
    ldp fp, lr, [sp], dealloc
    ret

// ---------------------------------------------------------------
// Test 7: heals_left is kept between fights. Input: 1
// same floor as the last fight, so the pool must NOT be refilled
// ---------------------------------------------------------------
alloc = -(16 + 0 * 8) & -16
dealloc = -alloc

test_heals_kept:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    bl quick_win_setup                  // floor 1 again (same as the previous fights)
    mov w1, #4
    bl set_heals

    bl run_fight
    cmp w0, #1
    b.ne thk_fail

    ldr x1, =heals_left
    ldr w2, [x1]
    cmp w2, #4
    b.ne thk_fail                       // still 4, not refilled to MAX_HEALS

    mov w0, #1
    b thk_done
thk_fail:
    mov w0, #0
thk_done:
    ldp fp, lr, [sp], dealloc
    ret

// ---------------------------------------------------------------
// Test 8: no heals left. Input: 3, 1
// the 3 (Heal) must be refused and the menu shown again, then the 1 (Attack) is used
// ---------------------------------------------------------------
alloc = -(16 + 0 * 8) & -16
dealloc = -alloc

test_no_heals:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    bl quick_win_setup
    mov w1, #50
    mov w2, #START_HP
    mov w3, #START_ATTACK
    bl setup_player                     // 50 / 100 HP
    mov w1, #0
    bl set_heals                        // no heals at all

    bl run_fight
    cmp w0, #1                          // the fight must continue and be won
    b.ne tnh_fail

    ldr x1, =player_struct
    ldrh w2, [x1, #PLAYER_HEALTH]
    cmp w2, #50
    b.ne tnh_fail                       // no HP was gained
    ldr x1, =heals_left
    ldr w2, [x1]
    cmp w2, #0
    b.ne tnh_fail                       // must not go to -1

    mov w0, #1
    b tnh_done
tnh_fail:
    mov w0, #0
tnh_done:
    ldp fp, lr, [sp], dealloc
    ret

// ---------------------------------------------------------------
// Test 9: new game. Input: 1, 1 (one for each fight)
// fight A on floor 2: the floor went UP, heals_left must stay as it is (3)
// fight B on floor 1: the floor went DOWN = new game, heals_left must be MAX_HEALS
// ---------------------------------------------------------------
alloc = -(16 + 0 * 8) & -16
dealloc = -alloc

test_new_game:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    bl quick_win_setup                  // fight A
    mov w1, #2
    bl set_floor
    mov w1, #3
    bl set_heals
    bl run_fight
    cmp w0, #1
    b.ne tng_fail
    ldr x1, =heals_left
    ldr w2, [x1]
    cmp w2, #3
    b.ne tng_fail                       // going up a floor must not refill

    bl quick_win_setup                  // fight B (sets floor 1 again)
    mov w1, #2
    bl set_heals
    bl run_fight
    cmp w0, #1
    b.ne tng_fail
    ldr x1, =heals_left
    ldr w2, [x1]
    cmp w2, #TEST_MAX_HEALS
    b.ne tng_fail                       // going down a floor refills

    mov w0, #1
    b tng_done
tng_fail:
    mov w0, #0
tng_done:
    ldp fp, lr, [sp], dealloc
    ret

// ---------------------------------------------------------------
// Test 10: defend halves the enemy hit. Input: (2, 1) for each round
// enemy has 1 HP and 10 damage. The player defends first (2), the enemy either
// hits for 10 / 2 = 5 (HP 95) or raises its guard (HP 100), then the player attacks
// (1) and kills it. A full 10 damage hit (HP 90) means defend is not working.
// ---------------------------------------------------------------
define(defend_i_reg, w19)               // rounds played
define(defend_ok_reg, w20)              // stays 1 until a check fails

alloc = -(16 + 2 * 8) & -16
dealloc = -alloc

test_defend:
    stp fp, lr, [sp, alloc]!
    mov fp, sp
    stp x19, x20, [fp, 16]

    mov defend_i_reg, #0
    mov defend_ok_reg, #1

td_loop:
    cmp defend_i_reg, #DEFEND_ROUNDS
    b.ge td_done

    mov w1, #1
    bl set_floor
    mov w1, #START_HP
    mov w2, #START_HP
    mov w3, #START_ATTACK
    bl setup_player
    mov w1, #1
    mov w2, #10
    bl setup_enemy                      // 1 HP, 10 damage

    bl run_fight
    cmp w0, #1
    b.eq td_check_hp
    mov defend_ok_reg, #0               // the fight was not won
td_check_hp:
    ldr x1, =player_struct
    ldrh w2, [x1, #PLAYER_HEALTH]
    cmp w2, #START_HP
    b.eq td_next                        // the enemy guarded: no damage
    cmp w2, #(START_HP - 5)
    b.eq td_next                        // the enemy hit for 10 / 2
    mov defend_ok_reg, #0               // any other HP = wrong damage
td_next:
    add defend_i_reg, defend_i_reg, #1
    b td_loop

td_done:
    mov w0, defend_ok_reg

    ldp x19, x20, [fp, 16]
    ldp fp, lr, [sp], dealloc
    ret

// ---------------------------------------------------------------
// Test 11: boss win. Input: 1
// the player hits for 1000 damage, the boss has 200 HP and dies on the first hit,
// so the boss never gets a turn and the player keeps all of his HP
// ---------------------------------------------------------------
alloc = -(16 + 0 * 8) & -16
dealloc = -alloc

test_boss_win:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    mov w1, #1000
    mov w2, #1000
    mov w3, #1000
    bl setup_player

    ldr x0, =player_struct
    bl combat_boss_run
    cmp w0, #1                          // must return 1 = player won
    b.ne tbw_fail

    ldr x1, =player_struct
    ldrh w2, [x1, #PLAYER_HEALTH]
    cmp w2, #1000
    b.ne tbw_fail                       // the boss never acted

    mov w0, #1
    b tbw_done
tbw_fail:
    mov w0, #0
tbw_done:
    ldp fp, lr, [sp], dealloc
    ret

// ---------------------------------------------------------------
// Test 12: boss heal. Input: 3, 1
// player 50 HP drinks a potion (+PLAYER_HEAL_AMOUNT), the boss takes its first turn
// (turn 1 is never the special: it attacks for BOSS_START_DAMAGE or defends,
// it cannot heal because it has full HP), then the player kills it with the 1.
// ---------------------------------------------------------------
alloc = -(16 + 0 * 8) & -16
dealloc = -alloc

test_boss_heal:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    mov w1, #BOSS_HEAL_START
    mov w2, #1000
    mov w3, #1000
    bl setup_player

    ldr x0, =player_struct
    bl combat_boss_run
    cmp w0, #1
    b.ne tbh_fail

    ldr x1, =player_struct
    ldrh w2, [x1, #PLAYER_HEALTH]
    cmp w2, #BOSS_HEAL_HI
    b.eq tbh_pass                       // the boss defended
    cmp w2, #BOSS_HEAL_LO
    b.ne tbh_fail                       // the boss attacked, anything else is wrong
tbh_pass:
    mov w0, #1
    b tbh_done
tbh_fail:
    mov w0, #0
tbh_done:
    ldp fp, lr, [sp], dealloc
    ret

// ---------------------------------------------------------------
// Test 13: lose. Input: lots of 2 (defend)
// player has 1 HP and only defends, the enemy has 20 damage (10 when halved)
// so the first enemy hit kills him. The number of turns is random.
// ---------------------------------------------------------------
alloc = -(16 + 0 * 8) & -16
dealloc = -alloc

test_lose:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    mov w1, #1
    bl set_floor
    mov w1, #3
    bl set_count
    mov w1, #2
    bl set_heals                        // must be refilled after the defeat
    mov w1, #1
    mov w2, #START_HP
    mov w3, #START_ATTACK
    bl setup_player                     // 1 / 100 HP
    mov w1, #ENEMY_FULL_HP
    mov w2, #20
    bl setup_enemy                      // 50 HP, 20 damage

    bl run_fight
    cmp w0, #0                          // must return 0 = player lost
    b.ne tl_fail

    ldr x1, =player_struct
    ldrh w2, [x1, #PLAYER_HEALTH]
    cmp w2, #0
    b.ne tl_fail                        // the player must be dead
    ldr x1, =heals_left
    ldr w2, [x1]
    cmp w2, #TEST_MAX_HEALS
    b.ne tl_fail                        // heals refilled for the next game
    ldr x1, =enemy_count
    ldr w2, [x1]
    cmp w2, #3
    b.ne tl_fail                        // a defeat does not remove an enemy
    ldr x1, =enemy_struct
    ldrh w2, [x1, #ENEMY_HEALTH]
    cmp w2, #ENEMY_FULL_HP
    b.ne tl_fail                        // the player only defended, the enemy is untouched

    mov w0, #1
    b tl_done
tl_fail:
    mov w0, #0
tl_done:
    ldp fp, lr, [sp], dealloc
    ret

// ---------------------------------------------------------------
// Test 14: boss lose. Input: lots of 2 (defend)
// player has 1 HP and only defends. The number of turns is random.
// ---------------------------------------------------------------
alloc = -(16 + 0 * 8) & -16
dealloc = -alloc

test_boss_lose:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    mov w1, #1
    mov w2, #1
    mov w3, #START_ATTACK
    bl setup_player                     // 1 / 1 HP

    ldr x0, =player_struct
    bl combat_boss_run
    cmp w0, #0                          // must return 0 = player lost
    b.ne tbl_fail

    ldr x1, =player_struct
    ldrh w2, [x1, #PLAYER_HEALTH]
    cmp w2, #0
    b.ne tbl_fail                       // the player must be dead

    mov w0, #1
    b tbl_done
tbl_fail:
    mov w0, #0
tbl_done:
    ldp fp, lr, [sp], dealloc
    ret

// main
// run every test, report each one, then print the results
alloc = -(16 + 0 * 8) & -16             // frame pointer + link register only
dealloc = -alloc

    .global main
main:
    stp fp, lr, [sp, alloc]!
    mov fp, sp

    ldr x0, =message_header
    bl printf
    ldr x0, =message_input_note
    bl printf

    bl map_init                         // seeds the random numbers (enemy and boss choices)

    bl test_upgrade_weapon              // test 1
    ldr x1, =name_weapon
    bl report_test

    bl test_upgrade_armor               // test 2
    ldr x1, =name_armor
    bl report_test

    bl test_upgrade_bad_input           // test 3
    ldr x1, =name_bad_input
    bl report_test

    bl test_win                         // test 4
    ldr x1, =name_win
    bl report_test

    bl test_count_zero                  // test 5
    ldr x1, =name_count_zero
    bl report_test

    bl test_heal                        // test 6
    ldr x1, =name_heal
    bl report_test

    bl test_heals_kept                  // test 7
    ldr x1, =name_heals_kept
    bl report_test

    bl test_no_heals                    // test 8
    ldr x1, =name_no_heals
    bl report_test

    bl test_new_game                    // test 9
    ldr x1, =name_new_game
    bl report_test

    bl test_defend                      // test 10
    ldr x1, =name_defend
    bl report_test

    bl test_boss_win                    // test 11
    ldr x1, =name_boss_win
    bl report_test

    bl test_boss_heal                   // test 12
    ldr x1, =name_boss_heal
    bl report_test

    bl test_lose                        // test 13 (random length, keep it near the end)
    ldr x1, =name_lose
    bl report_test

    bl test_boss_lose                   // test 14 (random length, keep it last)
    ldr x1, =name_boss_lose
    bl report_test

    ldr x1, =tests_passed
    ldr w1, [x1]                        // %d = tests passed
    ldr x2, =tests_run
    ldr w2, [x2]                        // %d = tests run
    ldr x0, =fmt_summary
    bl printf

    ldr x1, =tests_passed
    ldr w1, [x1]
    ldr x2, =tests_run
    ldr w2, [x2]
    mov w0, #0                          // exit code 0 if all passed
    cmp w1, w2
    b.eq main_done
    mov w0, #1                          // exit code 1: something failed
main_done:
    ldp fp, lr, [sp], dealloc
    ret
