# Consuming wine-vara-setup from another program (e.g. Tuxlink)

This tool is usable standalone, but it is also built to be driven by a GUI program that wants
to provision VARA on the user's behalf without ever showing a terminal. This page is the
stable contract for that.

## Two moments, cleanly separated

VARA-under-WINE provisioning is inherently **online** — `apt` fetches WINE and `winetricks`
downloads the VB6 runtime. It therefore happens once, at **setup/prep time, while online**,
never lazily in the field. The consuming program should reflect that split:

- **Setup time (online, during station prep):** drive `install` (below). Because VARA is
  proprietary and version-dependent, the consuming program must **open the download pages in
  the user's own browser** (rosmodem / the Winlink software page) and let the user pick the
  downloaded `.exe`. Neither this tool nor the consumer ever fetches VARA or contacts
  winlink.org server-side.
- **Run time (field, offline):** VARA is already installed and (if `--autostart` was used)
  running via a `systemd --user` unit on `127.0.0.1:8300` (command) and `:8301` (data). The
  consumer just connects to those ports, exactly as it would for any externally-run VARA. It
  does not install, restart, or manage the VARA process.

## Driving `install` with machine-readable progress

```bash
wine-vara-setup install --installer /path/from/file/picker.exe --yes --json --autostart
```

`--json` streams JSONL — one object per line — that the consumer renders as native progress.

### The contract (version 1)

First line is the handshake; assert the version:

```json
{"event":"hello","contract":1}
```

Then, per checkpoint, a `running` event followed by exactly one terminal event
(`done` | `skipped` | `failed`):

```json
{"event":"checkpoint","id":"ocx","index":5,"total":7,"state":"running","detail":"…"}
{"event":"checkpoint","id":"ocx","index":5,"total":7,"state":"done","detail":""}
```

Finally a summary:

```json
{"event":"summary","ok":true,"prefix":"/home/ham/.local/share/wine-vara/prefix","vara_version":"VARA HF"}
```

- Checkpoint `id`s, in order: `deps prefix vara vb6 ocx verify autostart`.
- `state` ∈ `running | done | skipped | failed`.
- Render friendly labels from `id` + `index`/`total`. **Do not parse `detail` for control
  flow** — on `failed` it carries a human diagnosis only.
- The process exit code is `0` iff the run ended green; treat it as authoritative alongside
  the `summary.ok` field.

## Checking readiness (offline, no network, no side effects)

```bash
wine-vara-setup status --json    # exit 0 iff core checkpoints (deps prefix vara vb6 ocx) are set up
```

`status` only reads the prefix on disk (and does not launch VARA), so it is safe to call from
a consumer's own setup screen to show whether VARA is provisioned — including offline, at a
trailhead with no signal.

## Packaging note

The tool is MIT-licensed shell with no runtime dependencies beyond `bash`, `wine`,
`winetricks`, and `whiptail`. A consuming application may **vendor/bundle `bin/` + `lib/`**
into its own package so the provisioning logic is present offline; only the internet-bound
payloads (WINE, the VB6 runtime, the user's VARA download) are fetched during the online
setup step. VARA itself is never bundled.
