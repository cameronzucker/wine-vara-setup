# wine-vara-setup Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Provision VARA HF under native WINE on x86_64 Linux via one idempotent, testable Bash tool.

**Architecture:** One ordered checkpoint pipeline. Each checkpoint is a pure `detect_<id>` (reads disk/PATH/registry; testable against fixtures) plus a side-effecting `do_<id>` (calls `wine`/`winetricks`/`apt`; tested via PATH-shimmed fakes). Renderers (`text`/`json`/`whiptail`) are thin layers over emitted events. The CLI selects a face by TTY + flags.

**Tech Stack:** Bash, whiptail (newt), winetricks, WINE; bats + shellcheck for tests; PATH-shimmed fakes for hermetic CI.

## Global Constraints

- Platform: **x86_64 only**; refuse other arches loudly (exit non-zero).
- **Never** download VARA, **never** contact/probe winlink.org from software. User supplies `--installer <path>`; no version hard-coded.
- Never bundle/redistribute VARA.
- `deps` and `vb6` checkpoints need internet (apt, winetricks download) → provisioning is prep-time only.
- `status` is **read-only** and **offline** (disk + registry-file inspection; no launch, no network).
- Default prefix `~/.local/share/wine-vara/prefix`; override `--prefix` / `WINE_VARA_PREFIX`.
- `install` on a non-TTY without `--yes` (and `--installer`) is an error, never a blocking prompt.
- Checkpoint ids (exact, ordered): `deps prefix vara vb6 ocx verify autostart`.
- JSONL contract: `{"event":"hello","contract":1}` then per-checkpoint `{"event":"checkpoint","id",..,"state":"running|done|skipped|failed"}` then `{"event":"summary","ok":bool,...}`.

## File Structure

- `bin/wine-vara-setup` — entrypoint: arg parse, face selection, subcommand dispatch. Sources `lib/*`.
- `lib/env.sh` — `wv_arch`, `wv_preflight`, `wv_prefix`, `wv_wineenv`.
- `lib/checkpoints.sh` — `WV_CHECKPOINTS` list, `detect_<id>`, `do_<id>`, checkpoint labels.
- `lib/render.sh` — `wv_emit`, text/json renderers, contract constants.
- `lib/pipeline.sh` — `wv_install` (run detect→skip/do→emit), `wv_status`, `wv_doctor`, `wv_launch`, `wv_stop`.
- `lib/menu.sh` — `wv_menu` (whiptail).
- `test/helper.bash` — bats helpers: temp prefix fixture, PATH-shim install.
- `test/fakes/` — fake `uname wine winetricks regsvr32 ss apt pkexec nc`.
- `test/*.bats` — one file per lib.
- `Makefile` — `make check` = shellcheck + bats.
- `.github/workflows/ci.yml` — run `make check`.

---

### Task 1: Test harness + arch preflight + prefix resolution

**Files:**
- Create: `lib/env.sh`, `test/helper.bash`, `test/fakes/uname`, `test/env.bats`, `Makefile`
- Test: `test/env.bats`

**Interfaces:**
- Produces: `wv_arch()` → echoes `uname -m`. `wv_preflight()` → returns 0 on x86_64 else prints error to stderr and returns 1. `wv_prefix()` → echoes `${WINE_VARA_PREFIX:-$HOME/.local/share/wine-vara/prefix}`.

- [ ] **Step 1: Write failing tests** (`test/env.bats`): x86_64 uname → `wv_preflight` succeeds; aarch64 uname → fails with message containing "x86_64"; `wv_prefix` honors `WINE_VARA_PREFIX`.
- [ ] **Step 2: Run — expect FAIL** (`bats test/env.bats`): functions undefined.
- [ ] **Step 3: Implement `lib/env.sh`** with the three functions; `wv_arch` calls `uname -m` (so fake `uname` on PATH overrides).
- [ ] **Step 4: Run — expect PASS.**
- [ ] **Step 5: Commit** `feat: arch preflight + prefix resolution`.

### Task 2: Checkpoint detectors (read-only)

**Files:**
- Create: `lib/checkpoints.sh`, `test/fakes/{wine,winetricks,regsvr32,ss,apt,pkexec,nc}`, `test/checkpoints.bats`

**Interfaces:**
- Produces: `detect_deps` (0 iff `command -v wine winetricks regsvr32` all present), `detect_prefix` (0 iff `$prefix/drive_c/windows/syswow64` is a dir), `detect_vara` (0 iff `$prefix/drive_c/VARA HF/VARA.exe` exists), `detect_vb6` (0 iff `$prefix/drive_c/windows/syswow64/msvbvm60.dll` exists), `detect_ocx` (0 iff `grep -qi MSWINSCK "$prefix/system.reg"`), `detect_autostart` (0 iff `~/.config/systemd/user/wine-vara.service` exists). `WV_CHECKPOINTS="deps prefix vara vb6 ocx verify autostart"`. `wv_label <id>` → human label.

- [ ] **Step 1: Write failing tests** — each detector against a fixture prefix: absent → returns 1; after `touch`ing the marker → returns 0.
- [ ] **Step 2: Run — expect FAIL.**
- [ ] **Step 3: Implement detectors + `WV_CHECKPOINTS` + `wv_label`.** Fakes are executable stubs that print predictable output (`ss` prints `LISTEN 0 0 127.0.0.1:8300`; `nc` echoes `VERSION VARA HF v4.9.0`).
- [ ] **Step 4: Run — expect PASS.**
- [ ] **Step 5: Commit** `feat: read-only checkpoint detectors`.

### Task 3: Renderers + JSONL contract

**Files:**
- Create: `lib/render.sh`, `test/render.bats`

**Interfaces:**
- Produces: `wv_emit <kind> <id> <state> [detail]` where `WV_RENDER` ∈ `text|json`. `json` emits one JSONL object per call. `wv_hello`/`wv_summary <ok>`. Constant `WV_CONTRACT=1`.

- [ ] **Step 1: Write failing tests** — `WV_RENDER=json wv_hello` prints `{"event":"hello","contract":1}`; `wv_emit checkpoint ocx running "x"` prints valid JSONL with those fields; `WV_RENDER=text` prints a human line; JSON detail is escaped (`"` and `\`).
- [ ] **Step 2: Run — expect FAIL.**
- [ ] **Step 3: Implement `lib/render.sh`** with a small JSON-string escaper (`sed 's/\\/\\\\/g; s/"/\\"/g'`).
- [ ] **Step 4: Run — expect PASS.**
- [ ] **Step 5: Commit** `feat: text + json renderers with frozen contract`.

### Task 4: Install pipeline (detect→skip/do→emit) + idempotency

**Files:**
- Create: `lib/pipeline.sh`; Modify: `lib/checkpoints.sh` (add `do_<id>`)
- Test: `test/pipeline.bats`

**Interfaces:**
- Produces: `wv_install` iterates `WV_CHECKPOINTS`; for each: emit `running`; if `detect_<id>` true → emit `skipped`; else `do_<id>` then emit `done|failed`. `verify` always runs `do_verify`. Ends with `wv_summary`.
- Consumes: Task 2 detectors, Task 3 emitters.

- [ ] **Step 1: Write failing tests** — with all detectors satisfied (full fixture) `WV_RENDER=json wv_install` emits every checkpoint `skipped` and `summary ok:true` (idempotent re-run). With `vara` marker absent, `do_vara` (faked installer) runs and emits `done`.
- [ ] **Step 2: Run — expect FAIL.**
- [ ] **Step 3: Implement `wv_install` + `do_*`** (`do_deps` → `pkexec apt-get install -y wine winetricks`; `do_prefix` → `WINEDLLOVERRIDES='mscoree,mshtml=' wineboot --init`; `do_vara` → `wine "$installer" /VERYSILENT ...`; `do_vb6` → `winetricks -q vb6run`; `do_ocx` → copy + `regsvr32 /s`; `do_verify` → launch/poll/stop; `do_autostart` → write unit + `systemctl --user enable`).
- [ ] **Step 4: Run — expect PASS.**
- [ ] **Step 5: Commit** `feat: idempotent install pipeline`.

### Task 5: CLI entrypoint — dispatch, face selection, status/doctor/launch

**Files:**
- Create: `bin/wine-vara-setup`; Modify: `lib/pipeline.sh` (`wv_status`,`wv_doctor`,`wv_launch`,`wv_stop`)
- Test: `test/cli.bats`

**Interfaces:**
- Produces: `bin/wine-vara-setup <cmd> [flags]`. No args + TTY → `wv_menu`. `install` requires `--installer` and (`--yes` or TTY confirm); missing on non-TTY → exit 2. `status` → prints per-checkpoint state, exit 0 iff `deps prefix vara vb6 ocx` all detected. `--json` sets `WV_RENDER=json`.

- [ ] **Step 1: Write failing tests** — `install` without `--installer` on non-TTY exits 2; `status` with full fixture exits 0 and prints `ocx`; `status --json` emits `summary`; unknown subcommand exits 2.
- [ ] **Step 2: Run — expect FAIL.**
- [ ] **Step 3: Implement entrypoint + `wv_status/doctor/launch/stop`.** `doctor` prints the DESIGN failure→cause map keyed on which detector fails.
- [ ] **Step 4: Run — expect PASS + `shellcheck bin/wine-vara-setup lib/*.sh`.**
- [ ] **Step 5: Commit** `feat: CLI entrypoint with status/doctor/launch`.

### Task 6: whiptail menu

**Files:**
- Create: `lib/menu.sh`; Modify: `bin/wine-vara-setup` (call `wv_menu` when no args + TTY)
- Test: `test/menu.bats` (dispatch/existence smoke; whiptail itself is not driven in CI)

**Interfaces:**
- Produces: `wv_menu` → whiptail menu (Install / Status / Start VARA / Doctor / Quit); Install path uses `--fselect` for the `.exe`, `--gauge` fed by the JSONL stream.

- [ ] **Step 1: Write failing test** — `wv_menu` is defined and, with `WV_NO_WHIPTAIL=1`, returns without error (guard for CI).
- [ ] **Step 2: Run — expect FAIL.**
- [ ] **Step 3: Implement `lib/menu.sh`.**
- [ ] **Step 4: Run — expect PASS.**
- [ ] **Step 5: Commit** `feat: whiptail interactive menu`.

### Task 7: Docs + CI

**Files:**
- Create: `docs/manual-setup.md`, `docs/tuxlink-integration.md`, `docs/ACCEPTANCE.md`, `.github/workflows/ci.yml`

- [ ] **Step 1:** Write `manual-setup.md` (x86_64 by-hand steps mirroring the pipeline), `tuxlink-integration.md` (JSONL contract + setup/runtime seam, verbatim from DESIGN), `ACCEPTANCE.md` (real-hardware runbook: install → status green → launch → `VERSION` handshake).
- [ ] **Step 2:** Write `ci.yml` running `make check` on ubuntu-latest (installs shellcheck, bats, whiptail).
- [ ] **Step 3: Commit** `docs+ci: manual/integration/acceptance docs and CI gate`.
