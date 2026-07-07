# wine-vara-setup

Turn a fresh **x86_64 Linux** machine into a working **VARA HF** host under **native WINE**,
without the fragile forum-guide dance. One command sets up the WINE prefix, installs VARA
from an installer you supply, adds the Visual-Basic-6 runtime, registers the OCX controls
the silent installer skips, and verifies VARA answers on its TCP ports.

VARA HF is a 32-bit Visual Basic 6 Windows app. It runs fine under native WINE on x86_64 —
but only after several non-obvious steps, each of which fails with its own cryptic error if
missed. This tool knows every step and does them deterministically and idempotently.

> **VARA is not included.** VARA HF is proprietary freeware by EA5HVK. It is version-dependent
> and must be downloaded by you, in your own browser, from its author's page or the Winlink
> software page. This tool never downloads VARA and never contacts winlink.org — you supply
> the `.exe` you downloaded, of whatever version Winlink currently recommends.

## Requirements

- **x86_64 Linux** (Debian/Ubuntu/Raspberry Pi OS lineage). ARM is not supported — VARA under
  box64/ARM emulation is transmit-blocked in practice.
- Internet **at setup time** (`apt` fetches WINE; `winetricks` downloads the VB6 runtime).
  Setup must be done while online; the resulting host then runs offline.
- The VARA HF installer `.exe`, downloaded yourself (see above).

## Install the tool

```bash
git clone https://github.com/cameronzucker/wine-vara-setup
cd wine-vara-setup
sudo install -m 0755 bin/wine-vara-setup /usr/local/bin/wine-vara-setup   # or run bin/wine-vara-setup in place
```

## Use it

**Interactive (a `raspi-config`-style menu):**

```bash
wine-vara-setup
```

**Scripted / non-interactive:**

```bash
wine-vara-setup install --installer ~/Downloads/'VARA setup (Run as Administrator).exe' --yes --autostart
wine-vara-setup status        # check what's set up (offline, exit 0 iff ready)
wine-vara-setup launch        # start VARA (listens on 127.0.0.1:8300/8301)
wine-vara-setup doctor        # diagnose a broken setup
```

## The three faces

One engine, one checkpoint pipeline; the presentation adapts:

- **whiptail menu** — for people at a keyboard (`wine-vara-setup`, no args).
- **plain text** — for scripts and CI (any subcommand with flags).
- **`--json` progress** — for programs driving it (e.g. Tuxlink's setup wizard). See
  [`docs/tuxlink-integration.md`](docs/tuxlink-integration.md).

## Documentation

- [`docs/DESIGN.md`](docs/DESIGN.md) — architecture and how it works (for contributors + agents).
- [`docs/manual-setup.md`](docs/manual-setup.md) — the by-hand steps, if you'd rather do it yourself.
- [`docs/tuxlink-integration.md`](docs/tuxlink-integration.md) — the `--json` contract and how Tuxlink consumes this.
- [`docs/ACCEPTANCE.md`](docs/ACCEPTANCE.md) — the manual real-hardware verification runbook.

## What it does not do

- Download or bundle VARA (proprietary; you supply the `.exe`).
- Register VARA (the paid per-callsign key) — do that in VARA's own settings.
- Key your radio / control PTT — that's your Winlink client's job (Pat/Hamlib, or Tuxlink).
- Support ARM / box64.

## License

MIT — see [`LICENSE`](LICENSE). Covers this tool's code only, not VARA.
