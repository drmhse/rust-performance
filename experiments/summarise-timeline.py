#!/usr/bin/env python3
"""Turns a per-unit timing log into the concurrency profile of a build.

The log is one line per rustc invocation: crate name, start, end, duration.
What matters is how many run at once over time, because a build that uses two
of ten cores is bound by its dependency chain rather than by the compiler.
"""
import sys, collections

rows = []
for line in open(sys.argv[1]):
    parts = line.split()
    if len(parts) == 4:
        rows.append((parts[0], float(parts[1]), float(parts[2]), float(parts[3])))
if not rows:
    sys.exit("no timing rows found")

t0 = min(r[1] for r in rows)
t1 = max(r[2] for r in rows)
total_cpu = sum(r[3] for r in rows)

STEP = 0.25
buckets = [0] * (int((t1 - t0) / STEP) + 2)
for _, s, e, _ in rows:
    for i in range(int((s - t0) / STEP), int((e - t0) / STEP) + 1):
        buckets[i] += 1

print(f"units {len(rows)}, wall {t1-t0:.1f}s, cpu {total_cpu:.1f}s")
print(f"mean concurrency {sum(buckets)/len(buckets):.2f}")
tail = buckets[len(buckets)//3:]
print(f"mean concurrency over the last two thirds {sum(tail)/len(tail):.2f}")
print("timeline (units running per 0.25s, capped at 9 for display):")
print("  " + "".join(str(min(b, 9)) for b in buckets))
print("\nslowest units:")
for name, s, _, d in sorted(rows, key=lambda r: -r[3])[:8]:
    print(f"  {name:34} {d:6.2f}s  starts at +{s-t0:5.1f}s")
