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

This is now **configure-free**. It generates required artifacts directly via Ruby tools.

## Build

Requires a working `buck2` binary in PATH.

```bash
buck2 build //:miniruby
buck2 run //:miniruby -- --version
```

## Notes

- Prep is configure-free now, but still uses a host config header snapshot (`include/ruby/config.h`) for linux/x86_64.
- Buck handles compile/link of miniruby and core graph.
- Next milestones: move generation into BUCK genrules, add host feature probe replacement for `config.h`, full `ruby` target, ext/ tree, benchmark harness.
