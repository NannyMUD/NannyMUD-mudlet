#!/bin/sh
# Mapper client regression gate. Runs the assertion tests that are self-contained
# (no dump argument, meaningful exit code) plus the deterministic layout canary,
# and fails if any of them regress. Shared by tools/pre-commit and tools/pre-push.
#
#   usage: run-gate.sh [fast|full]
#
# fast (~4s) : the sub-second tests + canary.sh. This is what pre-commit runs.
# full (~27s): adds test_cd_layout and test_count_defects (~10s and ~13s). There is
#              no remote and so no pre-push hook; run this BY HAND before a risky
#              structural change, or flip the `sh "$gate" fast` line in tools/pre-commit
#              to `full` to pay it on every commit.
#
# WHAT IS NOT GATED, and why:
#   test_audit is red where the private dumps are present. Gating on a red test blocks
#   every commit, so it is listed here rather than run.
#   test_curl, test_currency, test_cycles, test_diageq, test_face_cost, test_facefit,
#   test_facefit_report, test_families, test_place are tools for looking at one map
#   (an invented one when none is named), not pass/fail tests.
#
# Skips silently if luajit is not on PATH, so the repo still works elsewhere.

MODE="${1:-fast}"
cd "$(dirname "$0")/.." || exit 1

command -v luajit >/dev/null 2>&1 || exit 0

FAST="inside square bgcs areamin regions shear mapdraw transitions cross_rank relayout terrain near mazefit mazevertex stubs hints vert vertpack mapwipe onroom guesscheck shearall export special_draw special_dock cmd_dir view marks notes import coins gate nmp deledge route help vertstack manual flags xml mobs descs overview pieces automerge floors options robust coords game tutorial follow doors leave generic update"
SLOW="cd_layout count_defects noyield"

TESTS="$FAST"
[ "$MODE" = "full" ] && TESTS="$FAST $SLOW"

# The corpus dumps are real area topology and are not published, so a public clone
# has none. The invented maps in analysis/maps stand in for them there.
HAVE_DUMPS=0
for d in analysis/*.txt; do
  [ -f "$d" ] && { HAVE_DUMPS=1 ; break ; }
done
[ "$HAVE_DUMPS" = "0" ] && echo "gate: no corpus dumps present -- checking the invented maps only."

gfail=0

# Static checks: cheap, and catch a class of bug no test can see until it bites.
# check_collisions is the one that matters most -- two modules defining the same
# elro.* name is silent at load and only shows up as a wrong-arity call at runtime.
if command -v python >/dev/null 2>&1; then
  for chk in check_collisions check_help; do
    if ! python "analysis/$chk.py" >/tmp/gate_$chk.out 2>&1; then
      echo "gate: analysis/$chk.py FAILED" >&2
      sed 's/^/    /' "/tmp/gate_$chk.out" >&2
      gfail=1
    fi
  done
fi

# CHANGELOG.md is written from the change tables; in the monorepo it must match them
if [ -f ../tools/changelog.lua ] && ! (cd .. && luajit tools/changelog.lua check) >/tmp/gate_changelog.out 2>&1; then
  echo "gate: CHANGELOG.md is out of date (run luajit tools/changelog.lua at the repo root)" >&2
  gfail=1
fi

for t in $TESTS; do
  if ! luajit "analysis/test_$t.lua" >/tmp/gate_$t.out 2>&1; then
    echo "gate: analysis/test_$t.lua FAILED" >&2
    tail -5 "/tmp/gate_$t.out" | sed 's/^/    /' >&2
    gfail=1
  fi
done

# The invented maps must be laid out as before; refresh their baseline on purpose only.
if ! sh analysis/map_canary.sh /tmp/gate_maps.txt >/dev/null 2>&1; then
  echo "gate: map_canary.sh did not run" >&2
  gfail=1
elif ! tr -d '\r' < analysis/maps/expected.out | diff -u - /tmp/gate_maps.txt >/tmp/gate_maps.diff 2>&1; then
  echo "gate: the layout of an invented map MOVED" >&2
  sed -n '3,40p' /tmp/gate_maps.diff | sed 's/^/    /' >&2
  echo "    If this change is intended: sh mapper/analysis/map_canary.sh" >&2
  gfail=1
fi

# The layout canary: 8 corpora verified byte-stable across processes. analysis/canary_out.txt
# is the committed baseline -- a diff here means a layout changed, which may be a fix or a
# regression, but must never be silent. Refresh it deliberately, in the commit that moves it.
if [ "$HAVE_DUMPS" = "0" ]; then
  :                              # no corpus to compare against; said above
elif ! sh analysis/canary.sh /tmp/gate_canary.txt >/dev/null 2>&1; then
  echo "gate: canary.sh did not run" >&2
  gfail=1
elif ! diff -u analysis/canary_out.txt /tmp/gate_canary.txt >/tmp/gate_canary.diff 2>&1; then
  echo "gate: layout canary MOVED (committed baseline vs this tree)" >&2
  sed -n '3,40p' /tmp/gate_canary.diff | sed 's/^/    /' >&2
  echo "    If this change is intended, refresh the baseline in this same commit:" >&2
  echo "      sh mapper/analysis/canary.sh" >&2
  gfail=1
fi

exit $gfail
