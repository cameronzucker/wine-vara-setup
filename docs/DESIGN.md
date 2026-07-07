# wine-vara-setup — Design

> Status: design, approved 2026-07-07. This is the canonical architecture/spec.
> Reader-facing derivatives (README, how-it-works, manual-setup, tuxlink-integration,
> ACCEPTANCE) are written against this document and must not contradict it.

## What this is

A single-purpose, dependency-light **Bash** tool that turns a fresh **x86_64 Linux**
machine into a working **VARA HF** host running under **native WINE** — automating the
fragile Visual-Basic-6-under-WINE setup that hams otherwise perform by hand from forum
guides.

It serves two audiences from one codebase:

1. **Standalone community hams** — run it directly; it is a reusable primitive with no
   dependency on any other project.
2. **Tuxlink** — consumes it as a headless provisioning worker. Tuxlink deliberately
   treats VARA as a third-party external process it does **not** manage at runtime; this
   tool fills the one-time *install/provisioning* gap without changing that posture.

## Why VARA-under-WINE is hard (the problem being automated)

VARA HF is a **32-bit Visual Basic 6** Windows application (`MSVBVM60`, `MSSTDFMT.DLL`).
That single fact dictates the whole setup, and each fragile step fails with its own
distinct error signature:

| Wall | Failure signature |
|---|---|
| No VB6 runtime | `import_dll MSVBVM60.DLL not found` (`c0000135`) — VARA exits immediately |
| Bundled OCX controls not registered (the silent installer skips them) | runs ~18 s then `com_get_class_object {248dd896-…} not registered` — that GUID is `MSWINSCK.OCX`, the control VARA uses for its 8300/8301 TCP ports |
| wine-mono/gecko prompts | `wineboot` blocks interactively during prefix init |

The tool's value is knowing every wall in advance and stepping past it deterministically.

## Hard constraints (these shape the design; do not relitigate)

- **x86_64 only.** VARA under box64/ARM emulation is TX-blocked in practice (it rejects
  transmit), so ARM is out of scope. The tool refuses any non-`x86_64` arch loudly.
- **The VARA installer is never fetched by software.** It is proprietary, version-dependent
  (VARA rejects version mismatches on-network), has no stable direct-download URL, and is
  distributed via the author page (rosmodem / EA5HVK) and the Winlink software page.
  **Winlink.org blocks automated/AI probes at the IP layer** — so neither this tool, nor
  Tuxlink, nor any agent ever fetches or probes winlink.org server-side. The user downloads
  VARA in **their own browser**, then hands us the `.exe` path. No version is hard-coded;
  we install whatever `.exe` the user supplies.
- **VARA is never bundled or redistributed** (license).
- **Provisioning is inherently online and therefore prep-time only.** `apt install wine`
  pulls packages and `winetricks vb6run` *downloads* the VB6 runtime, so provisioning
  cannot happen in a field deployment with no internet. The design assumes provisioning
  runs once, at home, while online — never lazily at point-of-use in the field.

## Non-goals (v1)

- VARA **registration** (the paid per-callsign key) — left to VARA's own GUI; documented.
- **PTT / rig control** — that is the host client's job (Pat/Hamlib, or Tuxlink), not VARA's.
- **ARM / box64** — see constraints.
- **Auto-download or version-pinning** of VARA — see constraints.
- A standalone "station readiness" wizard/dashboard — over-scope. Whether VARA is set up is
  reflected inside the existing setup surface (in Tuxlink) and by `status` (standalone). No
  new surface.

## Architecture — the checkpoint pipeline (the spine)

All behavior is one ordered list of **checkpoints**. Each checkpoint is a triple:
`detect → (skip if already done) → do`. This makes every run **idempotent** and safe to
re-run after a partial failure, and it makes `status` a pure read of the same detectors.

| # | Checkpoint | Detect (skip-if-true) | Do | Needs net? |
|---|---|---|---|---|
| 1 | `deps` | `wine`, `winetricks`, `regsvr32` on PATH | `apt install wine winetricks` via **pkexec** | yes |
| 2 | `prefix` | `$PREFIX/drive_c/windows/syswow64` populated | `wineboot --init`, decline mono/gecko via `WINEDLLOVERRIDES` (non-interactive) | no |
| 3 | `vara` | `$PREFIX/drive_c/VARA HF/VARA.exe` exists | run `--installer` `/VERYSILENT /DIR='C:\VARA HF'` | no |
| 4 | `vb6` | `msvbvm60.dll` in syswow64 | `winetricks -q vb6run` | yes |
| 5 | `ocx` | registry probe for `MSWINSCK` GUID | copy `VARA HF/OCX/*` → syswow64, `regsvr32 /s` each | no |
| 6 | `verify` | — (always runs) | launch VARA, poll `ss -ltn` for `:8300`/`:8301`, `VERSION\r` handshake, then stop | no |
| 7 | `autostart` (opt) | systemd `--user` unit present + enabled | install + enable `wine-vara.service` (`--user`) | no |

The net-needing checkpoints (`deps`, `vb6`) are exactly why provisioning is prep-time only.

## Faces — renderers over the one pipeline

The pipeline is the single source of truth. Everything the user or Tuxlink sees is a thin
renderer over the same detect/do steps — logic is never forked per face.

| Face | Audience | Trigger |
|---|---|---|
| **whiptail TUI** | standalone hams | `wine-vara-setup` with no args, on a TTY (`raspi-config` style menu) |
| **headless text** | scripts / CI | any subcommand with flags, or no TTY |
| **`--json` stream** | Tuxlink setup wizard | `--json` on `install`/`status` |
| **offline `status`** | Tuxlink readiness read + standalone check | `status` — disk + port inspection, **no network** |

## CLI surface

```
wine-vara-setup                                  # interactive whiptail menu (TTY only)
wine-vara-setup install --installer <path> [--prefix DIR] [--yes] [--json] [--autostart]
wine-vara-setup status  [--json]                 # offline; exit 0 iff all checkpoints green
wine-vara-setup launch  [--daemon]               # bring VARA up (the runtime seam)
wine-vara-setup stop                             # stop VARA
wine-vara-setup doctor                           # preflight + failure→cause map, actionable
```

- Default prefix: `~/.local/share/wine-vara/prefix`. Override with `--prefix` or
  `WINE_VARA_PREFIX`.
- `install` with no TTY and no `--yes`/`--installer` is an error (never blocks a script on a
  prompt).

## The `--json` progress contract (frozen integration seam)

This is what makes Tuxlink's setup wizard possible. Each checkpoint emits one JSON object
per line (JSONL) as it runs, followed by a final summary object:

```jsonc
{"event":"checkpoint","id":"ocx","index":5,"total":7,"state":"running","detail":"Registering OCX controls"}
{"event":"checkpoint","id":"ocx","index":5,"total":7,"state":"done"}
// …one running + one terminal (done|skipped|failed) per checkpoint…
{"event":"summary","ok":true,"prefix":"/home/ham/.local/share/wine-vara/prefix","vara_version":"VARA HF v4.9.0"}
```

`state` ∈ `running | done | skipped | failed`. On `failed`, `detail` carries the
doctor-style cause. Tuxlink renders friendly labels over `id`/`index`/`total`; it must not
parse `detail` for control flow. The contract is versioned via a top `{"event":"hello","contract":1}`
line so the wizard can assert compatibility.

## Tuxlink integration (documented here; built as a fast-follow in the tuxlink repo)

- **Setup time (in Tuxlink's existing setup flow, online, at prep):** a step opens the
  rosmodem / Winlink software pages in the **user's own browser** (never a server-side
  fetch), offers a **file selector** for the downloaded `.exe`, then spawns
  `wine-vara-setup install --installer <path> --yes --json --autostart` and renders the
  JSONL progress natively. No bash is ever visible to the user.
- **Run time (field, offline):** VARA is already provisioned and autostarts (systemd
  `--user`); Tuxlink connects to `127.0.0.1:8300/8301` exactly as it does for any
  externally-run VARA. Tuxlink never installs, launches-as-management, restarts, or owns
  the VARA process. Posture unchanged.
- **Packaging:** the engine is our code (MIT), so Tuxlink **bundles it in the `.deb`** — the
  provisioning logic is present offline; only the internet-bound *payloads* (wine, vb6run,
  the user's VARA download) are fetched during the online prep step.

## Idempotency

Re-running `install` detects each completed checkpoint via its `status` detector and skips
it (`state:"skipped"`). A run interrupted at any checkpoint resumes cleanly on the next
invocation. `status` never mutates.

## Testing strategy (honest seam — no real VARA in CI)

Real VARA is proprietary, GUI, and needs a display, so CI cannot install it. The testable
layer:

- **shellcheck** on every script (CI gate).
- **bats** unit tests against **PATH-shimmed fake `wine`/`winetricks`/`regsvr32`/`ss`/`apt`**
  plus a fixture prefix tree. Cover: arg parsing; every checkpoint's detect branch
  (done vs not-done); preflight refusal on non-`x86_64`; idempotent skip; the exact JSONL
  shape; `install` erroring without `--yes`/`--installer` on a non-TTY.
- **`docs/ACCEPTANCE.md`** — a manual runbook a human runs on real x86_64 hardware. This is
  the *only* place "it really works end-to-end" is claimed (runtime evidence > source).

## Documentation deliverables (first-class, per operator requirement)

Users are pointed here after setup; hams read the manual flow; agents read via a docs tool
call. The repo ships:

- `README.md` — what it is, quickstart, install, the three faces.
- `docs/DESIGN.md` — this document (architecture / how it works, for agents + contributors).
- `docs/manual-setup.md` — the by-hand x86_64 flow, for people who want to do it themselves.
- `docs/tuxlink-integration.md` — the `--json` contract + the setup/runtime seam.
- `docs/ACCEPTANCE.md` — the manual real-hardware verification runbook.

## License

**MIT** — maximizes adoption of a community primitive and imposes no obligation on
consumers (including Tuxlink's `.deb`).
