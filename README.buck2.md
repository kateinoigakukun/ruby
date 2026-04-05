# CRuby on Buck2 (WIP)

This repository starts a real Buck2 port of CRuby's core build graph.

## Current scope

- Buck2 builds `//:miniruby` from C/C/ASM/Rust(YJIT archive) sources directly.
- Core object graph includes VM, parser, Prism, encodings, missing/*, coroutine asm.
- `buck2 run //:miniruby -- --version` works.
- Not a thin `make` wrapper for compilation/link.

## Native prep target

Use Buck to run prep generators natively:

```bash
buck2 build //:prep_native
```

This runs generation rules for parser/template/transcode artifacts in `buck-out`.
`ruby_core` now consumes Buck-generated `parse.c`/`parse.h` and `newline.c`.

## Optional workspace prep

You can still run:

```bash
./tool/buck2_prep.sh
```

for a workspace-materialized prep flow (and host `config.h` materialization).

## Build

Requires a working `buck2` binary in PATH.

```bash
buck2 build //:miniruby
buck2 run //:miniruby -- --version
```

## Notes

- Buck has a native prep target `//:prep_native` for deterministic generators.
- `parse.c`/`parse.h`, `newline.c`, and generated include artifacts (`id.h`, `encdb.h`, `transdb.h`, `verconf.h`, `known_errors.inc`, `vm_call_iseq_optimized.inc`, `builtin_binary.rbbin`) are consumed from Buck gen targets.
- Host feature probing (`config.h`) is now synthesized by a Buck-native `config_probe` generator target (`:gen_ruby_config_h`) for Linux x86_64. It probes core ABI/header/library features at generation time and overlays those onto a checked-in baseline snapshot.
- Buck handles compile/link of miniruby and core graph.
- Next milestones: add Buck-native host feature probe replacement for `config.h`, full `ruby` target, ext/ tree, benchmark harness.
