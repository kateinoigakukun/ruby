# CRuby on Buck2 (WIP)

This repository starts a real Buck2 port of CRuby's core build graph.

## Current scope

- Buck2 builds `//:miniruby` from C/C/ASM sources directly.
- Core object graph includes VM, parser, Prism, encodings, missing/*, coroutine asm.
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
```

## Notes

- Buck2 binary bootstrap/build is environment-specific; if missing, build Buck2 from `/workspace/repos/buck2`.
- Next milestones: generated sources as Buck rules (genrule), YJIT Rust integration, full `ruby` target, ext/ tree.
