#!/bin/bash
# Head-to-head in the fake server: the hitting loops of the public script vihieufarm (tests/ref_vihieufarm.lua) against the hub.
# usage: ./vs_vihieufarm.sh ../BrandzHub8.lua > VS_VIHIEUFARM.txt
HUB=${1:-../BrandzHub8.lua}
cd "$(dirname "$0")"
one() { python3 run.py "$HUB" "$1" --pre "$2" 2>&1 | grep -E 'METRIC (kills|dmg_per_s )|thread errors [1-9]' | sed 's/METRIC //' | tr '\n' ' '; }
echo "server                          | vihieufarm loops                 | hub Auto                         | hub God mode"
for pen in 0 0.35; do
  for sc in easy key click only_m1 token shield; do
    label="$sc, $( [ "$pen" = 0 ] && echo 'extra calls ignored' || echo 'spam punished')"
    seeds="SEED=1 SPAMPENALTY=$pen SC='$sc'"
    printf "%-31s | %-32s | %-32s | %s\n" "$label" "$(one tests/ref_vihieufarm.lua "$seeds")" "$(one tests/sc_farm.lua "$seeds")" "$(one tests/sc_farm.lua "$seeds HITSPEED='God mode'")"
  done
done
