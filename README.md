# Dungeon Battle: Assembly RPG (CPSC 355)

Dungeon Battle is a turn-based dungeon role-playing game written entirely in ARMv8/AArch64 assembly.

The player progresses through two dungeon floors by selecting paths of randomized difficulty, battling enemies, and upgrading their character before facing the final boss. Combat involves strategic decisions between attacking, defending, and healing.

Developed as a group project for CPSC 355, the game demonstrates modular assembly programming, function calls, memory management, register usage, random number generation, and user interaction.


## Requirements

- ARMv8/AArch64 Linux environment
- GCC
- GNU M4
- Bash


## Building & Running the Game
Run the following commands from the root of the repository.

```bash
mkdir -p build_main

m4 main.asm > build_main/main.s
m4 map/map.asm > build_main/map.s
m4 player/player.asm > build_main/player.s
m4 enemy/enemy.asm > build_main/enemy.s
m4 combat/combat.asm > build_main/combat.s
m4 boss/boss.asm > build_main/boss.s

gcc -Wa,-Iplayer -Wa,-Ienemy -Wa,-Iboss -o build_main/main build_main/main.s build_main/map.s build_main/player.s build_main/enemy.s build_main/combat.s build_main/boss.s

./build_main/main
```
### Stopping & Restarting
- Press `Ctrl+Z` to suspend the game.
- Enter `fg` in the terminal to resume the game from where it was suspended.
- Press `Ctrl+C` to terminate the current game.
- Press `Ctrl+D` at any prompt to quit.
- When a game ends, type `1` at "Play again?" to start over from Floor 1, or `0` to quit.


### How to Play
- On each floor: type `1`, `2` or `3` to choose a path (Left, Straight or Right).
- In every fight: type `1` to Attack, `2` to Defend or `3` to Heal.
- After each floor: HP is restored and an upgrade can be selected.
- Beat the final boss to win.


## Building & Running Tests
Run the following commands for individual tests from the root of the repository. 

Before running any of the tests, create the test build directory:

```bash
mkdir -p build_test
```

### Main Integration Test

```bash
m4 -Dmain=game_main main.asm > build_test/game_main.s
m4 tests/main_test.asm > build_test/main_test.s
m4 map/map.asm > build_test/map.s
m4 player/player.asm > build_test/player.s
m4 enemy/enemy.asm > build_test/enemy.s

gcc -Wa,-Iplayer -Wa,-Ienemy -o build_test/main_test build_test/game_main.s build_test/main_test.s build_test/map.s build_test/player.s build_test/enemy.s

printf '1\n1\n0\n1\n0\n' | ./build_test/main_test
```
### Map System Test

```bash
m4 map/map.asm > build_test/map.s
m4 tests/test_map.asm > build_test/test_map.s

gcc -o build_test/map_test build_test/map.s build_test/test_map.s

printf '9\nabc\n0\n2\n3\n1\n2\n3\n' | ./build_test/map_test
```

### Combat System Test

```bash
m4 map/map.asm > build_test/map.s
m4 player/player.asm > build_test/player.s
m4 enemy/enemy.asm > build_test/enemy.s
m4 boss/boss.asm > build_test/boss.s
m4 combat/combat.asm > build_test/combat.s
m4 tests/test_combat.asm > build_test/test_combat.s

gcc -Wa,-Iplayer -Wa,-Ienemy -Wa,-Iboss -Wa,-I. -o build_test/combat_test build_test/map.s build_test/player.s build_test/enemy.s build_test/boss.s build_test/combat.s build_test/test_combat.s

{ printf '1\n2\n9\nabc\n0\n2\n1\n1\n3\n1\n1\n3\n1\n1\n1\n'; printf '2\n1\n%.0s' 1 2 3 4 5 6; printf '1\n3\n1\n'; yes 2 | head -200; } | ./build_test/combat_test
```

### Player System Test

```bash
m4 player/player.asm > build_test/player.s
m4 tests/test_player.asm > build_test/test_player.s

gcc -Wa,-Iplayer build_test/player.s build_test/test_player.s -o build_test/test_player

./build_test/test_player
```

### Boss System Test

```bash
m4 map/map.asm > build_test/map.s
m4 player/player.asm > build_test/player.s
m4 boss/boss.asm > build_test/boss.s
m4 tests/test_boss.asm > build_test/test_boss.s

gcc -Wa,-Iplayer -Wa,-Iboss -Wa,-I. -o build_test/boss_test build_test/map.s build_test/player.s build_test/boss.s build_test/test_boss.s

./build_test/boss_test
```
This test is interactive. Follow the on-screen prompts to test the boss combat system.

### Enemy System Test

```bash
m4 enemy/enemy.asm > build_test/enemy.s
m4 tests/test_enemy.asm > build_test/test_enemy.s

gcc -Wa,-Ienemy build_test/enemy.s build_test/test_enemy.s -o build_test/test_enemy

./build_test/test_enemy
```


## Project Structure
| File | Contents |
|------|----------|
| `main.asm`          | Runs the whole game |
| `map/map.asm`       | Random numbers, floors and path choice |
| `player/`           | Player struct and functions |
| `enemy/`            | Enemy struct and functions |
| `combat/combat.asm` | Fight against one regular enemy |
| `boss/`             | Final boss fight |
| `tests/`            | Individual system tests and main integration test |