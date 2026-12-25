# upopencode 1.5.4

### Fixed
- The updater now installs the missing Termux automatic-builds GPG key
  (`5A897D96E57CF20C`) into `trusted.gpg.d` before `pkg update`. Old mirrors
  such as `termux.net` ship an outdated `termux-keyring`, which caused
  `NO_PUBKEY` / `repository is not signed` errors for the glibc repository.

# upopencode 1.5.3

### Fixed
- A Termux mirror without `glibc-repo` (for example `termux.net`) no longer
  blocks the install: when the package is unavailable, the updater creates
  `/etc/apt/sources.list.d/glibc.list` itself, updates `apt`, and installs
  `glibc` and `patchelf` from the official glibc repository.

# upopencode 1.5.2

### Fixed
- Clean Termux/Linux installs: `install.sh` now creates an explicit `--prefix`
  directory, detects Termux without relying on glibc being present, and no
  longer deletes an existing install before the new files are downloaded.
- Temp directories fall back to the first writable location when `TMPDIR` is
  unset or stale, and `/tmp` is absent on Termux.
- Missing packages are installed non-interactively with `pkg`; on Termux
  `glibc-repo` is added, `apt` is updated, and the glibc repository falls back
  from the Cloudflare host to the direct mirror if needed.
- Half-broken installs (missing/stale launcher or `VERSION`) are detected and
  repaired by `--check` and by the updater.
- New binary, `VERSION` and self-update are staged and replaced atomically;
  failures roll back the previous binary. `opencode`/`opencode2` are verified
  after the swap, without touching a foreign `oc` command.
- GitHub API/atom parsing handles pretty-printed JSON and arbitrary release
  versions; downloads and size checks retry over IPv4.
- Disk preflight uses the actual old binary size and separate free-space
  ceilings for temp and data directories; README estimates are updated.

# upopencode 1.5.1

### Added
- Interactive language picker in the one-command installer: arrow keys, `1`/`2`/`3`
  or a tap. `--en`, `--ru` and `--both` skip it.
- Smart install layout: with both builds, `upopencode`/`upoc` is Russian and
  `upopencode-en`/`upoc-en` is English. A single language always gets one
  command (`upopencode`) and one short name (`upoc`).

### Fixed
- Self-update now follows the installed build's language instead of its file
  name, so a Russian `upopencode` updates from `upopencode-ru` and an English
  `upopencode-en` from `upopencode`.
- Uninstall removes every installed build name (`upopencode`, `upopencode-en`,
  `upoc`, `upoc-en`) without touching OpenCode or user data.

# upopencode 1.5.0

First public release.

### Added
- Interactive updater for **OpenCode v2** on Termux (glibc build) and Linux.
- Three modes detected automatically: fresh install, broken install (repair), and
  legacy **v1 → v2** migration (the old binary is kept as `opencode-v1`).
- Arrow-key / mouse-tap menus with a responsive boxed UI and a single-line
  progress bar that adapts to the terminal width.
- Version lookup through three independent sources: npm dist-tags, the GitHub
  releases atom feed, and the GitHub API (with retries and a time budget).
- SHA-256 verification, `patchelf` interpreter fix, atomic replace and
  automatic rollback if the new binary refuses to start.
- Disk-space preflight with a `--clean` helper; the downloaded archive is
  deleted right after extraction to keep the peak footprint low.
- Optional backup of the previous binary (`--backup` / `--no-backup`).
- `--check`, `--dry-run`, `--yes`, `--force`, `--restart`, `--no-color`.
- Short launcher names: `upoc` (English) and `upoc-ru` (Russian), managed with
  `--alias set|show|remove NAME`.
- `--self-update` — update the updater itself from GitHub.
- `--uninstall` — remove upopencode itself (short names and aliases) while
  keeping OpenCode, user data and config.
- `--uninstall-opencode` — remove OpenCode v2 and its launcher while keeping
  upopencode, user data and config.
- English (`upopencode`) and Russian (`upopencode-ru`) builds generated from a
  single source of truth.
- One-command installer with `--en`, `--ru`, `--both`, `--prefix`, `--ref`.
