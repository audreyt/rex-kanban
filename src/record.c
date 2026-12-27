/* SPDX-License-Identifier: CC0-1.0 */
// Ledger and inbox are regular files. Decode UTF-8 only after locating the
// physical LF, including when a multibyte scalar crosses a read boundary.
// pread keeps surplus bytes for the next record without shared buffer state.
static void kb_record_call(IoWork *w) {
  int fd = (int)w->hand;
  off_t start = lseek(fd, 0, SEEK_CUR);
  if (start < 0) { w->code = errno; return; }
  size_t cap = 1024, used = 0;
  char *data = malloc(cap);
  if (!data) { w->code = ENOMEM; return; }
  w->code = 0;
  for (;;) {
    if (cap == used) {
      if (cap > SIZE_MAX / 2) { w->code = EOVERFLOW; break; }
      cap *= 2;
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
  }
  if (!w->code && lseek(fd, start + (off_t)used, SEEK_SET) < 0) w->code = errno;
  w->size = used;
  w->data = data;
}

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
#ifdef CID(read_position)
  io_eff(CID(read_position), kb_read_position);
#endif
}
