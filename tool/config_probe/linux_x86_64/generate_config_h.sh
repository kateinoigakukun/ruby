#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "usage: $0 <out-config.h>" >&2
  exit 2
fi

OUT="$1"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
SNAPSHOT="$ROOT/tool/config_probe/linux_x86_64/ruby_config.h"

if [[ ! -f "$SNAPSHOT" ]]; then
  echo "missing probe snapshot: $SNAPSHOT" >&2
  exit 1
fi

uname_s="$(uname -s)"
uname_m="$(uname -m)"
if [[ "$uname_s" != "Linux" || "$uname_m" != "x86_64" ]]; then
  echo "unsupported host for linux_x86_64 config probe: ${uname_s}:${uname_m}" >&2
  exit 1
fi

mkdir -p "$(dirname "$OUT")"
cp "$SNAPSHOT" "$OUT"
