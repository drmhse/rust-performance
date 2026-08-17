# Patches

Both patches are verified to apply cleanly to the upstream commits recorded in
`BASE.txt`. They are plain `git diff` output, so `git apply` is enough and no
commit metadata is carried.

| patch | lines | touches |
|---|---|---|
| `cargo.patch` | 2913 | 9 modified files, 5 new files |
| `rustc.patch` | 780 | 9 modified files, 1 new file |

## New files, and what each is for

| file | lines | purpose |
|---|---|---|
| `cargo/src/compiler/shared_cache.rs` | 596 | machine-wide artifact cache |
| `cargo/src/compiler/fingerprint/interface_hash.rs` | 808 | cutoff planning and metadata pinning |
| `cargo/src/compiler/fingerprint/read_set.rs` | 333 | per-item comparison, unsound, disabled |
| `cargo/src/compiler/job_queue/unit_costs.rs` | 276 | schedule by measured per-unit cost |
| `cargo/src/compiler/frontend_threads.rs` | 133 | graph-shaped thread allocation |
| `rustc/compiler/rustc_metadata/src/interface_hash.rs` | 302 | interface and surface hashes |

## Upstreaming

These are research patches and not all of them are in a state upstream would
accept.

`-Zadaptive-threads` is the most self-contained at 133 lines, and its measurement
story stands on its own.

`-Zinterface-hash` spans both repositories, so the rustc side would have to land
before the cargo side is testable. A change of that size in rustc normally goes
through a Major Change Proposal first.

`-Zshared-cache` is a design decision rather than an optimisation, and a patch of
this size arriving without prior discussion is unlikely to land.

`read_set.rs` is unsound and should not be proposed at all in its current form.

`-Zearly-metadata` works by skipping two `ensure_ok().analysis(())` guards in
`rustc_middle/src/ty/context.rs`. That is safe at the one call site it was
written for and would rightly be rejected as written.
