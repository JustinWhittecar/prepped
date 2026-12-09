#!/usr/bin/env bash
# Moves Prepped to a SimGear Forever release, the README's "When SimGear releases" steps in one run:
#
#   tools/simgear_update.sh <version> <AddOns dir> [report.md]
#
# <AddOns dir> holds that release laid out as the game's Interface/AddOns (SimGearForever/,
# SimGearForever_<Class>/), e.g. from `tools/simgear_cf.sh fetch <version> <dir>` or the installed game.
#
# 1. re-vendors Prepped/vendor/SimGear/ from SimGearForever/ (the files below, copied unmodified)
# 2. sets PIN in tools/build_backup.lua and Prepped/SimGearPin.lua, bumps tools/simgear-pin.txt
# 3. rebuilds the backup data addons (luajit tools/build_backup.lua <dir>)
# 4. runs the tests against <dir> and against the backup, test/backup_test.lua, the smoke run
#    for every class, and tools/sim_export.lua for every spec against <dir> (what prepped-sim runs:
#    a stat simexport_lib.lua has no upstream rule for stops it, #78)
#
# Writes a Markdown report (version, vendored diff, results) to [report.md] (default: stdout) and
# each step's output to <report dir>/logs/. Exits non-zero if any step failed; the working tree then
# holds whatever the steps got to, for a look. Run from anywhere; it works in the repo root.
# Leaves git alone: committing, pushing and the PR are the caller's (.github/workflows/simgear-watch.yml).
set -uo pipefail

die() { echo "simgear_update: $*" >&2; exit 2; }
[[ $# -ge 2 && $# -le 3 ]] || die "usage: $0 <version> <AddOns dir> [report.md]"
VERSION=$1
SG_DIR=$(cd "$2" 2>/dev/null && pwd) || die "no such directory: $2"
REPORT=${3:-/dev/stdout}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT" || exit 2

CLASSES=(Druid Hunter Mage Paladin Priest Rogue Shaman Warlock Warrior)
# Prepped/vendor/SimGear/<name> <- SimGearForever/<path>. Keep in step with vendor/SimGear/README.
VENDORED=(
  "Score.lua:Score.lua"
  "HitCap.lua:HitCap.lua"
  "Stats.lua:Stats.lua"
  "Classes.lua:Classes.lua"
  "Spec.lua:Spec.lua"
  "Enchants.lua:Enchants.lua"
  "EnchantData.lua:data/enchants.lua"
  "LICENSE:LICENSE"
)

LOGS=$(dirname "$REPORT")/logs
[[ $REPORT == /dev/stdout ]] && LOGS=$(mktemp -d)/logs
mkdir -p "$LOGS"
results=() failed=0

# step <name> <command...>: runs it, logs its output, records pass or fail.
step() {
  local name=$1 log
  shift
  log="$LOGS/$(tr -c 'A-Za-z0-9_\n-' '_' <<<"$name").log"
  echo "== $name" >&2
  echo "$name" >"$log.name"
  if "$@" >"$log" 2>&1; then
    results+=("| $name | pass |")
  else
    results+=("| $name | **FAIL** (exit $?) |")
    failed=1
    tail -n 30 "$log" >&2
  fi
}

check_release() { # the dir holds the release asked for, every part Prepped reads
  local toc="$SG_DIR/SimGearForever/SimGearForever.toc" v cls
  [[ -f $toc ]] || { echo "missing $toc"; return 1; }
  v=$(sed -n 's/^## Version:[[:space:]]*\([^[:space:]]*\).*/\1/p' "$toc" | tr -d '\r')
  [[ $v == "$VERSION" ]] || { echo "$toc says version '$v', expected $VERSION"; return 1; }
  for cls in "${CLASSES[@]}"; do
    [[ -f $SG_DIR/SimGearForever_$cls/SimGearForever_$cls.toc ]] || { echo "missing SimGearForever_$cls"; return 1; }
  done
  echo "SimGear Forever $v in $SG_DIR"
}

vendor() {
  local pair to from
  for pair in "${VENDORED[@]}"; do
    to=${pair%%:*} from=${pair#*:}
    [[ -f $SG_DIR/SimGearForever/$from ]] || { echo "SimGearForever/$from is gone: Prepped vendors it as $to"; return 1; }
    cp "$SG_DIR/SimGearForever/$from" "Prepped/vendor/SimGear/$to"
    echo "Prepped/vendor/SimGear/$to <- SimGearForever/$from"
  done
  sed -i -E "1s/^(Copied unmodified from SimGear Forever )[^ ]+( \\(MIT)/\\1$VERSION\\2/" Prepped/vendor/SimGear/README
  grep -q "^Copied unmodified from SimGear Forever $VERSION " Prepped/vendor/SimGear/README \
    || { echo "Prepped/vendor/SimGear/README: version line not updated"; return 1; }
}

pin() {
  local old
  old=$(tools/simgear_cf.sh pinned) || return 1
  sed -i -E "s/^local PIN = \"[^\"]*\"/local PIN = \"$VERSION\"/" tools/build_backup.lua
  grep -q "^local PIN = \"$VERSION\"$" tools/build_backup.lua || { echo "tools/build_backup.lua: PIN not set"; return 1; }
  sed -i -E "s/^ns\.SIMGEAR_PIN = \"[^\"]*\"/ns.SIMGEAR_PIN = \"$VERSION\"/" Prepped/SimGearPin.lua
  grep -q "^ns.SIMGEAR_PIN = \"$VERSION\"$" Prepped/SimGearPin.lua || { echo "Prepped/SimGearPin.lua: pin not set"; return 1; }
  if [[ $old != "$VERSION" ]]; then
    sed -i -E "s/^[0-9]+\\.[0-9]+\\.[0-9]+(-[A-Za-z0-9.]+)?[[:space:]]*$/$VERSION/" tools/simgear-pin.txt
    sed -i -E "s/^# [^ ]+ is SimGearForever\\.toc's \"## Version:\".*/# $VERSION is SimGearForever.toc's \"## Version:\" in CurseForge's file, re-vendored $(date -u +%Y-%m-%d)./" tools/simgear-pin.txt
  fi
  [[ $(tools/simgear_cf.sh pinned) == "$VERSION" ]] || { echo "tools/simgear-pin.txt: pin not bumped"; return 1; }
  echo "pin $old -> $VERSION"
}

smoke_all() {
  local cls s=0
  for cls in "${CLASSES[@]}"; do
    echo "--- $cls"
    PREPPED_SIMGEAR_DIR=$SG_DIR luajit tools/smoke.lua "$cls" || { echo "smoke $cls failed"; s=1; }
  done
  return $s
}

# tools/sim_export.lua for every spec of every class against the new data, as prepped-sim runs it on the backup
# rebuilt from it. Counts the exports, so a run that exported nothing can't pass.
sim_export_all() {
  local cls spec s=0 n=0 out
  out=$(mktemp)
  for cls in "${CLASSES[@]}"; do
    for spec in $(CLASS=${cls^^} luajit -e '
      local ns = {}
      for _, f in ipairs({ "SimGearShim.lua", "vendor/SimGear/Classes.lua", "vendor/SimGear/Spec.lua" }) do
        assert(loadfile("Prepped/" .. f))("Prepped", ns)
      end
      print(table.concat(ns.Spec.specsOf(os.getenv("CLASS")), " "))'); do
      if PREPPED_SIMGEAR_DIR=$SG_DIR luajit tools/sim_export.lua "$cls" "$spec" >"$out"; then
        n=$((n + 1))
      else
        echo "sim_export $cls $spec failed"
        s=1
      fi
    done
  done
  rm -f "$out"
  echo "$n exports ok"
  [[ $n -ge 30 ]] || { echo "expected at least 30 specs, exported $n"; s=1; }
  return $s
}

step "release files present ($VERSION)" check_release
if [[ $failed == 0 ]]; then
  step "re-vendor Prepped/vendor/SimGear" vendor
  step "bump the pin" pin
  step "rebuild backup data (tools/build_backup.lua)" luajit tools/build_backup.lua "$SG_DIR"
  step "./run_tests.sh against SimGear $VERSION" env PREPPED_SIMGEAR_DIR="$SG_DIR" ./run_tests.sh
  step "./run_tests.sh with PREPPED_TEST_DATA=backup" env PREPPED_TEST_DATA=backup ./run_tests.sh
  step "test/backup_test.lua (backup BiS = live BiS)" env PREPPED_SIMGEAR_DIR="$SG_DIR" luajit test/backup_test.lua
  step "smoke run, every class" smoke_all
  step "tools/sim_export.lua, every spec (prepped-sim's export)" sim_export_all
fi

{
  echo "SimGear Forever **$VERSION**"
  echo
  echo "### Vendored diff"
  echo
  if git diff --quiet -- Prepped/vendor/SimGear; then
    echo "No change in \`Prepped/vendor/SimGear/\`."
  else
    echo '| File | + | - |'
    echo '|---|---:|---:|'
    git diff --numstat -- Prepped/vendor/SimGear | awk -F'\t' '{ printf "| `%s` | %s | %s |\n", $3, $1, $2 }'
  fi
  echo
  other=$(git diff --stat -- . ':!Prepped/vendor/SimGear' | tail -n 15)
  if [[ -n $other ]]; then
    printf 'Other files changed:\n\n```\n%s\n```\n' "$other"
  else
    echo "No other files changed."
  fi
  echo
  echo "### Checks"
  echo
  echo '| Check | Result |'
  echo '|---|---|'
  printf '%s\n' "${results[@]}"
  echo
  # Test counts, from each test file's "N passed, M failed" line.
  for log in "$LOGS"/*run_tests_sh*.log; do
    [[ -f $log ]] || continue
    awk -v f="$(head -n1 "$log.name")" '/ passed, [0-9]+ failed$/ { p += $(NF-3); x += $(NF-1) } /^luajit: / { c++ }
      END { printf "- %s: %d passed, %d failed%s\n", f, p, x, c ? sprintf(", %d test file(s) stopped with an error", c) : "" }' "$log"
  done
} >"$REPORT"

if [[ $failed != 0 ]]; then
  {
    echo
    echo "### Failing output"
    for r in "${results[@]}"; do
      [[ $r == *FAIL* ]] || continue
      name=${r#| } name=${name%% | *}
      log="$LOGS/$(tr -c 'A-Za-z0-9_\n-' '_' <<<"$name").log"
      echo
      echo "**$name** (last 60 lines)"
      echo
      echo '```'
      tail -n 60 "$log"
      echo '```'
    done
  } >>"$REPORT"
fi
exit $failed
