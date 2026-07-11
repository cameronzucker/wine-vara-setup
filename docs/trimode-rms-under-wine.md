# Running an RMS Trimode gateway under WINE on Linux

RMS Trimode is Winlink's HF/VHF gateway ("RMS" = Radio Mail Server) — the
sysop-side software that answers inbound radio connections and relays them to
the Winlink Common Message Server (CMS). It is a 32-bit .NET Windows
application. There is no Linux build, but it runs cleanly under native WINE on
x86_64 — no Windows box, no VM.

This is the exact, reproducible procedure used to stand one up on an Ubuntu
24.04 x86_64 host ("R2"), headless, over SSH. The specific goal here was a
**temporary RMS with access to `cms-z.winlink.org`** — the staging CMS the
Winlink Development Team uses for client-acceptance testing — but the install is
identical for a normal production gateway; only the CMS host and authorization
differ.

> **Why a temp RMS at all?** Winlink's client-onboarding acceptance run includes
> an over-the-air test: connect a client through an RMS to `cms-z`. There aren't
> usually existing RMS with `cms-z` access, so you stand up your own, on your own
> licensed call, and the WDT whitelists that call on `cms-z`.

## What you need

- **x86_64 Linux.** Trimode is a 32-bit .NET app; it wants real WINE, not
  ARM/box64 emulation.
- **WINE.** Ubuntu 24.04 ships `wine-9.0`, which is sufficient (`sudo apt install wine`).
- **Xvfb** for a headless install (`sudo apt install xvfb`) — the Trimode
  installer and the app itself are GUI, so a virtual framebuffer lets you run
  them over SSH with no physical display.
- **A WINE prefix that already carries the .NET runtime.** Trimode is .NET, so
  the prefix needs .NET Framework. See Step 2 — on this host we cloned an
  existing Winlink Express (WLE) prefix that already had it, which is the fast,
  reliable path.
- **Internet at setup time** to pull the installer.
- **A Winlink account whose base call is authorized to run a gateway** (the
  "Gateway Authorized" flag). This only gates the CMS relay, not installing or
  running Trimode locally. For `cms-z` acceptance, the WDT authorizes your call
  on `cms-z` directly.

## Step 1 — Get the installer

RMS Trimode is a free download from the Winlink downloads area, under
*Sysop Programs*. It's a zip wrapping an Inno Setup executable.

```bash
mkdir -p ~/trimode-setup && cd ~/trimode-setup
curl -fSL -o RMS_Trimode_install_1-4-0-0.zip \
  "https://downloads.winlink.org/Sysop%20Programs/RMS_Trimode_install_1-4-0-0.zip"
unzip -o RMS_Trimode_install_1-4-0-0.zip -d unpacked
# -> unpacked/RMS_Trimode_install.exe  (Inno Setup 6.4.0, PE32 GUI)
```

Version at time of writing: **1.4.0.0**. Check the downloads page for the
current one; the filename carries the version.

## Step 2 — A WINE prefix with .NET

Trimode needs the .NET Framework in its prefix. Two ways to get there:

**Fast path (what we did):** clone an existing prefix that already runs a
Winlink app. This host already had a working Winlink Express prefix at
`~/.wine-wle` (32-bit, with .NET installed), so we cloned it. `cp -a` preserves
the prefix exactly, so the .NET runtime, VB6 bits, and OCX registrations come
along for free — no fragile re-install.

```bash
cp -a ~/.wine-wle ~/.wine-trimode      # ~1.5 GB; instant on NVMe
```

**From scratch (no existing Winlink prefix):** create a 32-bit prefix and add
the .NET runtime with winetricks before installing Trimode. This is the standard
Winlink-under-WINE dependency set (same one the WheezyE/Winelink project uses).
It is slower and .NET-under-winetricks is the fragile part, which is exactly why
the clone shortcut is preferred when you already have a Winlink prefix:

```bash
export WINEPREFIX=~/.wine-trimode WINEARCH=win32
wineboot -i
winetricks -q dotnet48 vb6run corefonts    # allow several minutes; .NET is slow
```

Either way you end up with `~/.wine-trimode` carrying .NET.

## Step 3 — Install Trimode (silent, headless)

The installer is Inno Setup, so it takes `/VERYSILENT` and installs without any
clicks. Wrap it in `xvfb-run` so it needs no display:

```bash
export WINEPREFIX=~/.wine-trimode WINEDEBUG=-all
cd ~/trimode-setup/unpacked
xvfb-run -a wine RMS_Trimode_install.exe /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-
```

Result:

```
~/.wine-trimode/drive_c/RMS/RMS Trimode/RMS Trimode.exe
```

## Step 4 — Verify it runs

Launch it once against a virtual display to confirm the GUI comes up and the
.NET runtime is happy. A fresh, radio-unconfigured Trimode cannot transmit, so
this is safe:

```bash
export WINEPREFIX=~/.wine-trimode DISPLAY=:99
Xvfb :99 -screen 0 1280x900x24 &
cd "$WINEPREFIX/drive_c/RMS/RMS Trimode"
setsid wine "RMS Trimode.exe" </dev/null >/tmp/tm.log 2>&1 &
sleep 20
pgrep -fa "RMS Trimode.exe"          # process is up
ls "RMS Trimode.ini"                 # it wrote its config on first run
pkill -9 -f "RMS Trimode.exe"; wineserver -k; pkill -f "Xvfb :99"
```

If `RMS Trimode.ini` appears and the process stays up, the install is good. On a
machine with a real desktop (or via VNC) you'll see the Trimode window instead
of needing Xvfb; that's the natural way to do the configuration in Step 5.

## Step 5 — Configuration (interactive, at the desk / over VNC)

Everything above is scriptable and safe to automate. The remaining setup is
GUI-driven, needs your Winlink password, and is radio-specific — do it at the
desk or over VNC, not blind over SSH:

1. **Registration.** Settings → Registration → your base call sign + Winlink
   password. (Base call, no SSID.)
2. **Site properties.** Your grid, sysop info, and the **CMS host**. For
   acceptance testing point it at **`cms-z.winlink.org`** — the same host a
   Winlink client already connects to for secure login; the RMS just relays to
   it the same way. For a production gateway you leave the default CMS rotation.
3. **Channel(s).** Add the channel(s) you'll answer on. The **on-air call sign
   is per channel** — for a temp acceptance RMS use your call with an SSID
   (e.g. `N7CPZ-1`), and that is the call you report to the WDT for
   whitelisting. Avoid the reserved SSID suffixes `-T`, `-R`, `-X`, `-L`.
4. **Radio + TNC.** Point Trimode at your modem (VARA/ARDOP) and rig CAT/PTT.
   VARA runs as its own process that Trimode talks to over TCP; wire the audio
   and PTT to the radio as for any digital-mode station.

Trimode persists all of this to `RMS Trimode.ini` in the install directory, so
the configured prefix is portable once set up.

## Transmit safety

Installing and launching Trimode transmits nothing. It only keys a radio once
it is **armed/listening with a channel and radio configured** — that is a
deliberate operator action and a Part 97 control-operator act. Do the
configuration, then arm and run the on-air test yourself. Do not leave an
unattended armed gateway you did not intend to run.

## Result

On R2 (Ubuntu 24.04 x86_64, wine-9.0): RMS Trimode 1.4.0.0 is installed in a
dedicated `~/.wine-trimode` prefix (cloned from the proven WLE prefix for its
.NET runtime), verified to launch headlessly under Xvfb (writes its INI, process
stays up). It is unconfigured — Registration, CMS host (`cms-z`), channel
(`N7CPZ-1`), and VARA/radio are the operator's GUI steps. Nothing has
transmitted.
