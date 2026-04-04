#!/usr/bin/env bash
set -euo pipefail

# Generates CRuby configure + generated sources used by BUCK targets.
# This is prep only; Buck handles compile/link (no make wrapper build).

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

if [[ ! -f configure ]]; then
  ./autogen.sh
fi

if [[ ! -f Makefile ]]; then
  ./configure --disable-install-doc
fi

make -j"$(nproc)" srcs-enc parse.c encdb.h transdb.h known_errors.inc vm_call_iseq_optimized.inc id.h verconf.h builtin_binary.rbbin

echo "prep complete"
