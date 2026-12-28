/* SPDX-License-Identifier: CC0-1.0 */
#include <errno.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

static int rk_path_safe_dir(const char *dir, uid_t me) {
  struct stat st;
  if (!dir || dir[0] != '/') return 0;
  if (stat(dir, &st) != 0 || !S_ISDIR(st.st_mode)) return 0;
  if (st.st_uid != 0 && st.st_uid != me) return 0;
  if ((st.st_mode & 0022) != 0) return 0;
  return 1;
}

static int rk_path_safe_exe(const char *file, uid_t me) {
  struct stat st;
  if (!file || file[0] != '/') return 0;
  if (stat(file, &st) != 0 || !S_ISREG(st.st_mode)) return 0;
  if (st.st_uid != 0 && st.st_uid != me) return 0;
  if ((st.st_mode & 0022) != 0) return 0;
  return access(file, X_OK) == 0;
}

static int rk_forbid_foreign_cfg(const char *dir) {
  static const char *const bad[] = {
    "bunfig.toml", ".bunfig.toml", "package.json", "tsconfig.json",
    "jsconfig.json", "node_modules", ".env", ".env.local",
    ".env.development", ".env.production", NULL
  };
  char p[4096];
  struct stat st;
  for (int i = 0; bad[i]; i++) {
    int n = snprintf(p, sizeof(p), "%s/%s", dir, bad[i]);
    if (n <= 0 || (size_t)n >= sizeof(p)) return -1;
    if (lstat(p, &st) == 0 || errno != ENOENT) {
      fprintf(stderr, "kanban web: refusing unexpected file in evidence directory: %s\n", bad[i]);
      return -1;
    }
  }
  return 0;
}

static int rk_check_private_dir(const char *dir, uid_t me) {
  struct stat st;
  if (lstat(dir, &st) != 0) return -1;
  if (S_ISLNK(st.st_mode) || !S_ISDIR(st.st_mode)) return -1;
  if (st.st_uid != me || (st.st_mode & 0077) != 0) return -1;
  return 0;
}

static int rk_sanitize_path_and_find_bun(char *clean_path, size_t clean_cap, char *bun_out, size_t bun_cap) {
  uid_t me = geteuid();
  const char *orig = getenv("PATH");
  const char *defaults = "/usr/local/bin:/usr/bin:/bin";
  char combined[8192];
  const char *home = getenv("HOME");
  int cn = 0;
  if (orig && orig[0]) {
    cn = snprintf(combined, sizeof(combined), "%s:%s", orig, defaults);
  } else if (home && home[0] == '/') {
    cn = snprintf(combined, sizeof(combined), "%s/.bun/bin:%s/.local/bin:%s", home, home, defaults);
  } else {
    cn = snprintf(combined, sizeof(combined), "%s", defaults);
  }
  if (cn <= 0 || (size_t)cn >= sizeof(combined)) return -1;

  clean_path[0] = '\0';
  bun_out[0] = '\0';
  char *p = combined;
  while (p && *p) {
    char *sep = strchr(p, ':');
    if (sep) *sep = '\0';
    if (rk_path_safe_dir(p, me)) {
      if (!bun_out[0]) {
        char cand[4096];
        int bn = snprintf(cand, sizeof(cand), "%s/bun", p);
        if (bn > 0 && (size_t)bn < sizeof(cand) && rk_path_safe_exe(cand, me)) {
          if ((size_t)bn < bun_cap) {
            memcpy(bun_out, cand, (size_t)bn + 1);
          }
        }
      }
    }
    p = sep ? sep + 1 : NULL;
  }
  snprintf(clean_path, clean_cap, "/usr/bin:/bin");
  return bun_out[0] ? 0 : -1;
}

static void rk_push_env(char **envp, int *idx, int cap, const char *name, const char *val) {
  if (!val || *idx + 1 >= cap) return;
  size_t nl = strlen(name), vl = strlen(val);
  char *entry = (char *)malloc(nl + 1 + vl + 1);
  if (!entry) exit(1);
  memcpy(entry, name, nl);
  entry[nl] = '=';
  memcpy(entry + nl + 1, val, vl + 1);
  envp[(*idx)++] = entry;
}

static Term rex_board_web(Env e, Term *args, IoWork *w) {
  uint64_t a, b, c, d, p, f;
  char *ev_dir = io_cstr(e, args[0], &a);
  char *data = io_cstr(e, args[1], &b);
  char *signers = io_cstr(e, args[2], &c);
  char *sub = io_cstr(e, args[3], &d);
  char *port = io_cstr(e, args[4], &p);
  char *pflag = io_cstr(e, args[5], &f);
  if (io_nul(ev_dir, a) || io_nul(data, b) || io_nul(signers, c) ||
      io_nul(sub, d) || io_nul(port, p) || io_nul(pflag, f)) exit(2);

  uid_t me = geteuid();
  char web_dir[4096], script_path[4096], cfg_path[4096];
  int n1 = snprintf(web_dir, sizeof(web_dir), "%s/web", ev_dir);
  int n2 = snprintf(script_path, sizeof(script_path), "%s/web/server.mjs", ev_dir);
  int n3 = snprintf(cfg_path, sizeof(cfg_path), "%s/web/empty.bunfig.toml", ev_dir);
  if (n1 <= 0 || (size_t)n1 >= sizeof(web_dir) ||
      n2 <= 0 || (size_t)n2 >= sizeof(script_path) ||
      n3 <= 0 || (size_t)n3 >= sizeof(cfg_path)) exit(2);

  if (rk_check_private_dir(ev_dir, me) != 0 || rk_check_private_dir(web_dir, me) != 0) {
    fputs("kanban web: evidence directory is missing or has insecure permissions; run sh install.sh\n", stderr);
    exit(1);
  }
  if (access(script_path, R_OK) != 0 || access(cfg_path, R_OK) != 0) {
    fputs("kanban web: web files not installed; run sh install.sh\n", stderr);
    exit(1);
  }
  if (rk_forbid_foreign_cfg(ev_dir) != 0 || rk_forbid_foreign_cfg(web_dir) != 0) {
    exit(1);
  }

  char abs_data[4096], abs_signers[4096];
  if (data[0] != '/') {
    char cwd[4096];
    if (!getcwd(cwd, sizeof(cwd))) exit(1);
    int dn = snprintf(abs_data, sizeof(abs_data), "%s/%s", cwd, data);
    if (dn <= 0 || (size_t)dn >= sizeof(abs_data)) exit(2);
  } else {
    if (strlen(data) >= sizeof(abs_data)) exit(2);
    strcpy(abs_data, data);
  }
  if (signers[0] != '/') {
    char cwd[4096];
    if (!getcwd(cwd, sizeof(cwd))) exit(1);
    int sn = snprintf(abs_signers, sizeof(abs_signers), "%s/%s", cwd, signers);
    if (sn <= 0 || (size_t)sn >= sizeof(abs_signers)) exit(2);
  } else {
    if (strlen(signers) >= sizeof(abs_signers)) exit(2);
    strcpy(abs_signers, signers);
  }

  char clean_path[8192], bun_path[4096];
  if (rk_sanitize_path_and_find_bun(clean_path, sizeof(clean_path), bun_path, sizeof(bun_path)) != 0) {
    fputs("kanban web: install Bun in a non-writable directory on PATH; the terminal still works\n", stderr);
    exit(1);
  }

  if (chdir(ev_dir) != 0) {
    fputs("kanban web: failed to chdir into evidence directory\n", stderr);
    exit(1);
  }
  umask(0077);

  char *envp[24];
  int ei = 0;
  rk_push_env(envp, &ei, 24, "PATH", clean_path);
  static const char *const allow[] = {
    "HOME", "USER", "LOGNAME", "LANG", "LC_ALL", "LC_CTYPE", "TZ", "TERM",
    "KANBAN_HOLD_MS", NULL
  };
  for (int i = 0; allow[i]; i++) {
    const char *v = getenv(allow[i]);
    if (v) rk_push_env(envp, &ei, 24, allow[i], v);
  }
  envp[ei] = NULL;

  char cfg_flag[4128];
  snprintf(cfg_flag, sizeof(cfg_flag), "--config=%s", cfg_path);
  char *argv[14];
  int n = 0;
  argv[n++] = bun_path;
  argv[n++] = "--no-env-file";
  argv[n++] = cfg_flag;
  argv[n++] = script_path;
  argv[n++] = abs_data;
  argv[n++] = abs_signers;
  if (sub[0]) argv[n++] = sub;
  if (port[0]) {
    argv[n++] = "--port";
    argv[n++] = port;
  }
  if (pflag[0]) argv[n++] = pflag;
  argv[n] = NULL;

  execve(bun_path, argv, envp);
  fputs("kanban web: install Bun or add it to PATH; the terminal still works\n", stderr);
  exit(1);
}

static void __attribute__((constructor)) register_rex_web(void) {
#ifdef CID(web_start)
  io_eff(CID(web_start), rex_board_web);
#endif
}
