#!/usr/bin/env bash
set -euo pipefail

# Buck2 prep (configure-free): generate CRuby source/header artifacts needed
# by the BUCK graph, but do not run autoconf/configure/make.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

RUBY_BIN=${RUBY_BIN:-ruby}

# 1) Ensure a concrete ruby/config.h for this host platform (not pinned in git).
UNAME_S="$(uname -s)"
UNAME_M="$(uname -m)"
case "$UNAME_S" in
  Linux)   ARCH_DIR="${UNAME_M}-linux" ;;
  Darwin)  ARCH_DIR="${UNAME_M}-darwin" ;;
  *)       echo "unsupported host OS for prep: $UNAME_S" >&2; exit 1 ;;
esac
RUBY_CONFIG=".ext/include/${ARCH_DIR}/ruby/config.h"
if [[ ! -f "$RUBY_CONFIG" ]]; then
  if [[ ! -f configure ]]; then
    ./autogen.sh
  fi
  ./configure --disable-install-doc
fi
if [[ ! -f "$RUBY_CONFIG" ]]; then
  echo "failed to produce $RUBY_CONFIG" >&2
  exit 1
fi

mkdir -p include/ruby
cp "$RUBY_CONFIG" include/ruby/config.h

# 2) Generated headers/sources from templates.
"$RUBY_BIN" tool/generic_erb.rb --output=id.h template/id.h.tmpl
"$RUBY_BIN" tool/generic_erb.rb -c -o known_errors.inc template/known_errors.inc.tmpl defs/known_errors.def
"$RUBY_BIN" tool/generic_erb.rb -c -o vm_call_iseq_optimized.inc template/call_iseq_optimized.inc.tmpl
"$RUBY_BIN" tool/generic_erb.rb -c -o encdb.h template/encdb.h.tmpl enc enc
"$RUBY_BIN" tool/generic_erb.rb -c -o transdb.h template/transdb.h.tmpl enc/trans enc/trans

# 3) Parser generation.
"$RUBY_BIN" tool/id2token.rb parse.y | "$RUBY_BIN" tool/lrama/exe/lrama -o parse.c -Hparse.h - parse.y

# 4) newline transcode source.
mkdir -p enc/trans
"$RUBY_BIN" tool/transcode-tblgen.rb -vo enc/trans/newline.c enc/trans/newline.trans

# 5) verconf.h from current static configuration values.
cat > verconf.h <<'EOF'
#define RUBY_BASE_NAME			"ruby"
#define RUBY_VERSION_NAME		"ruby-"RUBY_LIB_VERSION
#define RUBY_LIB_VERSION_STYLE		3	/* full */
#define RUBY_EXEC_PREFIX		"/usr/local"
#define RUBY_LIB_PREFIX 		RUBY_EXEC_PREFIX"/lib/ruby"
#define RUBY_ARCH_PREFIX_FOR(arch)	RUBY_LIB_PREFIX"/"arch
#define RUBY_SITEARCH_PREFIX_FOR(arch)	RUBY_LIB_PREFIX"/"arch
#define RUBY_LIB			RUBY_LIB_PREFIX"/"RUBY_LIB_VERSION
#define RUBY_ARCH_LIB_FOR(arch) 	RUBY_LIB"/"arch
#define RUBY_SITE_LIB			RUBY_LIB_PREFIX"/site_ruby"
#define RUBY_SITE_ARCH_LIB_FOR(arch)	RUBY_SITE_LIB2"/"arch
#define RUBY_VENDOR_LIB 		RUBY_LIB_PREFIX"/vendor_ruby"
#define RUBY_VENDOR_ARCH_LIB_FOR(arch)	RUBY_VENDOR_LIB2"/"arch
EOF

# 6) Builtin binary: keep existing artifact if present; otherwise synthesize empty table.
if [[ ! -f builtin_binary.rbbin ]]; then
  cat > builtin_binary.rbbin <<'EOF'
static const struct builtin_binary builtin_binary[] = {
    { NULL, },
};
#define BUILTIN_BINARY_SIZE 0
EOF
fi

echo "buck2 prep complete (configure-free)"
