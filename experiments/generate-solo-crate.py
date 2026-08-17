#!/usr/bin/env python3
"""Generates a single crate with no dependencies.

Every other test project mixes the cost of its own code with the cost of its
dependency tree, and those respond to different changes. This one isolates the
first: 36,000 lines across 40 modules, with enough derives, generics and
collection use to exercise type checking rather than only parsing.
"""
import sys, pathlib, textwrap

root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "solo")
(root / "src").mkdir(parents=True, exist_ok=True)

(root / "Cargo.toml").write_text(textwrap.dedent("""\
    [package]
    name = "solo"
    version = "0.1.0"
    edition = "2021"

    [dependencies]
"""))

MODULES, PER_MODULE = 40, 60
for m in range(MODULES):
    body = []
    for i in range(PER_MODULE):
        body.append(f"""
#[derive(Debug, Clone, PartialEq)]
pub struct T{m}_{i} {{ pub a: u32, pub b: String, pub c: Vec<u8> }}
impl T{m}_{i} {{
    pub fn new(a: u32) -> Self {{ Self {{ a, b: String::new(), c: Vec::new() }} }}
    pub fn sum(&self, xs: &[u32]) -> u32 {{ xs.iter().copied().fold(self.a, |x, y| x.wrapping_add(y)) }}
    pub fn map(&self) -> std::collections::HashMap<String, u32> {{
        let mut m = std::collections::HashMap::new();
        m.insert(self.b.clone(), self.a);
        m
    }}
}}
pub fn f{m}_{i}(v: Vec<T{m}_{i}>) -> Option<u32> {{
    v.iter().map(|t| t.sum(&[1, 2, 3])).max()
}}""")
    (root / "src" / f"m{m}.rs").write_text("\n".join(body))

(root / "src" / "lib.rs").write_text("\n".join(f"pub mod m{m};" for m in range(MODULES)) + "\n")
print(f"wrote {MODULES * PER_MODULE * 4} items to {root}")
