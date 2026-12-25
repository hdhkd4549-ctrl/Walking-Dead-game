#!/bin/bash
# Runs every test on one hub file. Usage: ./all.sh ../BrandzHub8.lua > results.txt
# Every line is "<test> | PASS/FAIL/FIXED/OPEN/METRIC ...". Compare two files with: python3 compare.py old.txt new.txt
HUB=${1:-../BrandzHub8.lua}
cd "$(dirname "$0")"
run() {
    local name=$1 test=$2 pre=$3
    python3 run.py "$HUB" "tests/$test.lua" --pre "$pre" 2>&1 | grep -E '^(PASS|FAIL|FIXED|OPEN|METRIC|TEST CRASH|\[thread error\])' | sort | uniq -c | sed -E "s/^ *([0-9]+) /\1x /; s/^1x //; s/^/$name | /"
}
seeds() {
    local name=$1 test=$2 pre=$3
    for seed in 1 2 3; do run "$name#$seed" "$test" "SEED=$seed $pre"; done
}
for sc in easy token close slow hiccup hang stream death shield only_m1 key key_const key_extra click; do seeds "farm_$sc" sc_farm "SC='$sc'"; done
# the hit speeds you can pick on the Farm tab (8.0). Older hubs do not know them and run Auto: the same yardstick
for sp in "Fast" "Super fast" "God mode"; do
    tag=$(echo "$sp" | tr 'A-Z ' 'a-z_')
    seeds "farm_${tag}" sc_farm "SC='easy' HITSPEED='$sp'"
    seeds "farm_${tag}_counted" sc_farm "SC='easy' HITSPEED='$sp' SPAMPENALTY=0"
done
for sc in key click token only_m1; do seeds "farm_god_mode_$sc" sc_farm "SC='$sc' HITSPEED='God mode'"; done
seeds farm_easy_counted sc_farm "SC='easy' SPAMPENALTY=0"
for qs in fresh tease wrong boss limit; do seeds "quest_$qs" sc_quests "QS='$qs'"; done
seeds weak_pull_works sc_weak "PULL='works'"
seeds weak_pull_ignored sc_weak "PULL='ignored'"
seeds weak_pull_ghost sc_weak "PULL='ghost'"
seeds weak_reach20 sc_weak "PULL='works' SREACH=20"
seeds weak_reach12 sc_weak "PULL='works' SREACH=12"
seeds weak_reach12_nopull sc_weak "PULL='ignored' SREACH=12"
seeds weak_reach12_ghost sc_weak "PULL='ghost' SREACH=12"
for k in clean messy silent; do seeds "gifts_$k" sc_gifts "KIND='$k'"; done
for k in clean messy; do seeds "gifts_${k}_key" sc_gifts "KIND='$k' MODE='key'"; done
seeds gifts_ground sc_gift_ground ""
seeds gifts_ground_fast_swing sc_gift_ground "SWINGCD=0.35"
run bug_only_m1 bug_only_m1 ""
run bug_quest_mob_missing bug_quest_mob_missing ""
run bug_screenshots bug_screenshots ""
for t in check_load check_every_control check_oneclick check_resume check_edge; do run "$t" "$t" ""; done
run check_team_marines check_speed_codes_team "TEAM='Marines'"
run check_team_pirates check_speed_codes_team "TEAM='Pirates'"
run new_max_level_gifts new_max_level "CHOICE='Open gifts instead'"
run new_max_level_stop new_max_level "CHOICE='Stop farming'"
run perf perf "PROFILE=true"
for t in tests/new_*.lua; do [ -e "$t" ] && { n=$(basename "$t" .lua); run "$n" "$n" ""; }; done
