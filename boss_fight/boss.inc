// boss.inc - Defines the boss data layout and the values used during the boss fight.
// Every boss field is a 4-byte word.

.equ BOSS_HEALTH,       0    // current boss health.
.equ BOSS_MAX_HEALTH,   4    // maximum boss health.
.equ BOSS_DAMAGE,       8    // damage of a normal boss attack.
.equ BOSS_DEFENDING,    12   // 1 if the boss is defending (next player attack is halved).
.equ BOSS_HEALS_LEFT,   16   // Number of heals the boss can still use.
.equ BOSS_TURN,         20   // Tracks how many turns the boss has taken.
.equ BOSS_SIZE,         24   // total size of the boss struct in bytes.

// Values used to balance the boss fight.
// These can be adjusted to make the battle easier or harder.

.equ BOSS_START_HEALTH, 150  // boss starting and maximum HP.
.equ BOSS_START_DAMAGE, 15   // normal attack damage. (the special attack does double.)
.equ BOSS_HEAL_AMOUNT,  30   // HP restored when the boss heals.
.equ BOSS_START_HEALS,  2    // how many heals the boss has.
.equ BOSS_SPECIAL_EVERY, 3   // the boss uses its special attack every 3rd turn.
.equ PLAYER_HEAL_AMOUNT, 30  // HP the player gets back from one potion when player heals.
.equ START_POTIONS,     3    // how many heals the player has in the boss fight.


// For testing the game for the boss fight

// cd ~/CPSC355-Final-Project/boss_fight
// mkdir -p build

// m4 ../map.asm > build/map.s
// m4 ../player_system/player.asm > build/player.s
// m4 boss.asm > build/boss.s
// m4 test_boss.asm > build/test_boss.s
// gcc -Wa,-I../player_system -Wa,-I. -o build/boss_test build/map.s build/player.s build/boss.s build/test_boss.s

// ./build/boss_test