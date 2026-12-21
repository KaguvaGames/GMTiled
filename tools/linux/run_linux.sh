#!/bin/bash
# Runs the self-test of a Linux build on the machine with a desktop:  bash run_linux.sh <folder with the runner and assets/> [software]
# "software": draw with the processor (virtual machines whose graphics drop things)
set -u
D="$(cd "${1:?folder}" && pwd)"; export DISPLAY="${DISPLAY:-:0}" GMTILED_AUTOTEST=1
[ "${2:-}" = software ] && export LIBGL_ALWAYS_SOFTWARE=1
S="$HOME/.config/GMTiled"; rm -f "$S"/gmtiled_*
cd "$D" && timeout 400 ./GMTiled > runner.log 2>&1; echo "exit code $?"
cat "$S/gmtiled_log.txt" || tail -30 runner.log
