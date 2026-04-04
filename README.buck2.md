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

This runs `autogen/configure` and generation targets.

## Build

Requires a working `buck2` binary in PATH.

```bash
buck2 build //:miniruby
buck2 run //:miniruby -- --version
```

## Notes

- Prep currently uses Make for generation-only tasks (`parse.c`, `encdb.h`, `transdb.h`, `verconf.h`, `builtin_binary.rbbin`, etc.).
- Buck handles compile/link of miniruby and core graph.
- Next milestones: generated sources as Buck rules (genrule), full `ruby` target, ext/ tree, benchmark harness.
