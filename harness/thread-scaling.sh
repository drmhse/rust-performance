#!/bin/zsh
# How a single cold compilation scales with rustc's parallel frontend.
#
# The incremental case answers differently, because a re-check has almost
# nothing to redo and the threads have nothing to divide. Measuring there is
# what made this flag look useless.
set -u
source ${0:A:h}/lib.sh
need_cargo

PROJECT=${1:-ra}
CRATE=${2:-hir_ty}
dir=$BENCH_ROOT/$PROJECT
cd $dir || die "no project at $dir"

# Capture the exact rustc command cargo would run for this crate.
cmd=$BENCH_ROOT/$CRATE.cmd
$PATCHED_CARGO check --workspace --target-dir $BENCH_ROOT/ts-$PROJECT -v 2>&1 \
  | grep -E "Running .*--crate-name $CRATE " | head -1 \
  | sed -e 's/^ *Running `//' -e 's/`$//' -e 's/--error-format=json//' -e "s/--json=[^ ]*//" \
  | tr -d '\n' > $cmd
[[ -s $cmd ]] || die "could not capture a command for $CRATE"
print ' "$@"' >> $cmd

for t in 1 2 4 8; do
  rm -rf $BENCH_ROOT/ts-$PROJECT/debug/incremental
  printf '%-14s %6.2fs\n' "-Zthreads=$t" $(time_it zsh $cmd -Zthreads=$t)
done
