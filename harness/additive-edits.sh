#!/bin/zsh
# How many crates re-check after each kind of edit to a foundational crate.
#
# Adding a public item is the ordinary act of writing a feature, and it moves a
# whole-crate interface hash even though no existing item changed. Comparing
# whole-crate against per-item comparison is what this measures.
#
# The per-item path is unsound and disabled by default; __CARGO_INTERFACE_ITEMS
# turns it on to reproduce the numbers, not to use it.
set -u
source ${0:A:h}/lib.sh
need_cargo
need_rustc
export RUSTC=$PATCHED_RUSTC

REPO=${1:-$BENCH_ROOT/ra}
FILE=${2:-crates/stdx/src/lib.rs}
TGT=$BENCH_ROOT/additive
cd $REPO || die "no repo at $REPO"

cp $FILE $BENCH_ROOT/additive.orig
# A public fn present in the baseline, so one case can modify rather than add.
printf '\npub fn _existing_api() -> u32 { 1 }\n' >> $BENCH_ROOT/additive.orig
trap 'cp $BENCH_ROOT/additive.orig $FILE' EXIT

runs() { count_rustc $PATCHED_CARGO check --workspace --target-dir $TGT -Zinterface-hash }

settle() {
  cp $BENCH_ROOT/additive.orig $FILE
  $PATCHED_CARGO check --workspace --target-dir $TGT -Zinterface-hash -q >/dev/null 2>&1
  local n=$(runs)
  (( n == 0 )) || print "  warning: did not settle, $n units still building"
}

measure() {  # $1 = label, $2 = shell snippet that edits $FILE
  settle
  eval "$2"
  local elapsed=$(time_it $PATCHED_CARGO check --workspace --target-dir $TGT -Zinterface-hash -q)
  cp $BENCH_ROOT/additive.orig $FILE; eval "$2"
  printf '  %-26s %7.2fs %4d rustc runs\n' "$1" $elapsed $(runs)
}

for mode in off on; do
  [[ $mode == on ]] && export __CARGO_INTERFACE_ITEMS=1 || unset __CARGO_INTERFACE_ITEMS
  print "per-item comparison: $mode"
  cp $BENCH_ROOT/additive.orig $FILE
  find . -name '*.rs' -not -path './target/*' -exec touch {} +
  $PATCHED_CARGO check --workspace --target-dir $TGT -Zinterface-hash -q >/dev/null 2>&1

  measure "add private fn" "printf '\n#[allow(dead_code)]\nfn _add_priv() -> u32 { 1 }\n' >> $FILE"
  measure "add pub fn"     "printf '\npub fn _add_pub() -> u32 { 7 }\n' >> $FILE"
  measure "add pub struct" "printf '\npub struct AddedS { pub a: u32 }\n' >> $FILE"
  measure "add trait impl" "printf '\npub struct ImplS;\nimpl Default for ImplS { fn default() -> Self { ImplS } }\n' >> $FILE"
  measure "change existing pub fn" "sed -i '' 's/pub fn _existing_api() -> u32 { 1 }/pub fn _existing_api() -> u64 { 2 }/' $FILE"
done
