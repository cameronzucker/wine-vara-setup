# Acceptance runbook — real hardware

The automated test suite runs against fake tools, so it proves the *logic* (detection,
idempotency, the JSON contract, argument handling) but never installs real VARA. This is the
only place "it really works end-to-end" is claimed, and it must be run by a human on real
x86_64 hardware.

## Preconditions

- An x86_64 Linux machine (Debian/Ubuntu lineage) with internet.
- The VARA HF installer `.exe`, downloaded yourself from the author/Winlink page.
- A clean machine (or a fresh `--prefix DIR`) so you exercise the from-scratch path.

## Steps

1. **Preflight refusal (sanity).** On the x86_64 host, confirm `wine-vara-setup doctor`
   runs. (On an ARM host it must refuse with an x86_64 message — check if one is handy.)

2. **From-scratch install.**
   ```bash
   wine-vara-setup install --installer ~/Downloads/VARA*setup*.exe --yes --autostart
   ```
   Expect the text stream to walk `deps → prefix → vara → vb6 → ocx → verify → autostart`,
   ending with `VARA HF is set up at …`. If `deps` was already satisfied it shows `already
   set up`.

3. **Verify checkpoint really launched VARA.** During `verify`, VARA's window should appear
   briefly. After install:
   ```bash
   wine-vara-setup status          # every core line green, exit 0
   wine-vara-setup launch --daemon
   ss -ltn | grep -E ':830[01]'    # both LISTEN
   printf 'VERSION\r' | nc -w2 127.0.0.1 8300   # → VERSION VARA HF v…
   wine-vara-setup stop
   ```

4. **Idempotency.** Re-run the exact install command. Every checkpoint must report `already
   set up` (except `verify`, which always launches) and it must end green without redoing any
   work.

5. **Autostart.** Reboot (or `systemctl --user restart wine-vara.service`); confirm VARA is
   listening on 8300/8301 without any manual launch.

6. **JSON contract (for consumers).**
   ```bash
   wine-vara-setup status --json | head -1     # {"event":"hello","contract":1}
   ```

## Record the result

Note the date, host, VARA version, and any deviations. A green run here is what licenses
pointing real users at the tool.

## Known real-world gotchas (not tool bugs)

- VARA's busy detector will not key an occupied frequency — verify against a clear channel or
  dummy load when you get to on-air use.
- Registration (full-speed HF) is entered in VARA's own GUI; this tool does not handle it.
- PTT is the Winlink client's job (Pat/Hamlib or Tuxlink), not VARA's WINE serial.
