#!/bin/zsh
# Clones the test projects and generates the zero-dependency crate.
set -u
source ${0:A:h}/lib.sh

mkdir -p $BENCH_ROOT
for name url in ${(kv)PROJECTS}; do
  if [[ -d $BENCH_ROOT/$name ]]; then
    print "$name already present"
  else
    print "cloning $name"
    git clone --depth 1 $url $BENCH_ROOT/$name >/dev/null 2>&1 || die "clone failed: $name"
  fi
done

python3 ${0:A:h}/../experiments/generate-solo-crate.py $BENCH_ROOT/solo
print "solo crate: $(find $BENCH_ROOT/solo/src -name '*.rs' | xargs wc -l | tail -1)"
