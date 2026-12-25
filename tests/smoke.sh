#!/usr/bin/env bash
# Installer / updater smoke test. Runs entirely inside a throwaway HOME,
# PREFIX and XDG_DATA_HOME, so the real machine is never touched.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
SB=$(mktemp -d "${TMPDIR:-/tmp}/upopencode-smoke.XXXXXX")
trap 'rm -rf "$SB"' EXIT

export HOME="$SB/home"
export PREFIX="$HOME/.local"
export XDG_DATA_HOME="$SB/data"
export XDG_CONFIG_HOME="$SB/config"
export NO_COLOR=1
mkdir -p "$HOME" "$PREFIX/bin" "$XDG_DATA_HOME/opencode2" "$XDG_CONFIG_HOME/opencode"

BIN="$PREFIX/bin"
OC_DIR="$XDG_DATA_HOME/opencode2"
FAIL=0

say()  { printf '\n== %s\n' "$*"; }
ok()   { printf '   ok: %s\n' "$*"; }
bad()  { printf '   FAIL: %s\n' "$*"; FAIL=1; }
has()  { [ -e "$1" ] || [ -L "$1" ]; }
assert_file()   { has "$1" && ok "$1 exists" || bad "$1 missing"; }
assert_gone()   { if has "$1"; then bad "$1 still exists"; else ok "$1 removed"; fi; }
assert_contains() { case "$1" in *"$2"*) ok "output contains: $2" ;; *) bad "output lacks: $2" ;; esac; }
assert_link()   { [ "$(readlink -f "$1" 2>/dev/null)" = "$(readlink -f "$2" 2>/dev/null)" ] \
                    && ok "$1 → $(basename "$2")" || bad "$1 does not point to $2"; }

# ---------- fake OpenCode v2 install (as uninstall input) ----------
cat > "$OC_DIR/opencode" <<'EOF'
#!/usr/bin/env bash
[ "${1:-}" = "--version" ] && { echo "2.2.5"; exit 0; }
echo "fake opencode"
EOF
sed -i "1s|^#!.*|#!$BASH|" "$OC_DIR/opencode"
chmod 755 "$OC_DIR/opencode"
printf '2.2.5\n' > "$OC_DIR/VERSION"
: > "$OC_DIR/opencode.real"
echo '{"$schema":"test"}' > "$XDG_CONFIG_HOME/opencode/opencode.jsonc"
ln -s /bin/true "$BIN/opencode-v1"          # foreign v1, must survive

# ---------- install both builds ----------
say "install.sh --both: upopencode = ru, upopencode-en = en"
UPOPENCODE_SRC="$ROOT" bash "$ROOT/install.sh" --prefix "$PREFIX" --both >"$SB/install.log"
cat "$SB/install.log"
assert_file "$BIN/upopencode"
assert_file "$BIN/upopencode-en"
assert_file "$BIN/upoc"
assert_file "$BIN/upoc-en"
assert_link "$BIN/upoc" "$BIN/upopencode"
assert_link "$BIN/upoc-en" "$BIN/upopencode-en"
[ -x "$BIN/upopencode" ] && ok "upopencode is executable" || bad "upopencode not executable"

# ---------- version / help ----------
say "--version and --help"
v=$("$BIN/upopencode" --version)
assert_contains "$v" "upopencode 1.5.4"
v=$("$BIN/upopencode-en" --version)
assert_contains "$v" "upopencode-en 1.5.4"
h=$("$BIN/upopencode" --help)
assert_contains "$h" "Использование:"
assert_contains "$h" "--self-update"
assert_contains "$h" "--uninstall-opencode"
h=$("$BIN/upopencode-en" --help)
assert_contains "$h" "Usage:"

# ---------- short command that launches OpenCode ----------
say "--alias set/show/remove"
"$BIN/upopencode" --alias set smoketest >"$SB/alias.log"
cat "$SB/alias.log"
if [ -L "$BIN/smoketest" ]; then ok "alias symlink created"; else bad "alias symlink missing"; fi
"$BIN/upopencode" --alias show >"$SB/show.log"
cat "$SB/show.log"
assert_contains "$(cat "$SB/show.log")" "smoketest"
"$BIN/upopencode" --alias remove smoketest >"$SB/rm.log"
assert_gone "$BIN/smoketest"

# ---------- uninstall: updater only, OpenCode stays ----------
say "--uninstall --yes (removes upopencode, keeps OpenCode)"
ln -s "$OC_DIR/opencode" "$BIN/opencode"
ln -s "$OC_DIR/opencode" "$BIN/opencode2"
ln -s "$OC_DIR/opencode" "$BIN/smokealias"
"$BIN/upopencode" --uninstall --yes >"$SB/uninstall.log"
cat "$SB/uninstall.log"
assert_gone "$BIN/upopencode"
assert_gone "$BIN/upopencode-en"
assert_gone "$BIN/upoc"
assert_gone "$BIN/upoc-en"
assert_gone "$BIN/smokealias"                            # alias belongs to upopencode
assert_file "$OC_DIR/opencode"                           # OpenCode kept
assert_file "$BIN/opencode"                              # its launcher links kept
assert_file "$BIN/opencode2"
assert_file "$BIN/opencode-v1"                           # foreign v1 kept
assert_file "$XDG_CONFIG_HOME/opencode/opencode.jsonc"   # user config kept

# ---------- reinstall, then remove OpenCode only ----------
say "reinstall + --uninstall-opencode --yes"
UPOPENCODE_SRC="$ROOT" bash "$ROOT/install.sh" --prefix "$PREFIX" --both >"$SB/reinstall.log"
"$BIN/upopencode" --alias set smokealias >/dev/null
"$BIN/upopencode" --uninstall-opencode --yes >"$SB/uninstall-oc.log"
cat "$SB/uninstall-oc.log"
assert_gone "$OC_DIR"
assert_gone "$BIN/opencode"
assert_gone "$BIN/opencode2"
assert_gone "$BIN/smokealias"
assert_file "$BIN/upopencode"                            # updater stays
assert_file "$BIN/upopencode-en"
assert_file "$BIN/upoc"
assert_file "$BIN/upoc-en"
assert_file "$BIN/opencode-v1"                           # foreign v1 kept
assert_file "$XDG_CONFIG_HOME/opencode/opencode.jsonc"   # user config kept

# ---------- single language: one command, one alias ----------
for lang in ru en; do
  D="$SB/one-$lang"
  mkdir -p "$D/home" "$D/prefix"
  say "install.sh --$lang (single language)"
  HOME="$D/home" PREFIX="$D/prefix" UPOPENCODE_SRC="$ROOT" \
    bash "$ROOT/install.sh" --prefix "$D/prefix" "--$lang" >"$D/install.log"
  cat "$D/install.log"
  assert_file "$D/prefix/bin/upopencode"
  assert_file "$D/prefix/bin/upoc"
  assert_gone "$D/prefix/bin/upopencode-en"
  assert_gone "$D/prefix/bin/upoc-en"
  assert_link "$D/prefix/bin/upoc" "$D/prefix/bin/upopencode"
  h=$(HOME="$D/home" PREFIX="$D/prefix" "$D/prefix/bin/upopencode" --help)
  if [ "$lang" = "ru" ]; then
    assert_contains "$h" "Использование:"
  else
    assert_contains "$h" "Usage:"
  fi
done

# ---------- explicit --prefix creates a missing directory ----------
say "install.sh --prefix <missing dir>"
D="$SB/new-prefix"
mkdir -p "$D/home"
HOME="$D/home" PREFIX="$SB/unrelated-prefix" UPOPENCODE_SRC="$ROOT" \
  bash "$ROOT/install.sh" --prefix "$D/prefix" --en >"$D/install.log"
cat "$D/install.log"
assert_file "$D/prefix/bin/upopencode"
assert_link "$D/prefix/bin/upoc" "$D/prefix/bin/upopencode"

# ---------- installed script manages its own custom bin dir ----------
say "installed script keeps its own custom bin dir"
mkdir -p "$D/data/opencode2" "$SB/otherprefix/bin"
cat > "$D/data/opencode2/opencode" <<'EOF'
#!/usr/bin/env bash
echo "opencode v2.2.5"
EOF
sed -i "1s|^#!.*|#!$BASH|" "$D/data/opencode2/opencode"
chmod 755 "$D/data/opencode2/opencode"
XDG_DATA_HOME="$D/data" HOME="$D/home" PREFIX="$SB/otherprefix" \
  "$D/prefix/bin/upopencode" --alias set customalias >"$D/alias.log"
cat "$D/alias.log"
assert_link "$D/prefix/bin/customalias" "$D/data/opencode2/opencode"
assert_gone "$SB/otherprefix/bin/customalias"

# ---------- full fake release flow: repair, atomic install, API fallback ----------
say "fake release: broken install is repaired and commands work"
D="$SB/fakeflow"
mkdir -p "$D/home" "$D/prefix/glibc/lib" "$D/data/opencode2" "$D/tmp" \
         "$D/fakebin" "$D/fixture"
: > "$D/prefix/glibc/lib/ld-linux-aarch64.so.1"
: > "$D/prefix/glibc/lib/ld-linux-x86-64.so.2"
chmod 755 "$D/prefix/glibc/lib/ld-linux-aarch64.so.1" \
          "$D/prefix/glibc/lib/ld-linux-x86-64.so.2"
cat > "$D/fakebin/patchelf" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
cat > "$D/fixture/opencode" <<'EOF'
#!/usr/bin/env bash
if [ "${1:-}" = "--version" ]; then echo "opencode v9.9.9"; exit 0; fi
echo "fake opencode"
EOF
sed -i "1s|^#!.*|#!$BASH|" "$D/fakebin/patchelf" "$D/fixture/opencode"
chmod 755 "$D/fakebin/patchelf" "$D/fixture/opencode"
case "$(uname -m)" in
  aarch64|arm64) SMOKE_ARCH=arm64 ;;
  x86_64|amd64)  SMOKE_ARCH=x64 ;;
  *)             SMOKE_ARCH=arm64 ;;
esac
SMOKE_ASSET="opencode-linux-${SMOKE_ARCH}.tar.gz"
tar -czf "$D/$SMOKE_ASSET" -C "$D/fixture" opencode
SMOKE_SHA=$(sha256sum "$D/$SMOKE_ASSET" | awk '{print $1}')
cat > "$D/fakebin/curl" <<'EOF'
#!/usr/bin/env bash
head=0; out=""; url=""
while [ $# -gt 0 ]; do
  case "$1" in
    -o) out="$2"; shift 2 ;;
    --connect-timeout|--max-time|--retry|--retry-delay) shift 2 ;;
    -*I*) head=1; shift ;;
    -*) shift ;;
    *) url="$1"; shift ;;
  esac
done
fixture="${FAKE_FIXTURE:?}"
asset="${FAKE_ASSET_NAME:?}"
sha="${FAKE_SHA:?}"
case "$url" in
  *dist-tags)
    [ "${FAKE_FAIL_NPM:-0}" = 1 ] && exit 22
    printf '{"latest":"9.9.9"}' ;;
  *releases.atom) exit 22 ;;
  *releases/tags/v9.9.9*)
    printf '{\n  "tag_name": "v9.9.9",\n  "published_at": "2026-01-02T03:04:05Z"\n}\n' ;;
  *per_page=30*)
    printf '{\n  "items": [\n    { "tag_name": "v9.9.9" },\n    { "tag_name": "v9.9.8" }\n  ]\n}\n' ;;
  *"$asset")
    if [ "$head" = 1 ]; then
      printf 'HTTP/2 200\r\ncontent-length: %s\r\n\r\n' "$(stat -c%s "$fixture")"
    elif [ -n "$out" ]; then cp "$fixture" "$out"
    else cat "$fixture"; fi ;;
  *SHA256SUMS)
    if [ -n "$out" ]; then printf '%s  %s\n' "$sha" "$asset" > "$out"
    else printf '%s  %s\n' "$sha" "$asset"; fi ;;
  *) exit 22 ;;
esac
EOF
sed -i "1s|^#!.*|#!$BASH|" "$D/fakebin/curl"
chmod 755 "$D/fakebin/curl"
HOME="$D/home" PREFIX="$D/prefix" UPOPENCODE_SRC="$ROOT" \
  bash "$ROOT/install.sh" --prefix "$D/prefix" --en >"$D/install.log"
: > "$D/data/opencode2/opencode.real"
printf '2.0.0\n' > "$D/data/opencode2/VERSION"
fake_env=(HOME="$D/home" PREFIX="$D/prefix" XDG_DATA_HOME="$D/data" TMPDIR="$D/tmp"
  NO_COLOR=1 PATH="$D/fakebin:$PATH"
  FAKE_FIXTURE="$D/$SMOKE_ASSET" FAKE_ASSET_NAME="$SMOKE_ASSET" FAKE_SHA="$SMOKE_SHA")
if ! env "${fake_env[@]}" "$D/prefix/bin/upopencode" --yes --no-backup >"$D/run.log" 2>&1; then
  cat "$D/run.log"
  bad "fake install exited with an error"
fi
cat "$D/run.log"
assert_contains "$(cat "$D/run.log")" "installation is broken"
assert_contains "$(cat "$D/run.log")" "9.9.9"
[ "$(cat "$D/data/opencode2/VERSION")" = "9.9.9" ] && ok "VERSION updated to 9.9.9" || bad "VERSION not updated"
assert_file "$D/data/opencode2/opencode.real"
assert_file "$D/prefix/bin/opencode"
assert_file "$D/prefix/bin/opencode2"
assert_link "$D/prefix/bin/opencode2" "$D/data/opencode2/opencode"
assert_gone "$D/data/opencode2/.rollback"
v=$("$D/prefix/bin/opencode2" --version)
assert_contains "$v" "9.9.9"

say "--check sees a stale VERSION file as a broken install"
printf '1.0.0\n' > "$D/data/opencode2/VERSION"
env "${fake_env[@]}" "$D/prefix/bin/upopencode" --check >"$D/check-broken.log" 2>&1
cat "$D/check-broken.log"
assert_contains "$(cat "$D/check-broken.log")" "Installation is broken"
printf '9.9.9\n' > "$D/data/opencode2/VERSION"

say "--check falls back to the pretty-printed GitHub API JSON"
if ! env "${fake_env[@]}" FAKE_FAIL_NPM=1 "$D/prefix/bin/upopencode" --check >"$D/check-api.log" 2>&1; then
  cat "$D/check-api.log"
  bad "--check exited with an error"
fi
cat "$D/check-api.log"
assert_contains "$(cat "$D/check-api.log")" "Latest version installed: v9.9.9"

[ "$FAIL" = 0 ] && { printf '\nALL SMOKE TESTS PASSED\n'; exit 0; }
printf '\nSMOKE TESTS FAILED\n'
exit 1
