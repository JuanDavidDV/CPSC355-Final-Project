# Dungeon Battle: Assembly RPG (CPSC 355)

A turn-based dungeon game written in ARMv8/AArch64 assembly.
Pick a path on each floor, fight the enemies, then face the final boss.

## How to build and run 1
//copy the below command 

mkdir -p build_main
m4 main.asm > build_main/main.s
m4 map/map.asm > build_main/map.s
m4 player/player.asm > build_main/player.s
m4 enemy/enemy.asm > build_main/enemy.s
m4 combat/combat.asm > build_main/combat.s
m4 boss/boss.asm > build_main/boss.s
gcc -Wa,-Iplayer -Wa,-Ienemy -Wa,-Iboss -o build_main/main build_main/main.s build_main/map.s build_main/player.s build_main/enemy.s build_main/combat.s build_main/boss.s
./build_main/main


## Stopping and restarting
-Press  Ctrl+Z at any time to Pause the game.
-Press  fg and press Enter. You're back in the same fight with the same HP, floor and prompt.
- Press Ctrl+C at any time to stop the game.no coming back
- Press Ctrl+D at any prompt to quit.
- When a game ends, type 1 at "Play again?" to start over from floor 1, or 0 to quit.


## How to play
- On each floor, type 1, 2 or 3 to choose a path (Left, Straight or Right).
- In every fight, type 1 to Attack, 2 to Defend or 3 to Heal.
- After each floor your HP is restored. Beat the final boss to win.
-.....

## Files
| File | Contents |
|------|----------|
| main.asm | Runs the whole game |
| map/map.asm | Random numbers, floors and path choice |
| player/ | Player struct and functions |
| enemy/ | Enemy struct and functions |
| combat/combat.asm | Fight against one regular enemy |
| boss/ | Final boss fight |