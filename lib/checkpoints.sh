# shellcheck shell=bash
# lib/checkpoints.sh — the checkpoint pipeline definitions.
#
# Each checkpoint <id> has:
#   detect_<id>  — read-only, returns 0 iff already satisfied (no side effects)
#   do_<id>      — performs the step (defined in this file; may need internet)
# Ordering is authoritative and consumed by lib/pipeline.sh.
#
# Requires lib/env.sh (wv_prefix, wv_wineenv) to be sourced first.

# shellcheck disable=SC2034  # consumed by lib/pipeline.sh after sourcing
WV_CHECKPOINTS="deps prefix vara vb6 ocx verify autostart"

wv_label() {
  case "$1" in
    deps)      echo "System dependencies (WINE, winetricks)" ;;
    prefix)    echo "WINE prefix" ;;
    vara)      echo "VARA HF installation" ;;
    vb6)       echo "Visual Basic 6 runtime" ;;
    ocx)       echo "OCX controls (TCP + spectrum)" ;;
    verify)    echo "Launch + TCP verification" ;;
    autostart) echo "Auto-start on login" ;;
    *)         return 1 ;;
  esac
}

# ---- detectors (read-only) -------------------------------------------------

detect_deps() { command -v wine >/dev/null && command -v winetricks >/dev/null && command -v regsvr32 >/dev/null; }
detect_prefix() { [ -d "$(wv_prefix)/drive_c/windows/syswow64" ]; }
detect_vara() { [ -e "$(wv_prefix)/drive_c/VARA HF/VARA.exe" ]; }
detect_vb6() { [ -e "$(wv_prefix)/drive_c/windows/syswow64/msvbvm60.dll" ]; }
detect_ocx() { grep -qi MSWINSCK "$(wv_prefix)/system.reg" 2>/dev/null; }
detect_autostart() { [ -e "$HOME/.config/systemd/user/wine-vara.service" ]; }

# ---- launch helpers --------------------------------------------------------

# Start VARA in the background; echo its PID. Assumes wv_wineenv already run.
wv_start_vara() {
  local exe; exe="$(wv_prefix)/drive_c/VARA HF/VARA.exe"
  wine "$exe" >/dev/null 2>&1 &
  echo $!
}

# Stop a VARA process started by wv_start_vara. Tolerant of an already-dead PID.
wv_stop_vara() { kill "$1" 2>/dev/null || true; }

# Poll for VARA's TCP command port; return 0 once it (and the VERSION handshake)
# answer, else 1 after WV_VERIFY_TRIES attempts.
wv_wait_ports() {
  local tries="${WV_VERIFY_TRIES:-30}" i=0
  while [ "$i" -lt "$tries" ]; do
    if ss -ltn 2>/dev/null | grep -q '127.0.0.1:8300'; then
      printf 'VERSION\r' | nc -w2 127.0.0.1 8300 2>/dev/null | grep -qi VARA && return 0
    fi
    i=$((i + 1)); sleep "${WV_VERIFY_SLEEP:-1}"
  done
  return 1
}

# ---- actions (side effects; some require internet) -------------------------

do_deps() { pkexec apt-get install -y wine winetricks; }

do_prefix() {
  wv_wineenv
  # Decline wine-mono (.NET) and wine-gecko: VARA is VB6, not .NET, and the
  # prompts would block a non-interactive init. Disabling the DLLs suppresses them.
  WINEDLLOVERRIDES="mscoree,mshtml=" wine wineboot --init
}

do_vara() {
  if [ -z "${WV_INSTALLER:-}" ] || [ ! -e "$WV_INSTALLER" ]; then
    echo "no installer supplied (--installer <path>)" >&2; return 1
  fi
  wv_wineenv
  wine "$WV_INSTALLER" /VERYSILENT "/DIR=C:\\VARA HF"
}

do_vb6() { wv_wineenv; winetricks -q vb6run; }

do_ocx() {
  wv_wineenv
  local ocx sys; ocx="$(wv_prefix)/drive_c/VARA HF/OCX"; sys="$(wv_prefix)/drive_c/windows/syswow64"
  cp "$ocx"/*.OCX "$ocx"/*.DLL "$sys"/ 2>/dev/null || true
  local c
  for c in MSCOMCTL.OCX COMDLG32.OCX MSCOMM32.OCX MSWINSCK.OCX MSCHRT20.OCX MSSTDFMT.DLL; do
    regsvr32 /s "C:\\windows\\syswow64\\$c"
  done
}

do_verify() {
  wv_wineenv
  local pid rc=0
  pid="$(wv_start_vara)"
  wv_wait_ports || rc=1
  wv_stop_vara "$pid"
  return "$rc"
}

do_autostart() {
  local unit_dir="$HOME/.config/systemd/user" exe
  exe="$(wv_prefix)/drive_c/VARA HF/VARA.exe"
  mkdir -p "$unit_dir"
  cat >"$unit_dir/wine-vara.service" <<UNIT
[Unit]
Description=VARA HF under WINE (wine-vara-setup)
After=graphical-session.target

[Service]
Environment=WINEPREFIX=$(wv_prefix)
Environment=WINEDEBUG=-all
ExecStart=/usr/bin/wine "$exe"
Restart=on-failure

[Install]
WantedBy=default.target
UNIT
  systemctl --user daemon-reload 2>/dev/null || true
  systemctl --user enable --now wine-vara.service 2>/dev/null || true
}
