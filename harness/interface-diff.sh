#!/bin/zsh
# Differential correctness test for the interface-hash cutoff.
#
# Edits move between crates so that a crate skipped by an earlier step is forced
# to compile by a later one. That ordering is what exposes metadata naming a
# crate hash no longer on disk, which a single-edit test cannot reach.
set -u
source ${0:A:h}/lib.sh
need_cargo
need_rustc
export RUSTC=$PATCHED_RUSTC

REPO=${1:-$BENCH_ROOT/ra}
cd $REPO || die "no repo at $REPO"

FILES=(crates/stdx/src/lib.rs crates/vfs/src/lib.rs crates/hir-ty/src/lib.rs crates/syntax/src/lib.rs)
for f in $FILES; do cp $f $BENCH_ROOT/iorig-$(print $f | tr / _); done
restore() { for f in $FILES; do cp $BENCH_ROOT/iorig-$(print $f | tr / _) $f; done }
trap restore EXIT
restore

rm -rf $BENCH_ROOT/i-base $BENCH_ROOT/i-cut
$PATCHED_CARGO check --workspace --target-dir $BENCH_ROOT/i-base -q >/dev/null 2>&1
$PATCHED_CARGO check --workspace --target-dir $BENCH_ROOT/i-cut -Zinterface-hash -q >/dev/null 2>&1

fail=0
for i in $(seq 1 ${STEPS:-12}); do
  f=$FILES[$(( (i % ${#FILES}) + 1 ))]
  case $(( i % 4 )) in
    0) printf '\n#[allow(dead_code)]\nfn _d%d() -> u32 { %d }\n' $i $i >> $f ;;
    1) printf '\npub fn _dp%d() -> u32 { %d }\n' $i $i >> $f ;;
    2) printf '\npub struct _DS%d { pub a: u32 }\n' $i $i >> $f ;;
    3) printf '\n#[allow(dead_code)]\nconst _DC%d: u32 = %d;\n' $i $i >> $f ;;
  esac

  $PATCHED_CARGO check --workspace --target-dir $BENCH_ROOT/i-base -q \
    >$BENCH_ROOT/i-base.log 2>&1; base_exit=$?
  elapsed=$(time_it $PATCHED_CARGO check --workspace --target-dir $BENCH_ROOT/i-cut -Zinterface-hash -q)
  $PATCHED_CARGO check --workspace --target-dir $BENCH_ROOT/i-cut -Zinterface-hash -q \
    >$BENCH_ROOT/i-cut.log 2>&1; cut_exit=$?

  if [[ $base_exit -ne $cut_exit ]]; then
    print "MISMATCH at step $i on $f: baseline exit=$base_exit cutoff exit=$cut_exit"
    head -4 $BENCH_ROOT/i-cut.log
    fail=1; break
  fi
  printf 'step %2d %-24s exit=%d  cutoff build %5.2fs\n' $i ${f:t} $base_exit $elapsed
done
(( fail == 0 )) && print "OK: cutoff agreed with baseline at every step"
exit $fail
