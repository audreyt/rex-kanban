/* SPDX-License-Identifier: CC0-1.0 */
#include <sys/file.h>
#include <sys/stat.h>
#include <time.h>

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
  int err = io_nul(path, len) ? EINVAL : stat(path, &st) < 0 ? errno : 0;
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
    } else if (errno != ENOENT) err = errno;
  }
  if (!err && (file.st_mode & 0777) != 0600 && fchmod(fd, 0600) < 0) err = errno;
  free(path);
  free(other);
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

static void __attribute__((constructor)) kb_register(void) {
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
#ifdef CID(std_file)
  io_eff(CID(std_file), kb_std);
#endif
}
