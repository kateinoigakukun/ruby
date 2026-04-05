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

cc_bin="${CC:-cc}"

tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

cat >"$tmpdir/sizes.c" <<'C_EOF'
#include <stdio.h>
#include <stddef.h>
#include <stdint.h>
#include <sys/types.h>
#include <time.h>
int main(void) {
  printf("SIZEOF_INT=%zu\n", sizeof(int));
  printf("SIZEOF_SHORT=%zu\n", sizeof(short));
  printf("SIZEOF_LONG=%zu\n", sizeof(long));
  printf("SIZEOF_LONG_LONG=%zu\n", sizeof(long long));
  printf("SIZEOF_OFF_T=%zu\n", sizeof(off_t));
  printf("SIZEOF_VOIDP=%zu\n", sizeof(void*));
  printf("SIZEOF_FLOAT=%zu\n", sizeof(float));
  printf("SIZEOF_DOUBLE=%zu\n", sizeof(double));
  printf("SIZEOF_TIME_T=%zu\n", sizeof(time_t));
  printf("SIZEOF_CLOCK_T=%zu\n", sizeof(clock_t));
  printf("SIZEOF_SIZE_T=%zu\n", sizeof(size_t));
  printf("SIZEOF_PTRDIFF_T=%zu\n", sizeof(ptrdiff_t));
  return 0;
}
C_EOF

"$cc_bin" "$tmpdir/sizes.c" -o "$tmpdir/sizes"
"$tmpdir/sizes" > "$tmpdir/probed.env"

snapshot_define() {
  local key="$1"
  awk -v k="$key" '$1 == "#define" && $2 == k { print $3; exit }' "$SNAPSHOT"
}

probed_define() {
  local key="$1"
  awk -F= -v k="$key" '$1 == k { print $2; exit }' "$tmpdir/probed.env"
}

validate_define() {
  local key="$1"
  local expected
  local probed
  expected="$(snapshot_define "$key")"
  probed="$(probed_define "$key")"
  if [[ -z "$expected" || -z "$probed" ]]; then
    echo "failed to resolve define $key (expected='$expected' probed='$probed')" >&2
    exit 1
  fi
  if [[ "$expected" != "$probed" ]]; then
    echo "config_probe mismatch for $key: snapshot=$expected probed=$probed" >&2
    exit 1
  fi
}

validate_define SIZEOF_INT
validate_define SIZEOF_SHORT
validate_define SIZEOF_LONG
validate_define SIZEOF_LONG_LONG
validate_define SIZEOF_OFF_T
validate_define SIZEOF_VOIDP
validate_define SIZEOF_FLOAT
validate_define SIZEOF_DOUBLE
validate_define SIZEOF_TIME_T
validate_define SIZEOF_CLOCK_T
validate_define SIZEOF_SIZE_T
validate_define SIZEOF_PTRDIFF_T

platform="${uname_m}-linux"

mkdir -p "$(dirname "$OUT")"
awk -v platform="$platform" '
  $1 == "#define" && $2 == "RUBY_PLATFORM" {
    print "#define RUBY_PLATFORM \"" platform "\""
    next
  }
  { print }
' "$SNAPSHOT" > "$OUT"
