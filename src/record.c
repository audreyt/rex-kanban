/* SPDX-License-Identifier: CC0-1.0 */
// Ledger and inbox are regular files. Decode UTF-8 only after locating the
// physical LF, including when a multibyte scalar crosses a read boundary.
// pread keeps surplus bytes for the next record without shared buffer state.
enum { KB_INBOX_MAX = 1024 * 1024, KB_OVERSIZE = 7001 };

// Only an oversized line advances the saved offset before its terminating LF.
static void kb_discard_tail(IoWork *w, int fd, off_t pos, int first) {
  char buf[8192];
  off_t start = pos;
  for (;;) {
    ssize_t n = pread(fd, buf, sizeof buf, pos);
    if (n < 0 && errno == EINTR) continue;
    if (n < 0) { w->code = errno; return; }
    if (!n) break;
    char *end = memchr(buf, '\n', (size_t)n);
    pos += end ? end + 1 - buf : n;
    if (end) break;
  }
  if (lseek(fd, pos, SEEK_SET) < 0) { w->code = errno; return; }
  w->code = first ? KB_OVERSIZE : 0;
  w->size = pos != start ? 1 : 0;
  ((char *)w->data)[0] = '\n';
}

static void kb_read_line(IoWork *w, int incoming) {
  int fd = (int)w->hand;
  off_t start = lseek(fd, 0, SEEK_CUR);
  if (start < 0) { w->code = errno; return; }
  size_t cap = 1024, used = 0;
  char *data = malloc(cap);
  if (!data) { w->code = ENOMEM; return; }
  w->code = 0;
  if (incoming && start > 0) {
    char prev;
    ssize_t n;
    do { n = pread(fd, &prev, 1, start - 1); } while (n < 0 && errno == EINTR);
    if (n != 1) { w->code = n < 0 ? errno : EIO; free(data); return; }
    if (prev != '\n') {
      w->data = data;
      kb_discard_tail(w, fd, start, 0);
      return;
    }
  }
  for (;;) {
    if (cap == used) {
      if (cap > SIZE_MAX / 2) { w->code = EOVERFLOW; break; }
      cap *= 2;
      if (incoming && cap > KB_INBOX_MAX) cap = KB_INBOX_MAX + 1;
      char *more = realloc(data, cap);
      if (!more) { w->code = ENOMEM; break; }
      data = more;
    }
    size_t room = cap - used;
    ssize_t n = pread(fd, data + used, room > 65536 ? 65536 : room, start + (off_t)used);
    if (n < 0 && errno == EINTR) continue;
    if (n < 0) { w->code = errno; break; }
    if (!n) break;
    char *lf = memchr(data + used, '\n', (size_t)n);
    used = lf ? (size_t)(lf + 1 - data) : used + (size_t)n;
    if (lf) break;
    if (incoming && used > KB_INBOX_MAX) {
      w->data = data;
      kb_discard_tail(w, fd, start + (off_t)used, 1);
      return;
    }
  }
  if (!w->code && lseek(fd, start + (off_t)used, SEEK_SET) < 0) w->code = errno;
  w->size = used;
  w->data = data;
}

static void kb_record_call(IoWork *w) { kb_read_line(w, 0); }
static void kb_incoming_call(IoWork *w) { kb_read_line(w, 1); }

static Term kb_record_pack(Env e, IoWork *w) {
  Term result = w->code ? io_fail(e, w->code, NULL) : io_done(e, io_str(e, w->data, w->size));
  free(w->data);
  return io_tup(e, io_hand(w->hand), result);
}

static Term kb_read_record(Env e, Term *args, IoWork *w) {
  w->hand = (intptr_t)io_hand_v(args[0]);
  w->data = NULL;
  io_sync();
  return io_work(w, kb_record_call, kb_record_pack);
}

static Term kb_incoming_pack(Env e, IoWork *w) {
  if (w->code == KB_OVERSIZE) {
    free(w->data);
    return io_tup(e, io_hand(w->hand), io_fail(e, KB_OVERSIZE, "oversize"));
  }
  if (!w->code && w->size && ((char *)w->data)[w->size - 1] == '\n') {
    u64 size;
    char *out = io_cstr(e, io_str(e, w->data, w->size), &size);
    if (!out || size != w->size || memchr(out, 0, size) || memcmp(out, w->data, size)) {
      ((char *)w->data)[0] = '\n';
      w->size = 1;
    }
    free(out);
  }
  return kb_record_pack(e, w);
}

static Term kb_read_incoming(Env e, Term *args, IoWork *w) {
  w->hand = (intptr_t)io_hand_v(args[0]);
  w->data = NULL;
  io_sync();
  return io_work(w, kb_incoming_call, kb_incoming_pack);
}

static Term kb_read_position(Env e, Term *args, IoWork *w) {
  int fd = (int)io_hand_v(args[0]);
  off_t end = lseek(fd, 0, SEEK_CUR);
  Term result = end < 0 ? io_fail(e, errno, NULL) : io_done(e, (Term)end);
  return io_tup(e, args[0], result);
}

static void __attribute__((constructor)) kb_record_register(void) {
#ifdef CID(read_record)
  io_eff(CID(read_record), kb_read_record);
#endif
#ifdef CID(read_incoming)
  io_eff(CID(read_incoming), kb_read_incoming);
#endif
#ifdef CID(read_position)
  io_eff(CID(read_position), kb_read_position);
#endif
}
