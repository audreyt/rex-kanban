/* SPDX-License-Identifier: CC0-1.0 */
#include <errno.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

static int kb_member(const char *dir, const char *name, const struct stat *root,
                     mode_t shared, int required, int directory) {
  char path[4096];
  int n = snprintf(path, sizeof(path), "%s/%s", dir, name);
  if (n < 0 || (size_t)n >= sizeof(path)) return 0;
  struct stat st;
  if (lstat(path, &st)) return errno == ENOENT && !required;
  if (st.st_uid != root->st_uid) return 0;
  if (directory) return S_ISDIR(st.st_mode) && (st.st_mode & 0777) == 0700;
  if (!S_ISREG(st.st_mode) || st.st_nlink != 1) return 0;
  mode_t bits = st.st_mode & 0777;
  return (!required && bits == 0600) ||
         (shared && bits == shared && st.st_gid == root->st_gid);
}

static int kb_board_flags(char *dir, const char *keys, int access_kind) {
  struct stat root, st;
  size_t len = strlen(dir);
  while (len > 1 && dir[len - 1] == '/') dir[--len] = '\0';
  if (!len || lstat(dir, &root) || !S_ISDIR(root.st_mode)) return 0;
  mode_t mode = root.st_mode & 0777;
  int group = mode == 0710 || mode == 0750;
  int owner = root.st_uid == geteuid();
  if (!owner && !(access_kind && group)) return 0;
  if (mode != 0700 && !group) return 0;
  if (!kb_member(dir, "inbox", &root, group ? 0620 : 0, group, 0) ||
      !kb_member(dir, "ledger", &root, group ? 0640 : 0, !owner && access_kind == 2, 0)) return 0;
  if (owner) {
    if (!kb_member(dir, "web", &root, 0, 0, 1) ||
        !kb_member(dir, "web/owner-inbox", &root, 0, 0, 0) ||
        !kb_member(dir, "web.json", &root, 0, 0, 0) ||
        !kb_member(dir, "sigs", &root, 0, 0, 1)) return 0;
    if (lstat(keys, &st)) {
      if (errno != ENOENT) return 0;
    } else if (!S_ISREG(st.st_mode) || st.st_uid != root.st_uid || st.st_nlink != 1 ||
               (st.st_mode & 0077)) return 0;
  }
  return 1 | (mode & 0022);
}

#ifndef KB_BOARD_CASES
static Term kb_board_access(Env e, Term *args, IoWork *w) {
  uint64_t n, k;
  char *dir = io_cstr(e, args[0], &n), *keys = io_cstr(e, args[1], &k);
  int flags = io_nul(dir, n) || io_nul(keys, k) ? 0 : kb_board_flags(dir, keys, (int)args[2]);
  free(dir);
  free(keys);
  return (Term)flags;
}

static void __attribute__((constructor)) kb_board_register(void) {
  io_eff(CID(board_access), kb_board_access);
}
#endif
