# Manual setup — VARA HF under native WINE on x86_64 Linux

`wine-vara-setup` automates every step below. This page documents the same steps by hand,
for people who would rather do it themselves or who want to understand what the tool does.

These steps are for **x86_64** Linux with **native WINE**. ARM/box64 is not covered — VARA
under emulation is transmit-blocked in practice.

> VARA HF is a 32-bit Visual Basic 6 Windows application. Every step below exists because of
> that. Each has a distinct failure signature if skipped, noted inline.

## 0. Get the VARA installer (only you can do this)

VARA HF is proprietary freeware by EA5HVK. Download the current installer **in your web
browser** from the author page (rosmodem / EA5HVK) or the Winlink software page. It is
version-dependent — use whatever version Winlink currently recommends. Do not script this
download; the pages are not built for it.

## 1. Install WINE + winetricks (needs internet)

```bash
sudo apt update && sudo apt install -y wine winetricks
```

## 2. Choose a dedicated prefix and initialise it

A dedicated prefix keeps VARA isolated. A **win64 (wow64)** prefix is required — it provides
the `syswow64` directory where VARA's 32-bit runtime and controls live. A `win32` prefix has
no `syswow64`.

```bash
export WINEPREFIX="$HOME/.local/share/wine-vara/prefix"
export WINEARCH=win64
export WINEDEBUG=-all
# Decline wine-mono (.NET) and wine-gecko — VARA is VB6, not .NET, and the prompts block init:
WINEDLLOVERRIDES="mscoree,mshtml=" wine wineboot --init
```

## 3. Install VARA silently into the prefix

```bash
wine "/path/to/VARA setup (Run as Administrator).exe" /VERYSILENT "/DIR=C:\\VARA HF"
ls "$WINEPREFIX/drive_c/VARA HF/"     # expect VARA.exe and an OCX/ folder
```

## 4. Install the Visual Basic 6 runtime (needs internet)

Without it VARA exits immediately with `import_dll MSVBVM60.DLL not found` (`c0000135`).

```bash
winetricks -q vb6run
```

## 5. Register VARA's bundled OCX controls

The silent installer does **not** register them. Without this, VARA runs ~18 seconds then
dies with `com_get_class_object {248dd896-…} not registered` — that GUID is `MSWINSCK.OCX`,
the control VARA uses for its 8300/8301 TCP ports.

```bash
OCX="$WINEPREFIX/drive_c/VARA HF/OCX"
cp "$OCX"/*.OCX "$OCX"/*.DLL "$WINEPREFIX/drive_c/windows/syswow64/"
for c in MSCOMCTL.OCX COMDLG32.OCX MSCOMM32.OCX MSWINSCK.OCX MSCHRT20.OCX MSSTDFMT.DLL; do
  wine regsvr32 /s "C:\\windows\\syswow64\\$c"
done
```

## 6. Launch and verify

```bash
wine "$WINEPREFIX/drive_c/VARA HF/VARA.exe" &
ss -ltn | grep -E ':830[01]'                  # both should LISTEN
printf 'VERSION\r' | nc -w2 127.0.0.1 8300     # → "VERSION VARA HF v…"
```

## 7. (Optional) Start VARA on login

Create `~/.config/systemd/user/wine-vara.service` pointing `ExecStart` at
`/usr/bin/wine "…/VARA HF/VARA.exe"` with `Environment=WINEPREFIX=…`, then
`systemctl --user enable --now wine-vara.service`. (`wine-vara-setup install --autostart`
writes this for you.)

## Failure → cause quick map

| Symptom | Cause / fix |
|---|---|
| `import_dll MSVBVM60.DLL not found` (`c0000135`) | missing VB6 runtime → step 4 |
| runs ~18 s then `com_get_class_object {248dd896-…} not registered` | OCX controls unregistered → step 5 |
| `wineboot` blocks on a .NET/Gecko dialog | didn't decline mono/gecko → step 2 `WINEDLLOVERRIDES` |
| no `syswow64` directory | prefix is win32, not win64 → step 2 `WINEARCH=win64` |
| ports never LISTEN | VARA didn't launch — re-run steps 4–5; check `~/.local/share/wine-vara` |

## Not covered here

- **Registration** (the paid per-callsign key): enter it in VARA's own Settings → Registration.
- **PTT / keying the radio**: that is your Winlink client's job (Pat via Hamlib, or Tuxlink).
  VARA's own WINE serial PTT is unreliable; let the host client key the rig.
