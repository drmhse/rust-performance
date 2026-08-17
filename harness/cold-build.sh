#!/bin/zsh
# The headline measurement: a cold check from an empty target directory, with
# and without the cache.
#
# Every timing wipes its target directory first, so nothing is carried between
# runs except the shared cache itself. The "no-op" column is what cargo costs
# when it decides an already-built directory needs nothing, which is the floor
# any caching approach can reach.
set -u
source ${0:A:h}/lib.sh
need_cargo

FLAGS=${FLAGS:-"-Zshared-cache -Zadaptive-threads"}
[[ ${KEEP_CACHE:-0} == 1 ]] || rm -rf ~/.cargo/shared-cache

printf '%-8s %6s %10s %10s %9s %9s\n' project units baseline cached no-op speedup
for name in solo ra tokio rg clap; do
  dir=$BENCH_ROOT/$name
  [[ -d $dir ]] || continue
  [[ $name == solo ]] && ws="" || ws="--workspace"
  cd $dir

  rm -rf $BENCH_ROOT/b-$name
  base=$(time_it $PATCHED_CARGO check ${=ws} --target-dir $BENCH_ROOT/b-$name -q)
  noop=$(time_it $PATCHED_CARGO check ${=ws} --target-dir $BENCH_ROOT/b-$name -q)
  units=$(ls $BENCH_ROOT/b-$name/debug/deps/*.rmeta 2>/dev/null | wc -l | tr -d ' ')

  # Populate the cache, then measure a second cold build against a fresh dir.
  rm -rf $BENCH_ROOT/p-$name
  $PATCHED_CARGO check ${=ws} --target-dir $BENCH_ROOT/p-$name ${=FLAGS} -q >/dev/null 2>&1
  rm -rf $BENCH_ROOT/c-$name
  cached=$(time_it $PATCHED_CARGO check ${=ws} --target-dir $BENCH_ROOT/c-$name ${=FLAGS} -q)

  printf '%-8s %6s %9.2fs %9.2fs %8.2fs %8.1fx\n' \
    $name $units $base $cached $noop $((base/(cached>0.001?cached:0.001)))
done
