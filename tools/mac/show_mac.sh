#!/bin/bash
# Makes the film of the model village on the Mac (show_mac.sh [work folder] [quick]), after run_mac.sh has built the demo: pictures
# (show/0000.png ...) in the runner's save folder.
D="${1:-/tmp/gmtiled}/bin/game.ios"; RT=$(ls -d /Users/Shared/GameMakerStudio2/Cache/runtimes/runtime-* | sort -V | tail -1)
S="$HOME/Library/Application Support/com.yoyogames.macyoyorunner/show"; rm -rf "$S"; L=/tmp/gmtiled_show.log; rm -f $L
open -n -a "$RT/mac/YoYo Runner.app" --env GMTILED_FILM="${2:-1}" --stdout $L --stderr $L --args -game "$D"
for i in $(seq 60); do pgrep -f "game $D" >/dev/null && break; sleep 1; done; sleep 2
for i in $(seq 1500); do pgrep -f "game $D" >/dev/null || break; grep -q "###game_end\|RESULT=FAIL" $L && break; sleep 1; done
sleep 1; pkill -f "game $D"; grep -a "rror\|RESULT" -A6 $L | head -20; ls "$S" | wc -l; echo "film done"
