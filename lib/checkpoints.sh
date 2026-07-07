# lib/checkpoints.sh — the checkpoint pipeline definitions.
#
# Each checkpoint <id> has:
#   detect_<id>  — read-only, returns 0 iff already satisfied (no side effects)
#   do_<id>      — performs the step (defined in this file; may need internet)
# Ordering is authoritative and consumed by lib/pipeline.sh.
#
# Requires lib/env.sh (wv_prefix, wv_wineenv) to be sourced first.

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

# ---- actions (side effects; do_* defined in Task 4) ------------------------
