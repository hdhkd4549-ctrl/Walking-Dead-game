#!/usr/bin/env bash
# Runs one scenario: ./run.sh <scenario> [key=value ...]
#   ./run.sh boot
#   ./run.sh sweep9 viewport=800x360
#   ./run.sh farm level=10 secs=300
set -euo pipefail
cd "$(dirname "$0")"
if [ $# -lt 1 ]; then
    echo "usage: ./run.sh <scenario> [key=value ...]; scenarios: $(cd sim/scenarios && ls *.luau | sed 's/\.luau$//' | tr '\n' ' ')"
    exit 2
fi
# the hub is one 14k-line chunk and the simulator nests metamethod calls deeply: raise the C stack limit
ulimit -s unlimited 2>/dev/null || ulimit -s "$(ulimit -H -s)" 2>/dev/null || true
scenario="$1"
shift
exec ./build/rbxsim sim/main.luau "sim/scenarios/$scenario.luau" "$@"
