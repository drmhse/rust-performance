#!/bin/zsh
# Per-unit start and end times for a cold build, which is what shows the shape:
# a wide parallel phase followed by a long serial tail.
set -u
source ${0:A:h}/lib.sh
need_cargo

PROJECT=${1:-ra}
LOG=$BENCH_ROOT/units-$PROJECT.log
WRAP=$BENCH_ROOT/rustc-wrapper.sh
REAL_RUSTC=${REAL_RUSTC:-$(rustup which rustc)}

cat > $WRAP <<WRAPPER
#!/bin/zsh
zmodload zsh/datetime
name=""; prev=""
for a in "\$@"; do [[ \$prev == "--crate-name" ]] && name=\$a; prev=\$a; done
s=\$EPOCHREALTIME
$REAL_RUSTC "\$@"
r=\$?
e=\$EPOCHREALTIME
printf '%s %.3f %.3f %.3f\n' "\${name:-none}" \$s \$e \$((e-s)) >> $LOG
exit \$r
WRAPPER
chmod +x $WRAP

rm -f $LOG; rm -rf $BENCH_ROOT/tl-$PROJECT
cd $BENCH_ROOT/$PROJECT || die "no project"
RUSTC=$WRAP $PATCHED_CARGO check --workspace --target-dir $BENCH_ROOT/tl-$PROJECT -q >/dev/null 2>&1

python3 ${0:A:h}/../experiments/summarise-timeline.py $LOG
