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

cat >"$tmpdir/type_probe.c" <<'C_EOF'
#include <stdio.h>
#include <stddef.h>
#include <stdint.h>
#include <sys/types.h>
#include <time.h>

#define SIGNOF(type) ((((type)-1) < (type)0) ? -1 : +1)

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
  printf("SIZEOF_DEV_T=%zu\n", sizeof(dev_t));
  printf("SIZEOF_INTPTR_T=%zu\n", sizeof(intptr_t));
  printf("SIZEOF_UINTPTR_T=%zu\n", sizeof(uintptr_t));
  printf("SIZEOF_SSIZE_T=%zu\n", sizeof(ssize_t));

  printf("SIGNEDNESS_OF_PID_T=%d\n", SIGNOF(pid_t));
  printf("SIGNEDNESS_OF_UID_T=%d\n", SIGNOF(uid_t));
  printf("SIGNEDNESS_OF_GID_T=%d\n", SIGNOF(gid_t));
  printf("SIGNEDNESS_OF_TIME_T=%d\n", SIGNOF(time_t));
  printf("SIGNEDNESS_OF_DEV_T=%d\n", SIGNOF(dev_t));
  printf("SIGNEDNESS_OF_OFF_T=%d\n", SIGNOF(off_t));

#if defined(__SIZEOF_INT128__)
  printf("HAVE_INT128_T=1\n");
  printf("HAVE_UINT128_T=1\n");
  printf("SIZEOF___INT128=%d\n", (int)sizeof(__int128));
#else
  printf("HAVE_INT128_T=0\n");
  printf("HAVE_UINT128_T=0\n");
  printf("SIZEOF___INT128=0\n");
#endif

  return 0;
}
C_EOF
"$cc_bin" "$tmpdir/type_probe.c" -o "$tmpdir/type_probe"
"$tmpdir/type_probe" > "$tmpdir/probed.env"

get_probe() {
  local key="$1"
  awk -F= -v k="$key" '$1 == k { print $2; exit }' "$tmpdir/probed.env"
}

require_probe() {
  local key="$1"
  local value
  value="$(get_probe "$key")"
  if [[ -z "$value" ]]; then
    echo "missing required probe value: $key" >&2
    exit 1
  fi
  printf '%s' "$value"
}

cc_try() {
  local src="$1"
  shift
  if "$cc_bin" "$tmpdir/$src" -o "$tmpdir/${src%.c}" "$@" >/dev/null 2>&1; then
    return 0
  fi
  return 1
}

probe_header() {
  local macro="$1"
  local header="$2"
  cat >"$tmpdir/hdr.c" <<H_EOF
#include <$header>
int main(void) { return 0; }
H_EOF
  if cc_try hdr.c; then
    echo "$macro=1" >> "$tmpdir/probed.env"
  else
    echo "$macro=0" >> "$tmpdir/probed.env"
  fi
}

probe_symbol() {
  local macro="$1"
  local includes="$2"
  local body="$3"
  shift 3
  cat >"$tmpdir/sym.c" <<S_EOF
$includes
int main(void) { $body; return 0; }
S_EOF
  if cc_try sym.c "$@"; then
    echo "$macro=1" >> "$tmpdir/probed.env"
  else
    echo "$macro=0" >> "$tmpdir/probed.env"
  fi
}

probe_header HAVE_PTHREAD_H pthread.h
probe_header HAVE_PTHREAD_NP_H pthread_np.h
probe_header HAVE_DIRENT_H dirent.h
probe_header HAVE_SYS_EPOLL_H sys/epoll.h
probe_header HAVE_STDATOMIC_H stdatomic.h
probe_header HAVE_X86INTRIN_H x86intrin.h
probe_header HAVE_GMP_H gmp.h
probe_header HAVE_SYS_TIME_H sys/time.h
probe_header HAVE_SYS_RESOURCE_H sys/resource.h
probe_header HAVE_SYS_SELECT_H sys/select.h
probe_header HAVE_SYS_SYSCALL_H sys/syscall.h
probe_header HAVE_SYS_RANDOM_H sys/random.h
probe_header HAVE_SYS_MMAN_H sys/mman.h
probe_header HAVE_POLL_H poll.h
probe_header HAVE_UNISTD_H unistd.h
probe_header HAVE_FCNTL_H fcntl.h
probe_header HAVE_SYS_WAIT_H sys/wait.h
probe_header HAVE_DLFCN_H dlfcn.h
probe_header HAVE_ZLIB_H zlib.h

probe_symbol HAVE_LIBPTHREAD '#include <pthread.h>' 'pthread_t t; (void)t' -lpthread
probe_symbol HAVE_LIBGMP '#include <gmp.h>' 'mpz_t z; mpz_init(z); mpz_clear(z)' -lgmp
probe_symbol HAVE_LIBCRYPT '#include <unistd.h>
char *crypt(const char*, const char*);' '(void)crypt("x", "xx")' -lcrypt
probe_symbol HAVE_LIBZ '#include <zlib.h>' 'z_stream s; s.zalloc = Z_NULL; (void)s' -lz
probe_symbol HAVE_DLOPEN '#include <dlfcn.h>' 'void *h = dlopen("", RTLD_LAZY); (void)h' -ldl
probe_symbol HAVE_DLADDR '#include <dlfcn.h>' 'Dl_info i; (void)dladdr((void*)&dladdr, &i)' -ldl
probe_symbol HAVE_CLOCK_GETTIME '#include <time.h>' 'struct timespec ts; (void)clock_gettime(CLOCK_MONOTONIC, &ts)'
probe_symbol HAVE_CLOCK_GETRES '#include <time.h>' 'struct timespec ts; (void)clock_getres(CLOCK_MONOTONIC, &ts)'
probe_symbol HAVE_GETTIMEOFDAY '#include <sys/time.h>' 'struct timeval tv; (void)gettimeofday(&tv, 0)'
probe_symbol HAVE_GETRANDOM '#include <sys/random.h>' 'char b[1]; (void)getrandom(b, sizeof(b), 0)'
probe_symbol HAVE_GETCWD '#include <unistd.h>' 'char b[4]; (void)getcwd(b, sizeof(b))'
probe_symbol HAVE_MEMMOVE '#include <string.h>' 'char a[4]={0}; memmove(a, a, sizeof(a))'
probe_symbol HAVE_DUP '#include <unistd.h>' '(void)dup(0)'
probe_symbol HAVE_DUP2 '#include <unistd.h>' '(void)dup2(0, 1)'
probe_symbol HAVE_DUP3 '#define _GNU_SOURCE
#include <fcntl.h>
#include <unistd.h>' '(void)dup3(0, 1, O_CLOEXEC)'
probe_symbol HAVE_EXPLICIT_BZERO '#include <string.h>' 'char a[4]={0}; explicit_bzero(a, sizeof(a))'
probe_symbol HAVE_POLL '#include <poll.h>' '(void)poll(0, 0, 0)'
probe_symbol HAVE_PTHREAD_SIGMASK '#include <pthread.h>
#include <signal.h>' 'sigset_t s; sigemptyset(&s); (void)pthread_sigmask(SIG_SETMASK, &s, 0)'
probe_symbol HAVE_SYSCALL '#include <unistd.h>
#include <sys/syscall.h>' '(void)syscall(SYS_getpid)'
probe_symbol HAVE_LSTAT '#include <sys/stat.h>
#include <unistd.h>' 'struct stat st; (void)lstat(".", &st)'
probe_symbol HAVE_READLINK '#include <unistd.h>' 'char b[4]; (void)readlink(".", b, sizeof(b))'
probe_symbol HAVE_REALPATH '#include <stdlib.h>' 'char out[4]; (void)realpath(".", out)'
probe_symbol HAVE_MMAP '#include <sys/mman.h>' 'void *p = mmap(0, 4096, PROT_READ|PROT_WRITE, MAP_PRIVATE|MAP_ANONYMOUS, -1, 0); (void)p'
probe_symbol HAVE_MREMAP '#define _GNU_SOURCE
#include <sys/mman.h>' 'void *p = mremap((void*)0x1, 0, 0, MREMAP_MAYMOVE); (void)p'
probe_symbol HAVE_PIPE2 '#define _GNU_SOURCE
#include <fcntl.h>
#include <unistd.h>' 'int p[2]; (void)pipe2(p, O_CLOEXEC)'
probe_symbol HAVE_OPENAT '#include <fcntl.h>
#include <unistd.h>' '(void)openat(AT_FDCWD, ".", O_RDONLY)'
probe_symbol HAVE_FSTATAT '#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>' 'struct stat st; (void)fstatat(AT_FDCWD, ".", &st, 0)'
probe_symbol HAVE_FDOPENDIR '#include <dirent.h>' '(void)fdopendir(-1)'
probe_symbol HAVE_DIRFD '#include <dirent.h>' 'DIR *d = opendir("."); if (d) (void)dirfd(d)'
probe_symbol HAVE_GETRLIMIT '#include <sys/resource.h>' 'struct rlimit rl; (void)getrlimit(RLIMIT_NOFILE, &rl)'
probe_symbol HAVE_SETRLIMIT '#include <sys/resource.h>' 'struct rlimit rl; (void)setrlimit(RLIMIT_NOFILE, &rl)'
probe_symbol HAVE_FSYNC '#include <unistd.h>' '(void)fsync(0)'
probe_symbol HAVE_FDATASYNC '#include <unistd.h>' '(void)fdatasync(0)'
probe_symbol HAVE_WAITPID '#include <sys/types.h>
#include <sys/wait.h>' '(void)waitpid(-1, 0, WNOHANG)'

overrides="$tmpdir/overrides.h"
platform="${uname_m}-linux"

cat > "$overrides" <<O_EOF
/* config_probe overrides: generated by tool/config_probe/linux_x86_64/generate_config_h.sh */
#undef RUBY_PLATFORM
#define RUBY_PLATFORM "$platform"
O_EOF

emit_num_define() {
  local key="$1"
  local value
  value="$(require_probe "$key")"
  {
    echo "#undef $key"
    echo "#define $key $value"
  } >> "$overrides"
}

emit_have_define() {
  local key="$1"
  local value
  value="$(require_probe "$key")"
  if [[ "$value" == "1" ]]; then
    {
      echo "#undef $key"
      echo "#define $key 1"
    } >> "$overrides"
  fi
}

emit_num_define SIZEOF_INT
emit_num_define SIZEOF_SHORT
emit_num_define SIZEOF_LONG
emit_num_define SIZEOF_LONG_LONG
emit_num_define SIZEOF_OFF_T
emit_num_define SIZEOF_VOIDP
emit_num_define SIZEOF_FLOAT
emit_num_define SIZEOF_DOUBLE
emit_num_define SIZEOF_TIME_T
emit_num_define SIZEOF_CLOCK_T
emit_num_define SIZEOF_SIZE_T
emit_num_define SIZEOF_PTRDIFF_T
emit_num_define SIZEOF_DEV_T
emit_num_define SIZEOF_INTPTR_T
emit_num_define SIZEOF_UINTPTR_T
emit_num_define SIZEOF_SSIZE_T
emit_num_define SIZEOF___INT128

emit_num_define SIGNEDNESS_OF_PID_T
emit_num_define SIGNEDNESS_OF_UID_T
emit_num_define SIGNEDNESS_OF_GID_T
emit_num_define SIGNEDNESS_OF_TIME_T
emit_num_define SIGNEDNESS_OF_DEV_T
emit_num_define SIGNEDNESS_OF_OFF_T

emit_have_define HAVE_INT128_T
emit_have_define HAVE_UINT128_T
emit_have_define HAVE_PTHREAD_H
emit_have_define HAVE_PTHREAD_NP_H
emit_have_define HAVE_DIRENT_H
emit_have_define HAVE_SYS_EPOLL_H
emit_have_define HAVE_STDATOMIC_H
emit_have_define HAVE_X86INTRIN_H
emit_have_define HAVE_GMP_H
emit_have_define HAVE_SYS_TIME_H
emit_have_define HAVE_SYS_RESOURCE_H
emit_have_define HAVE_SYS_SELECT_H
emit_have_define HAVE_SYS_SYSCALL_H
emit_have_define HAVE_SYS_RANDOM_H
emit_have_define HAVE_SYS_MMAN_H
emit_have_define HAVE_POLL_H
emit_have_define HAVE_UNISTD_H
emit_have_define HAVE_FCNTL_H
emit_have_define HAVE_SYS_WAIT_H
emit_have_define HAVE_DLFCN_H
emit_have_define HAVE_ZLIB_H
emit_have_define HAVE_LIBPTHREAD
emit_have_define HAVE_LIBGMP
emit_have_define HAVE_LIBCRYPT
emit_have_define HAVE_LIBZ
emit_have_define HAVE_DLOPEN
emit_have_define HAVE_DLADDR
emit_have_define HAVE_CLOCK_GETTIME
emit_have_define HAVE_CLOCK_GETRES
emit_have_define HAVE_GETTIMEOFDAY
emit_have_define HAVE_GETRANDOM
emit_have_define HAVE_GETCWD
emit_have_define HAVE_MEMMOVE
emit_have_define HAVE_DUP
emit_have_define HAVE_DUP2
emit_have_define HAVE_DUP3
emit_have_define HAVE_EXPLICIT_BZERO
emit_have_define HAVE_POLL
emit_have_define HAVE_PTHREAD_SIGMASK
emit_have_define HAVE_SYSCALL
emit_have_define HAVE_LSTAT
emit_have_define HAVE_READLINK
emit_have_define HAVE_REALPATH
emit_have_define HAVE_MMAP
emit_have_define HAVE_MREMAP
emit_have_define HAVE_PIPE2
emit_have_define HAVE_OPENAT
emit_have_define HAVE_FSTATAT
emit_have_define HAVE_FDOPENDIR
emit_have_define HAVE_DIRFD
emit_have_define HAVE_GETRLIMIT
emit_have_define HAVE_SETRLIMIT
emit_have_define HAVE_FSYNC
emit_have_define HAVE_FDATASYNC
emit_have_define HAVE_WAITPID

mkdir -p "$(dirname "$OUT")"
awk -v injected="$overrides" '
  /^#endif \/\* INCLUDE_RUBY_CONFIG_H \*\// {
    while ((getline line < injected) > 0) print line
    close(injected)
    print
    next
  }
  { print }
' "$SNAPSHOT" > "$OUT"
