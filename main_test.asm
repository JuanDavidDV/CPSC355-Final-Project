//to run this test file please create a folder called build in this same location/directory "mkdir build"
//please run the following commands to execute main_test.asm
//m4 -Dmain=game_main main.asm > build/game_main.s
//m4 test_main.asm > build/test_main.s
//m4 map/map.asm > build/map.s
//m4 player/player.asm > build/player.s
//m4 enemy/enemy.asm > build/enemy.s
//gcc -Wa,-Iplayer -Wa,-Ienemy -o build/main_test build/game_main.s build/test_main.s build/map.s build/player.s build/enemy.s
//printf '1\n2\n0\n1\n0\n' | ./build/main_test
//in this test we are simulating 2 main tests: Player wins and player loss

define(fp, x29) //frame pointer
define(lr, x20) //link register


