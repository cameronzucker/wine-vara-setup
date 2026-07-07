#!/usr/bin/env bats

load helper

setup() {
  wv_setup_env; wv_source env.sh; wv_source checkpoints.sh; wv_source render.sh; wv_source pipeline.sh
  export WV_VERIFY_SLEEP=0 WV_VERIFY_TRIES=2
}
teardown() { wv_teardown_env; }

@test "idempotent re-run: everything already set up → skipped + ok" {
  wv_fixture prefix vara vb6 ocx
  export WV_INSTALLER="$WV_TMP/x.exe"; : >"$WV_INSTALLER"
  WV_RENDER=json run wv_install
  [ "$status" -eq 0 ]
  [[ "$output" == *'"id":"vara","index":3,"total":7,"state":"skipped"'* ]]
  [[ "$output" == *'"id":"verify"'*'"state":"done"'* ]]
  [[ "$output" == *'"event":"summary","ok":true'* ]]
}

@test "fresh install drives every external tool and ends green" {
  export WV_INSTALLER="$WV_TMP/VARA.exe"; : >"$WV_INSTALLER"
  WV_RENDER=json run wv_install
  [ "$status" -eq 0 ]
  [[ "$output" == *'"event":"summary","ok":true'* ]]
  # deps legitimately skip here (fake wine/winetricks are on PATH), so apt is not
  # called; the VARA-side steps must all run:
  grep -q 'wineboot --init' "$WV_FAKE_LOG"
  grep -q 'VARA.exe /VERYSILENT' "$WV_FAKE_LOG"
  grep -q 'winetricks -q vb6run' "$WV_FAKE_LOG"
  grep -q 'regsvr32 /s' "$WV_FAKE_LOG"
}

@test "missing installer makes the vara checkpoint fail and stops the run" {
  wv_fixture prefix
  unset WV_INSTALLER
  WV_RENDER=json run wv_install
  [ "$status" -ne 0 ]
  [[ "$output" == *'"id":"vara"'*'"state":"failed"'* ]]
  [[ "$output" == *'"event":"summary","ok":false'* ]]
  # pipeline stopped: vb6 never emitted
  [[ "$output" != *'"id":"vb6"'* ]]
}

@test "do_deps installs WINE via pkexec apt-get" {
  run do_deps
  [ "$status" -eq 0 ]
  grep -q 'pkexec apt-get install -y wine winetricks' "$WV_FAKE_LOG"
}

@test "autostart runs only when requested" {
  wv_fixture prefix vara vb6 ocx
  export WV_INSTALLER="$WV_TMP/x.exe"; : >"$WV_INSTALLER"
  WV_RENDER=json WV_AUTOSTART=1 run wv_install
  [ "$status" -eq 0 ]
  [[ "$output" == *'"id":"autostart"'*'"state":"done"'* ]]
  [ -e "$HOME/.config/systemd/user/wine-vara.service" ]
}
