#!/bin/zsh
# Shared configuration for every harness script.
#
# Paths come from the environment so the same scripts run against a patched
# toolchain or a stock one, which is what makes the "with and without" columns
# comparable.

zmodload zsh/datetime 2>/dev/null

# Where the patched cargo binary lives after `cargo build --release`.
: ${PATCHED_CARGO:="$HOME/src/cargo/target/release/cargo"}

# Where the patched rustc lives after `./x.py build --stage 1 compiler/rustc library`.
# Only the interface-hash and early-metadata experiments need it; the shared
# cache and adaptive threads work against stock rustc.
: ${PATCHED_RUSTC:="$HOME/src/rust/build/$(uname -m)-apple-darwin/stage1/bin/rustc"}

# Where the test projects are cloned to, and where target directories go.
: ${BENCH_ROOT:="/tmp/rsbench"}

# Toolchain used for everything. The patched cargo needs a recent nightly
# because the repository's own MSRV runs ahead of stable.
: ${RUSTUP_TOOLCHAIN:=nightly}
export RUSTUP_TOOLCHAIN

die() { print -u2 "error: $*"; exit 1 }

need_cargo() {
  [[ -x $PATCHED_CARGO ]] || die "no patched cargo at $PATCHED_CARGO (set PATCHED_CARGO)"
}

need_rustc() {
  [[ -x $PATCHED_RUSTC ]] || die "no patched rustc at $PATCHED_RUSTC (set PATCHED_RUSTC)"
}

# Wall-clock seconds for a command, with output discarded.
time_it() {
  local s=$EPOCHREALTIME
  "$@" >/dev/null 2>&1
  local e=$EPOCHREALTIME
  print -- $((e-s))
}

# How many times rustc was invoked, which is the number that explains a timing.
# `cargo -v` announces each invocation on stderr.
count_rustc() {
  "$@" -v 2>&1 >/dev/null | grep -cE 'Running .*--crate-name'
}

# The projects every benchmark runs against. `solo` is generated rather than
# cloned, and exists to separate the cost of a project's own code from the cost
# of its dependencies.
typeset -gA PROJECTS
PROJECTS=(
  ra    "https://github.com/rust-lang/rust-analyzer"
  tokio "https://github.com/tokio-rs/tokio"
  rg    "https://github.com/BurntSushi/ripgrep"
  clap  "https://github.com/clap-rs/clap"
)
