# Shared bats helpers. Source with `load helper` from a .bats file.
#
# Provides a hermetic environment: fakes on PATH, an isolated temp prefix, and
# HOME redirected so no test touches the real system.

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT

wv_setup_env() {
  WV_TMP="$(mktemp -d)"
  export WV_TMP
  # Fakes shadow real tools; keep the real ones reachable for e.g. mktemp/grep.
  export PATH="$REPO_ROOT/test/fakes:$PATH"
  # Isolate everything under the temp dir.
  export HOME="$WV_TMP/home"
  mkdir -p "$HOME"
  export WINE_VARA_PREFIX="$WV_TMP/prefix"
  export WV_FAKE_ARCH="x86_64"
  # Record file for fakes to append their invocations to (assertable).
  export WV_FAKE_LOG="$WV_TMP/fake.log"
  : >"$WV_FAKE_LOG"
}

wv_teardown_env() {
  [ -n "$WV_TMP" ] && rm -rf "$WV_TMP"
}

# Populate a prefix so a given checkpoint's detector passes.
# Usage: wv_fixture deps prefix vara vb6 ocx autostart
wv_fixture() {
  local p="$WINE_VARA_PREFIX"
  for what in "$@"; do
    case "$what" in
      prefix) mkdir -p "$p/drive_c/windows/syswow64"; : >"$p/system.reg" ;;
      vara)   mkdir -p "$p/drive_c/VARA HF"; : >"$p/drive_c/VARA HF/VARA.exe" ;;
      vb6)    mkdir -p "$p/drive_c/windows/syswow64"; : >"$p/drive_c/windows/syswow64/msvbvm60.dll" ;;
      ocx)    mkdir -p "$p"; printf '[Software\\\\Classes\\\\CLSID]\nMSWINSCK.OCX registered\nMSSTDFMT.DLL registered\n' >"$p/system.reg" ;;
      autostart) mkdir -p "$HOME/.config/systemd/user"; : >"$HOME/.config/systemd/user/wine-vara.service" ;;
      deps)   : ;; # deps are PATH tools (the fakes); already present
    esac
  done
}

wv_source() { source "$REPO_ROOT/lib/$1"; }
