#!/bin/zsh
# Differential correctness test for the shared cache.
#
# Every step wipes the target directory, so the build is served entirely from
# cache where the cache is right and rebuilt where it is not, and compares the
# result against a plain cargo with no cache at all. Any disagreement is a stale
# hit.
#
# The sequence matters more than any single step. One edit followed by one check
# cannot expose an artifact set that disagrees with itself, because nothing has
# to load the artifacts that disagree. That is how a real bug survived a long
# run of green benchmarks.
set -u
source ${0:A:h}/lib.sh
need_cargo

FLAGS=${FLAGS:-"-Zshared-cache -Zadaptive-threads"}
REPO=${1:-$BENCH_ROOT/ra}
cd $REPO || die "no repo at $REPO"

FILES=(crates/stdx/src/lib.rs crates/vfs/src/lib.rs crates/hir-ty/src/lib.rs)
for f in $FILES; do cp $f $BENCH_ROOT/orig-$(print $f | tr / _); done
restore() { for f in $FILES; do cp $BENCH_ROOT/orig-$(print $f | tr / _) $f; done }
trap restore EXIT
restore

fail=0
for i in $(seq 1 ${STEPS:-10}); do
  f=$FILES[$(( (i % ${#FILES}) + 1 ))]
  case $(( i % 5 )) in
    0) printf '\n#[allow(dead_code)]\nfn _c%d() -> u32 { %d }\n' $i $i >> $f ;;
    1) printf '\npub fn _cp%d() -> u32 { %d }\n' $i $i >> $f ;;
    2) printf '\npub struct _CS%d { pub a: u32 }\n' $i $i >> $f ;;
    3) printf '\nfn _cbad%d() -> u32 { "not a number" }\n' $i >> $f ;;  # must be reported
    4) restore ;;
  esac

  rm -rf $BENCH_ROOT/d-base $BENCH_ROOT/d-cache
  $PATCHED_CARGO check --workspace --target-dir $BENCH_ROOT/d-base -q \
    >$BENCH_ROOT/d-base.log 2>&1; base_exit=$?
  elapsed=$(time_it $PATCHED_CARGO check --workspace --target-dir $BENCH_ROOT/d-cache ${=FLAGS} -q)
  $PATCHED_CARGO check --workspace --target-dir $BENCH_ROOT/d-cache ${=FLAGS} -q \
    >$BENCH_ROOT/d-cache.log 2>&1; cache_exit=$?

  if [[ $base_exit -ne $cache_exit ]]; then
    print "MISMATCH at step $i on $f: uncached exit=$base_exit cached exit=$cache_exit"
    head -4 $BENCH_ROOT/d-cache.log
    fail=1; break
  fi
  printf 'step %2d %-24s exit=%d  cached build %5.2fs\n' $i ${f:t} $base_exit $elapsed
done
(( fail == 0 )) && print "OK: cached builds agreed with uncached at every step"
exit $fail
