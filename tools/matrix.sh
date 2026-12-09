#!/usr/bin/env bash
# Player matrix (#101): plays every class and spec as Alliance and Horde, dual-wielders, talent group 2, Prepped's
# backup data modes, a few levels and gear states, each in a fresh luajit process (tools/matrix_one.lua on
# tools/smoke.lua's stubs), and checks what the player would see: Lua errors, nil / NaN / raw item IDs in the
# tracker, slot panel and tooltips, wrong-faction or wrong-class BiS, full BiS + enchants + consumables short of
# 100%, the same item twice.
#
#   tools/matrix.sh [out dir]        (default: a temp dir; PREPPED_TEST_DATA=backup to run on the backup, as CI does)
#
# Fails closed: every planned combination must print RESULT ran=1 (a run that checks nothing fails), and every
# ISSUE line must be in tools/matrix-expected.tsv (known bugs, each with its issue number). An expected entry that
# no longer matches anything is reported, so it can be removed once its fix lands, but doesn't fail the run.
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT" || exit 2
OUT=${1:-$(mktemp -d)}
mkdir -p "$OUT"
PLAN=$OUT/plan.txt
: >"$PLAN"
add() { echo "$*" >>"$PLAN"; }

SPECS=(
  "Druid BALANCE FERAL_CAT FERAL_BEAR RESTORATION"
  "Hunter BEAST_MASTERY MARKSMANSHIP SURVIVAL SURVIVAL_MELEE"
  "Mage ARCANE FIRE FROST"
  "Paladin HOLY PROTECTION RETRIBUTION"
  "Priest DISCIPLINE HOLY SHADOW SMITE"
  "Rogue ASSASSINATION COMBAT SUBTLETY"
  "Shaman ELEMENTAL ENHANCEMENT RESTORATION"
  "Warlock AFFLICTION DEMONOLOGY DESTRUCTION"
  "Warrior ARMS FURY PROTECTION"
)
for line in "${SPECS[@]}"; do
  read -r class specs <<<"$line"
  # Dual Wield (674) is trained by Warriors, Rogues and Hunters; a Shaman has it only from talents (below).
  dw=
  case $class in Warrior | Rogue | Hunter) dw="PREPPED_KNOWN=674" ;; esac
  for fac in Alliance Horde; do
    p="M_CLASS=$class PREPPED_FACTION=$fac $dw"
    for spec in $specs; do
      # Naked and in full BiS + enchants + consumables (must read 100%), in the world.
      for gear in naked bisfull; do add "$p M_SPEC=$spec M_GEAR=$gear"; done
      # Every other BiS slot worn, in a raid (buff bar); a 5-player dungeon.
      add "$p M_SPEC=$spec M_GEAR=partial M_RAID=1"
      add "$p M_SPEC=$spec M_GEAR=naked PREPPED_INSTANCE=party"
      # Talent group 2: the spec chosen for group 2, another on group 1; then swapping groups mid-session.
      add "$p M_SPEC=$spec M_GEAR=bis PREPPED_GROUP=2"
      add "$p M_SPEC=$spec M_GEAR=naked M_SCRIPT=swapgroup"
    done
    # Spec detection: no talents, then 31 points in each tree.
    add "$p M_SPEC=auto M_GEAR=naked"
    for t in 1 2 3; do add "$p M_SPEC=talents PREPPED_TALENTS=$t M_GEAR=naked"; done
    # Levelling (#73): quiet below 50 (10, 40), the pre-raid list at 50-59 (naked, and wearing every target at 55),
    # and dinging 59 -> 60.
    add "$p M_SPEC=talents PREPPED_TALENTS=1 PREPPED_LEVEL=58 M_GEAR=naked"
    for lv in 10 40 50 55; do add "$p M_SPEC=talents PREPPED_TALENTS=$(( lv % 3 + 1 )) PREPPED_LEVEL=$lv M_GEAR=naked"; done
    add "$p M_SPEC=talents PREPPED_TALENTS=1 PREPPED_LEVEL=55 M_GEAR=bis"
    add "$p M_SPEC=talents PREPPED_TALENTS=2 PREPPED_LEVEL=59 M_GEAR=naked M_SCRIPT=levelup"
  done
  # Prepped's backup data modes (smoke.lua's PREPPED_BACKUP), each spec at full BiS, both factions.
  for fac in Alliance Horde; do
    for mode in missing reshaped none; do
      for spec in $specs; do add "M_CLASS=$class PREPPED_FACTION=$fac $dw PREPPED_BACKUP=$mode M_SPEC=$spec M_GEAR=bisfull"; done
    done
  done
done
# Shaman dual-wield Enhancement (talent): with and without Dual Wield known.
for fac in Alliance Horde; do
  for g in naked bisfull; do add "M_CLASS=Shaman PREPPED_FACTION=$fac PREPPED_KNOWN=674 M_SPEC=ENHANCEMENT M_GEAR=$g"; done
done
# Every "Obtainable" filter on; Custom weights (SimGear's, and the anchor stat typed 0); the feral presets.
for line in "${SPECS[@]}"; do
  read -r class specs <<<"$line"
  first=${specs%% *}
  add "M_CLASS=$class PREPPED_FACTION=Horde M_SPEC=$first M_GEAR=bisfull M_FILTERS=all"
  for w in custom custom-anchor0; do add "M_CLASS=$class M_SPEC=$first M_GEAR=bisfull M_WEIGHTS=$w"; done
done
for s in FERAL_CAT FERAL_BEAR; do for w in mythicsim sixtysim; do add "M_CLASS=Druid M_SPEC=$s M_GEAR=bisfull M_WEIGHTS=$w"; done; done

planned=$(wc -l <"$PLAN")
echo "player matrix: $planned combinations, test data ${PREPPED_TEST_DATA:-simgear}, $(nproc) at a time"
start=$(date +%s.%N)
# Each line is the child's environment; a child that dies prints EXIT so it's counted, not lost.
xargs -P "$(nproc)" -I{} sh -c 'env PREPPED_SMOKE_SETUP=1 {} luajit tools/matrix_one.lua 2>/dev/null || echo "EXIT $? {}"' <"$PLAN" >"$OUT/raw.txt"
end=$(date +%s.%N)
grep '^RESULT' "$OUT/raw.txt" >"$OUT/results.tsv"
grep '^ISSUE' "$OUT/raw.txt" >"$OUT/issues.tsv"
grep -vE '^(RESULT|ISSUE)' "$OUT/raw.txt" >"$OUT/other.txt"
results=$(wc -l <"$OUT/results.tsv")
ran=$(grep -cE $'(\t| )ran=1( |$)' "$OUT/results.tsv")
printf 'results: %d (ran=1: %d) in %.1fs; issue lines: %d; other output lines: %d\n' "$results" "$ran" \
  "$(awk -v a="$start" -v b="$end" 'BEGIN { print b - a }')" "$(wc -l <"$OUT/issues.tsv")" "$(wc -l <"$OUT/other.txt")"
echo "data: $(grep -o 'data=[a-z/]*' "$OUT/results.tsv" | sort | uniq -c | tr -s ' \n' ' ')"
echo "slowest:"
awk -F'\t' '{ match($3, /(^| )ms=[0-9]+/); s = substr($3, RSTART, RLENGTH); sub(/.*ms=/, "", s); print s " ms " $2 }' "$OUT/results.tsv" | sort -rn | head -3

status=0
if [[ $results -ne $planned || $ran -ne $planned ]]; then
  echo "FAIL: $planned planned, $results reported, $ran ran"
  status=1
fi
if [[ -s $OUT/other.txt ]]; then
  echo "FAIL: output that isn't a RESULT or ISSUE line (a child died?):"
  head -n 20 "$OUT/other.txt"
  status=1
fi

# Known bugs: tools/matrix-expected.tsv is <issue> TAB <kind> TAB <combo regex> TAB <detail regex> (grep -E).
EXPECTED=tools/matrix-expected.tsv
cp "$OUT/issues.tsv" "$OUT/unexpected.tsv"
while IFS=$'\t' read -r num kind comboRe detailRe; do
  [[ -z $kind ]] && continue # comments: no tab
  hits=$(awk -F'\t' -v k="$kind" -v c="$comboRe" -v d="$detailRe" '$3 == k && $2 ~ c && $4 ~ d' "$OUT/unexpected.tsv" | wc -l)
  if [[ $hits -eq 0 ]]; then
    echo "::warning::expected failure $num ($kind) no longer seen: remove it from $EXPECTED"
  else
    echo "expected failure $num ($kind): $hits issue lines"
  fi
  awk -F'\t' -v k="$kind" -v c="$comboRe" -v d="$detailRe" '!($3 == k && $2 ~ c && $4 ~ d)' "$OUT/unexpected.tsv" >"$OUT/u.tmp"
  mv "$OUT/u.tmp" "$OUT/unexpected.tsv"
done <"$EXPECTED"
if [[ -s $OUT/unexpected.tsv ]]; then
  echo "FAIL: $(wc -l <"$OUT/unexpected.tsv") unexpected issue lines, by kind:"
  cut -f3 "$OUT/unexpected.tsv" | sort | uniq -c | sort -rn
  echo "first 20:"
  head -n 20 "$OUT/unexpected.tsv"
  status=1
fi
[[ $status == 0 ]] && echo "player matrix: ok"
exit $status
