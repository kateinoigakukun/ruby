# CRuby on Buck2 (WIP)

This repository starts a real Buck2 port of CRuby's core build graph.

## Current scope

- Buck2 builds `//:miniruby` from C/C/ASM/Rust(YJIT archive) sources directly.
- Core object graph includes VM, parser, Prism, encodings, missing/*, coroutine asm.
- `buck2 run //:miniruby -- --version` works.
- Not a thin `make` wrapper for compilation/link.

## One-time prep

CRuby needs generated sources/headers from templates.

```bash
./tool/buck2_prep.sh
```

This generates required artifacts directly via Ruby tools, and materializes
`include/ruby/config.h` from host probe output.

## Build

Requires a working `buck2` binary in PATH.

```bash
buck2 build //:miniruby
buck2 run //:miniruby -- --version
```

## Notes

- Prep computes host config and copies `.ext/include/<arch>/ruby/config.h` to `include/ruby/config.h`.
- Buck handles compile/link of miniruby and core graph.
- Next milestones: move generation into BUCK genrules, add host feature probe replacement for `config.h`, full `ruby` target, ext/ tree, benchmark harness.
