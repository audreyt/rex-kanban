/* SPDX-License-Identifier: CC0-1.0 */
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <termios.h>
#include <time.h>
#include <unistd.h>

typedef struct {
  uint32_t h[8];
  uint8_t buf[64];
  size_t buflen;
  uint64_t total;
} KbSha256;

static const uint32_t kb_sha_k[64] = {
  0x428a2f98u,0x71374491u,0xb5c0fbcfu,0xe9b5dba5u,0x3956c25bu,0x59f111f1u,0x923f82a4u,0xab1c5ed5u,
  0xd807aa98u,0x12835b01u,0x243185beu,0x550c7dc3u,0x72be5d74u,0x80deb1feu,0x9bdc06a7u,0xc19bf174u,
  0xe49b69c1u,0xefbe4786u,0x0fc19dc6u,0x240ca1ccu,0x2de92c6fu,0x4a7484aau,0x5cb0a9dcu,0x76f988dau,
  0x983e5152u,0xa831c66du,0xb00327c8u,0xbf597fc7u,0xc6e00bf3u,0xd5a79147u,0x06ca6351u,0x14292967u,
  0x27b70a85u,0x2e1b2138u,0x4d2c6dfcu,0x53380d13u,0x650a7354u,0x766a0abbu,0x81c2c92eu,0x92722c85u,
  0xa2bfe8a1u,0xa81a664bu,0xc24b8b70u,0xc76c51a3u,0xd192e819u,0xd6990624u,0xf40e3585u,0x106aa070u,
  0x19a4c116u,0x1e376c08u,0x2748774cu,0x34b0bcb5u,0x391c0cb3u,0x4ed8aa4au,0x5b9cca4fu,0x682e6ff3u,
  0x748f82eeu,0x78a5636fu,0x84c87814u,0x8cc70208u,0x90befffaU,0xa4506cebu,0xbef9a3f7u,0xc67178f2u
};

static uint32_t kb_rotr(uint32_t x, uint32_t n) { return (x >> n) | (x << (32u - n)); }

static void kb_sha256_block(KbSha256 *c, const uint8_t b[64]) {
  uint32_t w[64];
  for (int i = 0; i < 16; i++) {
    w[i] = ((uint32_t)b[i * 4] << 24) | ((uint32_t)b[i * 4 + 1] << 16) |
           ((uint32_t)b[i * 4 + 2] << 8) | (uint32_t)b[i * 4 + 3];
  }
  for (int i = 16; i < 64; i++) {
    uint32_t s0 = kb_rotr(w[i - 15], 7) ^ kb_rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
    uint32_t s1 = kb_rotr(w[i - 2], 17) ^ kb_rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
    w[i] = w[i - 16] + s0 + w[i - 7] + s1;
  }
  uint32_t a = c->h[0], bb = c->h[1], cc = c->h[2], d = c->h[3];
  uint32_t ee = c->h[4], f = c->h[5], g = c->h[6], hh = c->h[7];
  for (int i = 0; i < 64; i++) {
    uint32_t S1 = kb_rotr(ee, 6) ^ kb_rotr(ee, 11) ^ kb_rotr(ee, 25);
    uint32_t ch = (ee & f) ^ ((~ee) & g);
    uint32_t t1 = hh + S1 + ch + kb_sha_k[i] + w[i];
    uint32_t S0 = kb_rotr(a, 2) ^ kb_rotr(a, 13) ^ kb_rotr(a, 22);
    uint32_t maj = (a & bb) ^ (a & cc) ^ (bb & cc);
    uint32_t t2 = S0 + maj;
    hh = g; g = f; f = ee; ee = d + t1;
    d = cc; cc = bb; bb = a; a = t1 + t2;
  }
  c->h[0] += a; c->h[1] += bb; c->h[2] += cc; c->h[3] += d;
  c->h[4] += ee; c->h[5] += f; c->h[6] += g; c->h[7] += hh;
}

static void kb_sha256_init(KbSha256 *c) {
  c->h[0] = 0x6a09e667u; c->h[1] = 0xbb67ae85u; c->h[2] = 0x3c6ef372u; c->h[3] = 0xa54ff53au;
  c->h[4] = 0x510e527fu; c->h[5] = 0x9b05688cu; c->h[6] = 0x1f83d9abu; c->h[7] = 0x5be0cd19u;
  c->buflen = 0;
  c->total = 0;
}

static void kb_sha256_update(KbSha256 *c, const uint8_t *data, size_t len) {
  c->total += (uint64_t)len;
  size_t i = 0;
  if (c->buflen > 0) {
    size_t take = 64 - c->buflen;
    if (take > len) take = len;
    memcpy(c->buf + c->buflen, data, take);
    c->buflen += take;
    i += take;
    if (c->buflen == 64) {
      kb_sha256_block(c, c->buf);
      c->buflen = 0;
    }
  }
  while (i + 64 <= len) {
    kb_sha256_block(c, data + i);
    i += 64;
  }
  if (i < len) {
    c->buflen = len - i;
    memcpy(c->buf, data + i, c->buflen);
  }
}

static void kb_sha256_final_hex(KbSha256 *c, char out[65]) {
  uint64_t bits = c->total * 8u;
  uint8_t pad = 0x80u;
  kb_sha256_update(c, &pad, 1);
  uint8_t zero = 0;
  while (c->buflen != 56) kb_sha256_update(c, &zero, 1);
  uint8_t len_b[8];
  for (int i = 0; i < 8; i++) len_b[i] = (uint8_t)((bits >> (56 - i * 8)) & 0xffu);
  kb_sha256_update(c, len_b, 8);
  static const char hex[] = "0123456789abcdef";
  for (int i = 0; i < 8; i++) {
    for (int j = 0; j < 8; j++) {
      out[i * 8 + j] = hex[(c->h[i] >> (28 - j * 4)) & 0xfu];
    }
  }
  out[64] = '\0';
}

static int kb_is_single_sshsig_pem(const char *buf, size_t len) {
  static const char h1[] = "-----BEGIN ";
  static const char h2[] = "SSH SIGNATURE-----";
  static const char f1[] = "-----END ";
  const size_t hlen = (sizeof(h1) - 1) + (sizeof(h2) - 1);
  const size_t flen = (sizeof(f1) - 1) + (sizeof(h2) - 1);
  while (len > 0 && (buf[len - 1] == '\n' || buf[len - 1] == '\r')) len--;
  if (len <= hlen + flen + 2) return 0;
  if (memcmp(buf, h1, sizeof(h1) - 1) != 0 || memcmp(buf + sizeof(h1) - 1, h2, sizeof(h2) - 1) != 0) return 0;
  size_t pos = hlen;
  if (buf[pos] == '\r') pos++;
  if (pos >= len || buf[pos] != '\n') return 0;
  pos++;
  if (len < pos + flen + 1) return 0;
  if (memcmp(buf + len - flen, f1, sizeof(f1) - 1) != 0 ||
      memcmp(buf + len - (sizeof(h2) - 1), h2, sizeof(h2) - 1) != 0) return 0;
  size_t end = len - flen;
  if (end <= pos || buf[end - 1] != '\n') return 0;
  size_t b64_count = 0;
  for (size_t i = pos; i < end; i++) {
    unsigned char ch = (unsigned char)buf[i];
    if ((ch >= 'A' && ch <= 'Z') || (ch >= 'a' && ch <= 'z') ||
        (ch >= '0' && ch <= '9') || ch == '+' || ch == '/' || ch == '=') {
      b64_count++;
    } else if (ch == '\r' || ch == '\n') {
      continue;
    } else {
      return 0;
    }
  }
  return b64_count >= 16;
}

static int kb_ends_with(const char *s, const char *suf) {
  size_t sl = strlen(s), sufl = strlen(suf);
  return sl >= sufl && memcmp(s + sl - sufl, suf, sufl) == 0;
}

static int kb_safe_ident(const char *s, size_t n) {
  if (n == 0 || n > 120 || s[0] == '.') return 0;
  for (size_t i = 0; i < n; i++) {
    unsigned char ch = (unsigned char)s[i];
    if (!((ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z') ||
          (ch >= '0' && ch <= '9') || ch == '_' || ch == '.' || ch == '-')) return 0;
  }
  return 1;
}

static int kb_read_sig_path_impl(const char *dir, const char *path, int allow_mode, char **out_buf, size_t *out_len) {
  int cur = -1, sub = -1, fd = -1;
  char *buf = NULL;
  size_t got = 0;
  uid_t me = geteuid();
  const char *rel = path;
  if (!dir || !path || !dir[0] || !path[0]) return EINVAL;
  if (path[0] == '/') {
    size_t dlen = strlen(dir);
    while (dlen > 1 && dir[dlen - 1] == '/') dlen--;
    if (strncmp(path, dir, dlen) == 0 && path[dlen] == '/') {
      rel = path + dlen + 1;
    } else {
      return EACCES;
    }
  }
  int is_sigs = (strncmp(rel, "sigs/", 5) == 0);
  int is_web = (strncmp(rel, "web/signed/", 11) == 0);
  const char *fname = NULL;
  if (allow_mode == 0) {
    if (!is_sigs) return EACCES;
    fname = rel + 5;
  } else if (allow_mode == 1) {
    if (!is_web) return EACCES;
    fname = rel + 11;
  } else {
    if (is_sigs) fname = rel + 5;
    else if (is_web) fname = rel + 11;
    else return EACCES;
  }
  size_t flen = strlen(fname);
  if (!kb_safe_ident(fname, flen) || !kb_ends_with(fname, ".sig")) return EINVAL;

  cur = open(dir, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
  if (cur < 0) return errno;

  if (is_sigs) {
    sub = openat(cur, "sigs", O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    close(cur);
    cur = -1;
    if (sub < 0) return errno;
    struct stat st;
    if (fstat(sub, &st) < 0 || !S_ISDIR(st.st_mode) || st.st_uid != me || (st.st_mode & 0077) != 0) {
      close(sub);
      return EACCES;
    }
  } else {
    int wfd = openat(cur, "web", O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    close(cur);
    cur = -1;
    if (wfd < 0) return errno;
    struct stat wst;
    if (fstat(wfd, &wst) < 0 || !S_ISDIR(wst.st_mode) || wst.st_uid != me || (wst.st_mode & 0077) != 0) {
      close(wfd);
      return EACCES;
    }
    sub = openat(wfd, "signed", O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    close(wfd);
    if (sub < 0) return errno;
    struct stat sst;
    if (fstat(sub, &sst) < 0 || !S_ISDIR(sst.st_mode) || sst.st_uid != me || (sst.st_mode & 0077) != 0) {
      close(sub);
      return EACCES;
    }
  }

  fd = openat(sub, fname, O_RDONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC);
  close(sub);
  sub = -1;
  if (fd < 0) return errno;
  struct stat st;
  if (fstat(fd, &st) < 0 || !S_ISREG(st.st_mode) || st.st_nlink != 1 || st.st_uid != me ||
      (st.st_mode & 0077) != 0 || st.st_size <= 0 || st.st_size > 65536) {
    close(fd);
    return EINVAL;
  }
  buf = (char *)malloc((size_t)st.st_size + 1);
  if (!buf) {
    close(fd);
    return ENOMEM;
  }
  while (got < (size_t)st.st_size) {
    ssize_t n = read(fd, buf + got, (size_t)st.st_size - got);
    if (n < 0 && errno == EINTR) continue;
    if (n <= 0) break;
    got += (size_t)n;
  }
  close(fd);
  buf[got] = '\0';
  if (got != (size_t)st.st_size || !kb_is_single_sshsig_pem(buf, got)) {
    free(buf);
    return EINVAL;
  }
  *out_buf = buf;
  *out_len = got;
  return 0;
}

#ifndef KB_STANDALONE_SIG_TEST
static const char *kb_find_sys_bin(const char *name) {
  static const char *const dirs[] = {
    "/usr/bin", "/bin", NULL
  };
  static char found[256];
  for (int i = 0; dirs[i]; i++) {
    int n = snprintf(found, sizeof(found), "%s/%s", dirs[i], name);
    if (n > 0 && (size_t)n < sizeof(found)) {
      struct stat st;
      if (stat(found, &st) == 0 && S_ISREG(st.st_mode) && st.st_uid == 0 && (st.st_mode & 0022) == 0 && access(found, X_OK) == 0) {
        return found;
      }
    }
  }
  return NULL;
}

static int kb_write_all(int fd, const char *buf, size_t len) {
  size_t off = 0;
  while (off < len) {
    ssize_t n = write(fd, buf + off, len - off);
    if (n < 0) {
      if (errno == EINTR) continue;
      return -1;
    }
    off += (size_t)n;
  }
  return 0;
}

static int kb_run_clean_exec(const char *exe, char *const argv[], const char *chdir_path,
                             const char *stdin_buf, size_t stdin_len,
                             char *stdout_buf, size_t stdout_cap, size_t *stdout_len) {
  int in_pipe[2] = {-1, -1}, out_pipe[2] = {-1, -1};
  if (stdin_buf && pipe(in_pipe) < 0) return -1;
  if (stdout_buf && pipe(out_pipe) < 0) {
    if (in_pipe[0] >= 0) { close(in_pipe[0]); close(in_pipe[1]); }
    return -1;
  }
  pid_t pid = fork();
  if (pid < 0) {
    if (in_pipe[0] >= 0) { close(in_pipe[0]); close(in_pipe[1]); }
    if (out_pipe[0] >= 0) { close(out_pipe[0]); close(out_pipe[1]); }
    return -1;
  }
  if (pid == 0) {
    alarm(10);
    int devnull = open("/dev/null", O_RDWR);
    if (stdin_buf) {
      dup2(in_pipe[0], STDIN_FILENO);
      close(in_pipe[0]);
      close(in_pipe[1]);
    } else if (devnull >= 0) {
      dup2(devnull, STDIN_FILENO);
    }
    if (stdout_buf) {
      dup2(out_pipe[1], STDOUT_FILENO);
      close(out_pipe[0]);
      close(out_pipe[1]);
    } else if (devnull >= 0) {
      dup2(devnull, STDOUT_FILENO);
    }
    if (devnull >= 0) {
      dup2(devnull, STDERR_FILENO);
      if (devnull > 2) close(devnull);
    }
    if (chdir(chdir_path ? chdir_path : "/") != 0) _exit(126);
    char *envp[3];
    envp[0] = "PATH=/usr/bin:/bin";
    envp[1] = "LC_ALL=C";
    envp[2] = NULL;
    execve(exe, argv, envp);
    _exit(127);
  }
  if (stdin_buf) {
    close(in_pipe[0]);
    (void)kb_write_all(in_pipe[1], stdin_buf, stdin_len);
    close(in_pipe[1]);
  }
  if (stdout_buf) {
    close(out_pipe[1]);
    size_t got = 0;
    while (got + 1 < stdout_cap) {
      ssize_t n = read(out_pipe[0], stdout_buf + got, stdout_cap - 1 - got);
      if (n < 0 && errno == EINTR) continue;
      if (n <= 0) break;
      got += (size_t)n;
    }
    stdout_buf[got] = '\0';
    if (stdout_len) *stdout_len = got;
    close(out_pipe[0]);
  }
  int status = 0;
  while (waitpid(pid, &status, 0) < 0) {
    if (errno != EINTR) return -1;
  }
  if (!WIFEXITED(status)) return -1;
  return WEXITSTATUS(status);
}

static Term kb_pid(Env e, Term *args, IoWork *w) {
  return (Term)getpid();
}

static Term kb_realtime(Env e, Term *args, IoWork *w) {
  struct timespec ts;
  if (clock_gettime(CLOCK_REALTIME, &ts) < 0) return io_fail(e, errno, NULL);
  if (ts.tv_sec < 0) return io_fail(e, ERANGE, "negative Unix time");
  return io_done(e, (Term)ts.tv_sec * 1000 + ts.tv_nsec / 1000000);
}

static Term kb_size(Env e, Term *args, IoWork *w) {
  uint64_t len;
  char *path = io_cstr(e, args[0], &len);
  struct stat st;
  int err = io_nul(path, len) ? EINVAL : lstat(path, &st) < 0 ? errno : 0;
  free(path);
  if (err == ENOENT) return io_done(e, 0);
  if (err) return io_fail(e, err, NULL);
  if (!S_ISREG(st.st_mode)) return io_fail(e, EINVAL, "expected a regular file");
  return io_done(e, (Term)st.st_size);
}

static void kb_lock_call(IoWork *w) {
  int mode = (int)w->word;
  int flags = mode == 2 ? O_CREAT | O_RDWR | O_NOFOLLOW : O_DIRECTORY | O_RDONLY;
  int fd = open(w->data, flags | O_CLOEXEC, 0600);
  if (fd < 0) { w->code = errno; return; }
  if (mode == 2) {
    struct stat st;
    if (fstat(fd, &st) < 0 || !S_ISREG(st.st_mode) || st.st_nlink != 1) {
      w->code = EINVAL;
      close(fd);
      return;
    }
    if ((st.st_mode & 0777) != 0600 && fchmod(fd, 0600) < 0) {
      w->code = errno;
      close(fd);
      return;
    }
  }
  int op = mode == 2 ? LOCK_EX : (mode == 1 ? LOCK_SH : LOCK_EX) | LOCK_NB;
  int rc;
  do { rc = flock(fd, op); } while (rc < 0 && errno == EINTR);
  if (rc < 0) { w->code = errno; close(fd); return; }
  w->code = 0;
  w->made = fd;
}

static Term kb_lock_pack(Env e, IoWork *w) {
  free(w->data);
  return w->code ? io_fail(e, w->code, NULL) : io_done(e, io_hand(w->made));
}

static Term kb_lock(Env e, Term *args, IoWork *w) {
  w->data = io_cstr(e, args[0], &w->size);
  w->word = args[1];
  if (io_nul(w->data, w->size)) { w->code = EINVAL; return kb_lock_pack(e, w); }
  return io_work(w, kb_lock_call, kb_lock_pack);
}

static Term kb_sink(Env e, Term *args, IoWork *w) {
  uint64_t n, m;
  char *path = io_cstr(e, args[0], &n), *other = io_cstr(e, args[1], &m);
  int err = io_nul(path, n) || io_nul(other, m) ? EINVAL : 0, fd = -1;
  if (!err) {
    fd = open(path, O_WRONLY | O_CREAT | O_APPEND | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK, 0600);
    if (fd < 0) err = errno;
  }
  struct stat file, peer;
  if (!err && fstat(fd, &file) < 0) err = errno;
  if (!err && (!S_ISREG(file.st_mode) || file.st_nlink != 1)) err = EINVAL;
  if (!err) {
    if (stat(other, &peer) == 0) {
      if (file.st_dev == peer.st_dev && file.st_ino == peer.st_ino) err = EINVAL;
    } else if (errno != ENOENT && errno != EACCES) err = errno;
  }
  if (!err) {
    mode_t perm = file.st_mode & 0777;
    int is_inbox = kb_ends_with(path, "/inbox");
    int is_ledger = kb_ends_with(path, "/ledger");
    uid_t me = geteuid();
    if ((perm & 0007) != 0) {
      err = EACCES;
    } else if (file.st_uid != me) {
      if (!is_inbox || perm != 0620) err = EACCES;
    } else if (is_inbox && perm == 0620) {
    } else if (is_ledger && perm == 0640) {
    } else if (perm != 0600 && fchmod(fd, 0600) < 0) {
      err = errno;
    }
  }
  free(path);
  free(other);
  if (!err) return io_done(e, io_hand(fd));
  if (fd >= 0) close(fd);
  return io_fail(e, err, NULL);
}

static Term kb_open_owner_sink(Env e, Term *args, IoWork *w) {
  uint64_t dn;
  char *dir = io_cstr(e, args[0], &dn);
  int err = io_nul(dir, dn) ? EINVAL : 0, dfd = -1, wfd = -1, fd = -1;
  uid_t me = geteuid();
  if (!err) {
    dfd = open(dir, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (dfd < 0) err = errno;
  }
  if (!err) {
    if (mkdirat(dfd, "web", 0700) < 0 && errno != EEXIST) err = errno;
  }
  if (!err) {
    wfd = openat(dfd, "web", O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (wfd < 0) err = errno;
  }
  struct stat st;
  if (!err && (fstat(wfd, &st) < 0 || !S_ISDIR(st.st_mode) || st.st_uid != me || (st.st_mode & 0077) != 0)) {
    err = EACCES;
  }
  if (!err) {
    fd = openat(wfd, "owner-inbox", O_WRONLY | O_CREAT | O_APPEND | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK, 0600);
    if (fd < 0) err = errno;
  }
  if (!err && (fstat(fd, &st) < 0 || !S_ISREG(st.st_mode) || st.st_nlink != 1 || st.st_uid != me)) {
    err = EACCES;
  }
  if (!err && (st.st_mode & 0777) != 0600 && fchmod(fd, 0600) < 0) err = errno;
  if (wfd >= 0) close(wfd);
  if (dfd >= 0) close(dfd);
  free(dir);
  if (!err) return io_done(e, io_hand(fd));
  if (fd >= 0) close(fd);
  return io_fail(e, err, NULL);
}

static Term kb_std(Env e, Term *args, IoWork *w) {
  int original = (int)args[0];
  if (original != STDIN_FILENO && original != STDOUT_FILENO) return io_fail(e, EINVAL, NULL);
  int fd = fcntl(original, F_DUPFD_CLOEXEC, 3);
  return fd < 0 ? io_fail(e, errno, NULL) : io_done(e, io_hand(fd));
}

static Term kb_open_context(Env e, Term *args, IoWork *w) {
  uint64_t dn, kn;
  char *dir = io_cstr(e, args[0], &dn), *key = io_cstr(e, args[1], &kn);
  int err = 0, dfd = -1, cfd = -1, fd = -1;
  if (io_nul(dir, dn) || io_nul(key, kn) || !kb_safe_ident(key, (size_t)kn)) {
    err = ENOENT;
  }
  if (!err) {
    dfd = open(dir, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (dfd < 0) err = errno;
  }
  if (!err) {
    cfd = openat(dfd, "context", O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (cfd < 0) err = errno;
  }
  if (!err) {
    char fname[128];
    memcpy(fname, key, kn);
    memcpy(fname + kn, ".md", 4);
    fd = openat(cfd, fname, O_RDONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) err = errno;
  }
  struct stat st;
  if (!err && fstat(fd, &st) < 0) err = errno;
  if (!err && (!S_ISREG(st.st_mode) || st.st_size < 0 || st.st_size > 1048576)) err = EINVAL;
  size_t size = err ? 0 : (size_t)st.st_size;
  char *bytes = err ? NULL : malloc(size + 1);
  if (!err && !bytes) err = ENOMEM;
  size_t used = 0;
  while (!err && used <= size) {
    ssize_t n = read(fd, bytes + used, size + 1 - used);
    if (n < 0 && errno == EINTR) continue;
    if (n < 0) { err = EIO; break; }
    if (n == 0) break;
    used += (size_t)n;
  }
  if (!err && (used != size || memchr(bytes, 0, used))) err = EINVAL;
  if (cfd >= 0) close(cfd);
  if (dfd >= 0) close(dfd);
  free(dir);
  free(key);
  if (fd >= 0) close(fd);
  if (!err) {
    uint64_t length;
    char *encoded = io_cstr(e, io_str(e, bytes, used), &length);
    if (!encoded || length != used || memcmp(encoded, bytes, used)) err = EILSEQ;
    free(encoded);
  }
  Term result = err ? io_fail(e, err == ENOENT ? 2 : EINVAL, NULL) : io_done(e, io_str(e, bytes, used));
  free(bytes);
  return result;
}

static Term kb_read_sig_safe(Env e, Term *args, IoWork *w) {
  uint64_t dn, pn;
  char *dir = io_cstr(e, args[0], &dn), *path = io_cstr(e, args[1], &pn);
  int mode = (int)args[2];
  char *buf = NULL;
  size_t got = 0;
  int err = (io_nul(dir, dn) || io_nul(path, pn))
    ? EINVAL
    : kb_read_sig_path_impl(dir, path, mode, &buf, &got);
  free(dir);
  free(path);
  if (!err && buf && got > 0) {
    Term res = io_done(e, io_str(e, buf, got));
    free(buf);
    return res;
  }
  free(buf);
  return io_fail(e, err ? err : EINVAL, NULL);
}

static Term kb_web_server_active(Env e, Term *args, IoWork *w) {
  uint64_t dn;
  char *dir = io_cstr(e, args[0], &dn);
  int active = 0;
  uid_t me = geteuid();
  if (!io_nul(dir, dn) && dn > 0) {
    int dfd = open(dir, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (dfd >= 0) {
      int wfd = openat(dfd, "web", O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
      close(dfd);
      if (wfd >= 0) {
        struct stat wst;
        if (fstat(wfd, &wst) == 0 && S_ISDIR(wst.st_mode) && wst.st_uid == me && (wst.st_mode & 0077) == 0) {
          int lfd = openat(wfd, "server.lock", O_RDONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC);
          if (lfd >= 0) {
            struct stat lst;
            if (fstat(lfd, &lst) == 0 && S_ISREG(lst.st_mode) && lst.st_nlink == 1 &&
                lst.st_uid == me && (lst.st_mode & 0077) == 0) {
              if (flock(lfd, LOCK_SH | LOCK_NB) < 0 && (errno == EWOULDBLOCK || errno == EAGAIN)) {
                active = 1;
              }
            }
            close(lfd);
          }
        }
        close(wfd);
      }
    }
  }
  free(dir);
  return io_done(e, (Term)(active ? 1 : 0));
}

static Term kb_read_issued_nonce(Env e, Term *args, IoWork *w) {
  uint64_t dn, en;
  char *dir = io_cstr(e, args[0], &dn), *eid = io_cstr(e, args[1], &en);
  int err = 0;
  char buf[1025];
  size_t got = 0;
  uid_t me = geteuid();
  if (io_nul(dir, dn) || io_nul(eid, en) || dn == 0 || !kb_safe_ident(eid, (size_t)en)) {
    err = EINVAL;
  }
  int dfd = -1, wfd = -1, sfd = -1, fd = -1;
  if (!err) {
    dfd = open(dir, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (dfd < 0) err = errno;
  }
  if (!err) {
    wfd = openat(dfd, "web", O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (wfd < 0) err = errno;
    else {
      struct stat st;
      if (fstat(wfd, &st) < 0 || !S_ISDIR(st.st_mode) || st.st_uid != me || (st.st_mode & 0077) != 0) err = EACCES;
    }
  }
  if (!err) {
    sfd = openat(wfd, "signed", O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (sfd < 0) err = errno;
    else {
      struct stat st;
      if (fstat(sfd, &st) < 0 || !S_ISDIR(st.st_mode) || st.st_uid != me || (st.st_mode & 0077) != 0) err = EACCES;
    }
  }
  if (!err) {
    char fname[140];
    snprintf(fname, sizeof(fname), "%s.issued", eid);
    fd = openat(sfd, fname, O_RDONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) err = errno;
    else {
      struct stat st;
      if (fstat(fd, &st) < 0 || !S_ISREG(st.st_mode) || st.st_nlink != 1 ||
          st.st_uid != me || (st.st_mode & 0077) != 0 || st.st_size <= 0 || st.st_size > 1024) {
        err = EINVAL;
      } else {
        while (got < (size_t)st.st_size) {
          ssize_t n = read(fd, buf + got, (size_t)st.st_size - got);
          if (n < 0 && errno == EINTR) continue;
          if (n <= 0) break;
          got += (size_t)n;
        }
        buf[got] = '\0';
      }
    }
  }
  if (fd >= 0) close(fd);
  if (sfd >= 0) close(sfd);
  if (wfd >= 0) close(wfd);
  if (dfd >= 0) close(dfd);
  free(dir);
  free(eid);
  if (!err && got > 0) return io_done(e, io_str(e, buf, got));
  return io_fail(e, err ? err : EINVAL, NULL);
}

static Term kb_inbox_inspect(Env e, Term *args, IoWork *w) {
  uint64_t pn;
  char *path = io_cstr(e, args[0], &pn);
  uint64_t prefix_len = (uint64_t)args[1];
  char out[256];
  out[0] = '\0';
  if (io_nul(path, pn) || pn == 0) {
    strcpy(out, "invalid");
  } else {
    int fd = open(path, O_RDONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) {
      strcpy(out, errno == ENOENT ? "missing" : "invalid");
    } else {
      struct stat st;
      if (fstat(fd, &st) < 0 || !S_ISREG(st.st_mode) || st.st_nlink != 1) {
        strcpy(out, "invalid");
      } else {
        KbSha256 sha;
        kb_sha256_init(&sha);
        uint64_t want = (uint64_t)st.st_size < prefix_len ? (uint64_t)st.st_size : prefix_len;
        uint64_t rem = want;
        uint8_t chunk[4096];
        while (rem > 0) {
          size_t ask = rem < sizeof(chunk) ? (size_t)rem : sizeof(chunk);
          ssize_t n = read(fd, chunk, ask);
          if (n < 0 && errno == EINTR) continue;
          if (n <= 0) break;
          kb_sha256_update(&sha, chunk, (size_t)n);
          rem -= (uint64_t)n;
        }
        char hex[65];
        kb_sha256_final_hex(&sha, hex);
#ifdef __APPLE__
        long long msec = (long long)st.st_mtimespec.tv_sec;
        long mnsec = st.st_mtimespec.tv_nsec;
#else
        long long msec = (long long)st.st_mtim.tv_sec;
        long mnsec = st.st_mtim.tv_nsec;
#endif
        snprintf(out, sizeof(out), "ok\t%llu:%llu\t%llu\t%lld:%ld\t%s",
          (unsigned long long)st.st_dev,
          (unsigned long long)st.st_ino,
          (unsigned long long)st.st_size,
          msec, mnsec, hex);
      }
      close(fd);
    }
  }
  free(path);
  return io_done(e, io_str(e, out, strlen(out)));
}

static Term kb_open_at_offset(Env e, Term *args, IoWork *w) {
  uint64_t pn;
  char *path = io_cstr(e, args[0], &pn);
  uint64_t off = (uint64_t)args[1];
  int err = 0, fd = -1;
  if (io_nul(path, pn) || pn == 0) {
    err = EINVAL;
  } else {
    fd = open(path, O_RDONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) err = errno;
  }
  struct stat st;
  if (!err && (fstat(fd, &st) < 0 || !S_ISREG(st.st_mode) || st.st_nlink != 1)) err = EINVAL;
  if (!err && off > 0 && lseek(fd, (off_t)off, SEEK_SET) < 0) err = errno;
  free(path);
  if (!err) return io_done(e, io_hand(fd));
  if (fd >= 0) close(fd);
  return io_fail(e, err, NULL);
}

static Term kb_stage_sig(Env e, Term *args, IoWork *w) {
  uint64_t dn, en, sn;
  char *dir = io_cstr(e, args[0], &dn);
  char *eid = io_cstr(e, args[1], &en);
  char *src = io_cstr(e, args[2], &sn);
  int err = 0, sfd = -1, dfd = -1, gfd = -1, ofd = -1;
  char *buf = NULL;
  size_t got = 0;
  char out_rel[160];
  out_rel[0] = '\0';
  if (io_nul(dir, dn) || io_nul(eid, en) || io_nul(src, sn) || !kb_safe_ident(eid, (size_t)en)) {
    err = EINVAL;
  }
  if (!err) {
    sfd = open(src, O_RDONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC);
    if (sfd < 0) err = errno;
  }
  struct stat st;
  if (!err && (fstat(sfd, &st) < 0 || !S_ISREG(st.st_mode) || st.st_size <= 0 || st.st_size > 65536)) {
    err = EINVAL;
  }
  if (!err) {
    buf = (char *)malloc((size_t)st.st_size + 1);
    if (!buf) err = ENOMEM;
  }
  while (!err && got < (size_t)st.st_size) {
    ssize_t n = read(sfd, buf + got, (size_t)st.st_size - got);
    if (n < 0 && errno == EINTR) continue;
    if (n <= 0) break;
    got += (size_t)n;
  }
  if (!err) {
    dfd = open(dir, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (dfd < 0) err = errno;
  }
  if (!err && mkdirat(dfd, "sigs", 0700) < 0 && errno != EEXIST) err = errno;
  if (!err) {
    gfd = openat(dfd, "sigs", O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (gfd < 0) err = errno;
  }
  if (!err) {
    char fname[140];
    snprintf(fname, sizeof(fname), "%s.sig", eid);
    snprintf(out_rel, sizeof(out_rel), "sigs/%s", fname);
    ofd = openat(gfd, fname, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (ofd < 0) err = errno;
  }
  if (!err && kb_write_all(ofd, buf, got) != 0) err = errno;
  if (ofd >= 0) close(ofd);
  if (gfd >= 0) close(gfd);
  if (dfd >= 0) close(dfd);
  if (sfd >= 0) close(sfd);
  free(buf);
  free(dir);
  free(eid);
  free(src);
  if (!err) return io_done(e, io_str(e, out_rel, strlen(out_rel)));
  return io_fail(e, err, NULL);
}

static Term kb_verify_ssh_sig(Env e, Term *args, IoWork *w) {
  uint64_t dn, kn, sn, pn;
  char *dir = io_cstr(e, args[0], &dn);
  char *keys = io_cstr(e, args[1], &kn);
  char *sig_pem = io_cstr(e, args[2], &sn);
  char *payload = io_cstr(e, args[3], &pn);
  int ok = 0;
  if (!io_nul(dir, dn) && !io_nul(keys, kn) && !io_nul(sig_pem, sn) && !io_nul(payload, pn) &&
      dn > 0 && kn > 0 && sn > 0 && sn <= 65536) {
    char abs_dir[4096], abs_keys[4096];
    int paths_ok = 1;
    if (dir[0] != '/' || keys[0] != '/') {
      char cwd[4096];
      if (!getcwd(cwd, sizeof(cwd))) {
        paths_ok = 0;
      } else {
        if (dir[0] != '/') {
          int n = snprintf(abs_dir, sizeof(abs_dir), "%s/%s", cwd, dir);
          if (n <= 0 || (size_t)n >= sizeof(abs_dir)) paths_ok = 0;
        } else if (strlen(dir) < sizeof(abs_dir)) {
          strcpy(abs_dir, dir);
        } else {
          paths_ok = 0;
        }
        if (paths_ok) {
          if (keys[0] != '/') {
            int n = snprintf(abs_keys, sizeof(abs_keys), "%s/%s", cwd, keys);
            if (n <= 0 || (size_t)n >= sizeof(abs_keys)) paths_ok = 0;
          } else if (strlen(keys) < sizeof(abs_keys)) {
            strcpy(abs_keys, keys);
          } else {
            paths_ok = 0;
          }
        }
      }
    } else if (strlen(dir) < sizeof(abs_dir) && strlen(keys) < sizeof(abs_keys)) {
      strcpy(abs_dir, dir);
      strcpy(abs_keys, keys);
    } else {
      paths_ok = 0;
    }
    const char *keygen = paths_ok ? kb_find_sys_bin("ssh-keygen") : NULL;
    if (keygen) {
      char tmpl[4096];
      int n = snprintf(tmpl, sizeof(tmpl), "%s/.sigverify.XXXXXX", abs_dir);
      if (n > 0 && (size_t)n < sizeof(tmpl)) {
        int tfd = mkstemp(tmpl);
        if (tfd >= 0) {
          fchmod(tfd, 0600);
          if (kb_write_all(tfd, sig_pem, (size_t)sn) == 0) {
            close(tfd);
            tfd = -1;
            char *find_argv[8] = {
              (char *)keygen, "-Y", "find-principals", "-f", abs_keys, "-s", tmpl, NULL
            };
            char principals[4096];
            size_t plen = 0;
            if (kb_run_clean_exec(keygen, find_argv, "/", NULL, 0, principals, sizeof(principals), &plen) == 0 && plen > 0) {
              char *line = principals;
              while (line && *line) {
                char *nl = strchr(line, '\n');
                if (nl) *nl = '\0';
                size_t ll = strlen(line);
                if (ll > 0 && line[ll - 1] == '\r') line[--ll] = '\0';
                if (ll > 0) {
                  char *ver_argv[12] = {
                    (char *)keygen, "-Y", "verify", "-f", abs_keys, "-I", line, "-n", "kanban", "-s", tmpl, NULL
                  };
                  if (kb_run_clean_exec(keygen, ver_argv, "/", payload, (size_t)pn, NULL, 0, NULL) == 0) {
                    ok = 1;
                    break;
                  }
                }
                line = nl ? nl + 1 : NULL;
              }
            }
          }
          if (tfd >= 0) close(tfd);
          unlink(tmpl);
        }
      }
    }
  }
  free(dir);
  free(keys);
  free(sig_pem);
  free(payload);
  return io_done(e, (Term)(ok ? 1 : 0));
}

static int kb_manifest_has_rel(const char *manifest, const char *rel) {
  char needle[4200];
  int n = snprintf(needle, sizeof(needle), "  %s\n", rel);
  if (n <= 0 || (size_t)n >= sizeof(needle)) return 0;
  const char *p = manifest;
  while ((p = strstr(p, needle)) != NULL) {
    if ((size_t)(p - manifest) >= 64) {
      const char *ls = p - 64;
      if (ls == manifest || ls[-1] == '\n') return 1;
    }
    p += 2;
  }
  return 0;
}

static int kb_walk_check_manifest(const char *root, const char *rel_dir, const char *manifest, int depth) {
  if (depth > 12) return 0;
  char full[4096];
  int n = snprintf(full, sizeof(full), "%s/%s", root, rel_dir);
  if (n <= 0 || (size_t)n >= sizeof(full)) return 0;
  DIR *d = opendir(full);
  if (!d) return 0;
  struct dirent *de;
  int ok = 1;
  while ((de = readdir(d)) != NULL) {
    if (strcmp(de->d_name, ".") == 0 || strcmp(de->d_name, "..") == 0) continue;
    char child_rel[4096], child_full[4096];
    int n1 = snprintf(child_rel, sizeof(child_rel), "%s/%s", rel_dir, de->d_name);
    int n2 = snprintf(child_full, sizeof(child_full), "%s/%s", root, child_rel);
    if (n1 <= 0 || (size_t)n1 >= sizeof(child_rel) || n2 <= 0 || (size_t)n2 >= sizeof(child_full)) {
      ok = 0; break;
    }
    struct stat st;
    if (lstat(child_full, &st) != 0 || S_ISLNK(st.st_mode)) { ok = 0; break; }
    if (S_ISDIR(st.st_mode)) {
      if (!kb_walk_check_manifest(root, child_rel, manifest, depth + 1)) { ok = 0; break; }
    } else if (S_ISREG(st.st_mode)) {
      if (strcmp(child_rel, "src/evidence.bend") != 0 && !kb_manifest_has_rel(manifest, child_rel)) { ok = 0; break; }
    } else {
      ok = 0; break;
    }
  }
  closedir(d);
  return ok;
}

static Term kb_verify_manifest(Env e, Term *args, IoWork *w) {
  uint64_t rn, mn;
  char *root = io_cstr(e, args[0], &rn);
  char *manifest = io_cstr(e, args[1], &mn);
  int ok = 0;
  char resolved[4096];
  resolved[0] = '\0';
  if (!io_nul(root, rn) && !io_nul(manifest, mn) && rn > 0) {
    struct stat st;
    if (lstat(root, &st) == 0 && !S_ISLNK(st.st_mode) && S_ISDIR(st.st_mode)) {
      const char *sha = kb_find_sys_bin("sha256sum");
      char *argv_gnu[4] = { (char *)sha, "-c", "-", NULL };
      const char *shasum = sha ? NULL : kb_find_sys_bin("shasum");
      char *argv_bsd[6] = { (char *)shasum, "-a", "256", "-c", "-", NULL };
      if (sha) {
        ok = kb_run_clean_exec(sha, argv_gnu, root, manifest, (size_t)mn, NULL, 0, NULL) == 0;
      } else if (shasum) {
        ok = kb_run_clean_exec(shasum, argv_bsd, root, manifest, (size_t)mn, NULL, 0, NULL) == 0;
      }
      if (ok) {
        static const char *const subdirs[] = { "src", "core", "rules", "history", "flow", "web", NULL };
        for (int i = 0; subdirs[i]; i++) {
          if (!kb_walk_check_manifest(root, subdirs[i], manifest, 0)) {
            ok = 0;
            break;
          }
        }
      }
      if (ok) {
        int saved = open(".", O_RDONLY | O_DIRECTORY | O_CLOEXEC);
        if (saved >= 0) {
          if (chdir(root) == 0) {
            if (!getcwd(resolved, sizeof(resolved))) resolved[0] = '\0';
            (void)fchdir(saved);
          }
          close(saved);
        }
      }
    }
  }
  free(root);
  free(manifest);
  if (ok) return io_done(e, io_str(e, resolved, strlen(resolved)));
  return io_fail(e, 1, NULL);
}

static Term kb_notify(Env e, Term *args, IoWork *w) {
  uint64_t tn, bn;
  char *title = io_cstr(e, args[0], &tn);
  char *body = io_cstr(e, args[1], &bn);
  if (!io_nul(title, tn) && !io_nul(body, bn)) {
#ifdef __APPLE__
    const char *exe = kb_find_sys_bin("osascript");
#else
    const char *exe = kb_find_sys_bin("notify-send");
#endif
    if (exe) {
      pid_t p1 = fork();
      if (p1 == 0) {
        pid_t p2 = fork();
        if (p2 == 0) {
          alarm(5);
          int devnull = open("/dev/null", O_RDWR);
          if (devnull >= 0) {
            dup2(devnull, STDIN_FILENO);
            dup2(devnull, STDOUT_FILENO);
            dup2(devnull, STDERR_FILENO);
            if (devnull > 2) close(devnull);
          }
          (void)chdir("/");
          char *envp[12];
          int ei = 0;
          envp[ei++] = "PATH=/usr/bin:/bin";
          static const char *const keep[] = {
            "HOME", "USER", "DISPLAY", "WAYLAND_DISPLAY",
            "DBUS_SESSION_BUS_ADDRESS", "XDG_RUNTIME_DIR", NULL
          };
          for (int i = 0; keep[i] && ei < 11; i++) {
            const char *v = getenv(keep[i]);
            if (v) {
              size_t nl = strlen(keep[i]), vl = strlen(v);
              char *ent = (char *)malloc(nl + 1 + vl + 1);
              if (ent) {
                memcpy(ent, keep[i], nl);
                ent[nl] = '=';
                memcpy(ent + nl + 1, v, vl + 1);
                envp[ei++] = ent;
              }
            }
          }
          envp[ei] = NULL;
#ifdef __APPLE__
          char *argv[12] = {
            (char *)exe,
            "-e", "on run argv",
            "-e", "display notification (item 2 of argv) with title (item 1 of argv)",
            "-e", "end run",
            "--", title, body, NULL
          };
#else
          char *argv[8] = {
            (char *)exe, "-u", "critical", "--", title, body, NULL
          };
#endif
          execve(exe, argv, envp);
          _exit(0);
        }
        _exit(0);
      } else if (p1 > 0) {
        int st = 0;
        while (waitpid(p1, &st, 0) < 0 && errno == EINTR) {}
      }
    }
  }
  free(title);
  free(body);
  return io_done(e, (Term)0);
}

static Term kb_unlink_file(Env e, Term *args, IoWork *w) {
  uint64_t pn;
  char *path = io_cstr(e, args[0], &pn);
  if (!io_nul(path, pn) && pn > 0) (void)unlink(path);
  free(path);
  return io_done(e, (Term)0);
}

static Term kb_getcwd(Env e, Term *args, IoWork *w) {
  char buf[4096];
  if (!getcwd(buf, sizeof(buf))) return io_done(e, io_str(e, ".", 1));
  return io_done(e, io_str(e, buf, strlen(buf)));
}

static struct termios kb_saved_tty;
static int kb_tty_saved = 0;

static Term kb_tty_raw(Env e, Term *args, IoWork *w) {
  int enable = (int)args[0];
  int fd = open("/dev/tty", O_RDWR | O_CLOEXEC);
  if (fd < 0) return io_done(e, (Term)0);
  if (enable) {
    struct termios t;
    if (tcgetattr(fd, &t) == 0) {
      kb_saved_tty = t;
      kb_tty_saved = 1;
      t.c_iflag &= ~(tcflag_t)(BRKINT | ICRNL | INPCK | ISTRIP | IXON);
      t.c_oflag &= ~(tcflag_t)(OPOST);
      t.c_cflag |= (tcflag_t)(CS8);
      t.c_lflag &= ~(tcflag_t)(ECHO | ICANON | IEXTEN | ISIG);
      t.c_cc[VMIN] = 1;
      t.c_cc[VTIME] = 0;
      (void)tcsetattr(fd, TCSANOW, &t);
    }
  } else if (kb_tty_saved) {
    (void)tcsetattr(fd, TCSANOW, &kb_saved_tty);
    kb_tty_saved = 0;
  }
  close(fd);
  return io_done(e, (Term)1);
}

static Term kb_tty_size(Env e, Term *args, IoWork *w) {
  int fd = open("/dev/tty", O_RDWR | O_CLOEXEC);
  uint32_t packed = 0;
  if (fd >= 0) {
    struct winsize ws;
    if (ioctl(fd, TIOCGWINSZ, &ws) == 0 && ws.ws_col > 0 && ws.ws_row > 0) {
      uint32_t c = ws.ws_col;
      uint32_t r = ws.ws_row;
      packed = (c << 16) | (r & 0xffffu);
    }
    close(fd);
  }
  return io_done(e, (Term)packed);
}

static Term kb_signer_rows(Env e, Term *args, IoWork *w) {
  uint64_t pn;
  char *path = io_cstr(e, args[0], &pn);
  if (io_nul(path, pn) || !pn) { free(path); return io_fail(e, EINVAL, NULL); }
  int fd = open(path, O_RDONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC);
  int err = fd < 0 ? errno : 0;
  free(path);
  if (err == ENOENT) return io_done(e, io_str(e, "", 0));
  if (err) return io_fail(e, err, NULL);
  struct stat st;
  if (fstat(fd, &st) || !S_ISREG(st.st_mode) || st.st_uid != geteuid() ||
      st.st_nlink != 1 || (st.st_mode & 0077) || st.st_size > 262144) {
    close(fd);
    return io_fail(e, EACCES, "check allowed_signers owner, mode and size");
  }
  FILE *stream = fdopen(fd, "r");
  if (!stream) { close(fd); return io_fail(e, EIO, NULL); }
  char out[65 * 256 + 1], *line = NULL;
  size_t cap = 0, used = 0;
  ssize_t size;
  while ((size = getline(&line, &cap, stream)) >= 0) {
    if (memchr(line, 0, size)) { err = EINVAL; break; }
    char *p = line + strspn(line, " \t\r\n");
    if (!*p || *p == '#') continue;
    if (used + 65 >= sizeof(out)) { err = E2BIG; break; }
    KbSha256 sha;
    kb_sha256_init(&sha);
    kb_sha256_update(&sha, (const uint8_t *)p, strcspn(p, "\r\n"));
    kb_sha256_final_hex(&sha, out + used);
    used += 64;
    out[used++] = '\n';
  }
  if (ferror(stream)) err = EIO;
  free(line);
  fclose(stream);
  return err ? io_fail(e, err, "cannot read signer list") : io_done(e, io_str(e, out, used));
}

static Term kb_has_signers(Env e, Term *args, IoWork *w) {
  uint64_t pn;
  char *path = io_cstr(e, args[0], &pn);
  int found = 0;
  if (!io_nul(path, pn) && pn > 0) {
    int fd = open(path, O_RDONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC);
    if (fd >= 0) {
      struct stat st;
      if (fstat(fd, &st) == 0 && S_ISREG(st.st_mode) && st.st_size > 0 && st.st_size <= 262144) {
        char buf[4096];
        ssize_t n = read(fd, buf, sizeof(buf) - 1);
        if (n > 0) {
          buf[n] = '\0';
          char *p = buf;
          while (*p) {
            while (*p == ' ' || *p == '\t' || *p == '\r' || *p == '\n') p++;
            if (!*p) break;
            if (*p != '#') { found = 1; break; }
            while (*p && *p != '\n') p++;
          }
        }
      }
      close(fd);
    }
  }
  free(path);
  return io_done(e, (Term)(found ? 1 : 0));
}

static Term kb_stdout_is_tty(Env e, Term *args, IoWork *w) {
  int ok = (isatty(STDOUT_FILENO) == 1 && isatty(STDIN_FILENO) == 1) ? 1 : 0;
  return io_done(e, (Term)ok);
}

static Term kb_sign_output(Env e, Term *args, IoWork *w) {
  struct stat st;
  struct winsize size;
  if (fstat(STDOUT_FILENO, &st) != 0) return io_fail(e, errno, NULL);
  if (S_ISREG(st.st_mode) || S_ISFIFO(st.st_mode)) return io_done(e, (Term)0);
  if (!isatty(STDOUT_FILENO) || ioctl(STDOUT_FILENO, TIOCGWINSZ, &size) < 0 ||
      size.ws_col < 8) return io_fail(e, EINVAL, NULL);
  return io_done(e, (Term)size.ws_col);
}

static Term kb_stdin_is_tty(Env e, Term *args, IoWork *w) {
  int ok = (isatty(STDIN_FILENO) == 1 && isatty(STDERR_FILENO) == 1) ? 1 : 0;
  return io_done(e, (Term)ok);
}

static Term kb_cleanup_sigverify(Env e, Term *args, IoWork *w) {
  uint64_t dn;
  char *dir = io_cstr(e, args[0], &dn);
  if (!io_nul(dir, dn) && dn > 0) {
    int dfd = open(dir, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (dfd >= 0) {
      DIR *d = fdopendir(dfd);
      if (d) {
        struct dirent *de;
        while ((de = readdir(d)) != NULL) {
          if (strncmp(de->d_name, ".sigverify.", 11) == 0) {
            (void)unlinkat(dirfd(d), de->d_name, 0);
          }
        }
        closedir(d);
      } else {
        close(dfd);
      }
    }
  }
  free(dir);
  return io_done(e, (Term)0);
}

static void __attribute__((constructor)) kb_register(void) {
  umask(0077);
  signal(SIGPIPE, SIG_IGN);
#ifdef CID(pid)
  io_eff(CID(pid), kb_pid);
#endif
#ifdef CID(realtime_ms)
  io_eff(CID(realtime_ms), kb_realtime);
#endif
#ifdef CID(size_or_missing)
  io_eff(CID(size_or_missing), kb_size);
#endif
#ifdef CID(lock_fd)
  io_eff(CID(lock_fd), kb_lock);
#endif
#ifdef CID(open_sink)
  io_eff(CID(open_sink), kb_sink);
#endif
#ifdef CID(open_owner_sink)
  io_eff(CID(open_owner_sink), kb_open_owner_sink);
#endif
#ifdef CID(std_file)
  io_eff(CID(std_file), kb_std);
#endif
#ifdef CID(open_context)
  io_eff(CID(open_context), kb_open_context);
#endif
#ifdef CID(read_sig_safe)
  io_eff(CID(read_sig_safe), kb_read_sig_safe);
#endif
#ifdef CID(web_server_active)
  io_eff(CID(web_server_active), kb_web_server_active);
#endif
#ifdef CID(read_issued_nonce)
  io_eff(CID(read_issued_nonce), kb_read_issued_nonce);
#endif
#ifdef CID(inbox_inspect)
  io_eff(CID(inbox_inspect), kb_inbox_inspect);
#endif
#ifdef CID(open_at_offset)
  io_eff(CID(open_at_offset), kb_open_at_offset);
#endif
#ifdef CID(stage_sig)
  io_eff(CID(stage_sig), kb_stage_sig);
#endif
#ifdef CID(verify_ssh_sig_c)
  io_eff(CID(verify_ssh_sig_c), kb_verify_ssh_sig);
#endif
#ifdef CID(verify_manifest_c)
  io_eff(CID(verify_manifest_c), kb_verify_manifest);
#endif
#ifdef CID(notify_user)
  io_eff(CID(notify_user), kb_notify);
#endif
#ifdef CID(unlink_file)
  io_eff(CID(unlink_file), kb_unlink_file);
#endif
#ifdef CID(get_cwd)
  io_eff(CID(get_cwd), kb_getcwd);
#endif
#ifdef CID(tty_raw)
  io_eff(CID(tty_raw), kb_tty_raw);
#endif
#ifdef CID(tty_size_packed)
  io_eff(CID(tty_size_packed), kb_tty_size);
#endif
#ifdef CID(has_signers_c)
  io_eff(CID(has_signers_c), kb_has_signers);
#endif
#ifdef CID(signer_rows)
  io_eff(CID(signer_rows), kb_signer_rows);
#endif
#ifdef CID(stdout_is_tty)
  io_eff(CID(stdout_is_tty), kb_stdout_is_tty);
#endif
#ifdef CID(sign_output)
  io_eff(CID(sign_output), kb_sign_output);
#endif
#ifdef CID(stdin_is_tty)
  io_eff(CID(stdin_is_tty), kb_stdin_is_tty);
#endif
#ifdef CID(cleanup_sigverify)
  io_eff(CID(cleanup_sigverify), kb_cleanup_sigverify);
#endif
}
#endif /* !KB_STANDALONE_SIG_TEST */
