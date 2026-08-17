#!/bin/zsh
# Is macro expansion expensive because of transcription, or because building an
# AST costs what it costs?
#
# Two crates with identical expanded content: one written out literally, one
# produced by a declarative macro. If transcription were the cost, the second
# would be much slower.
set -u
source ${0:A:h}/../harness/lib.sh

DIR=$BENCH_ROOT/macro-cost
mkdir -p $DIR && cd $DIR
python3 - <<'PY'
N = 8000
with open('literal.rs', 'w') as f:
    for i in range(N):
        f.write(f"pub struct S{i} {{ pub a: u32, pub b: String }}\n")
        f.write(f"impl S{i} {{ pub fn get(&self) -> u32 {{ self.a }} }}\n")
with open('generated.rs', 'w') as f:
    f.write("macro_rules! mk { ($($n:ident)*) => { $(\n")
    f.write("pub struct $n { pub a: u32, pub b: String }\n")
    f.write("impl $n { pub fn get(&self) -> u32 { self.a } }\n")
    f.write(")* } }\nmk! {\n")
    f.write(" ".join(f"S{i}" for i in range(N)))
    f.write("\n}\n")
PY

RUSTC_BIN=${REAL_RUSTC:-$(rustup which rustc)}
for f in literal generated; do
  print "=== $f ==="
  $RUSTC_BIN --crate-type lib --emit=metadata --crate-name x$f $f.rs \
    -Ztime-passes -o /dev/null 2>&1 \
    | grep -E 'parse_crate|macro_expand_crate|total' | sed 's/time: *//'
done
