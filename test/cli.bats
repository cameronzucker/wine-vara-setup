#!/usr/bin/env bats

load helper

BIN() { "$REPO_ROOT/bin/wine-vara-setup" "$@"; }

setup() { wv_setup_env; export WV_VERIFY_SLEEP=0 WV_VERIFY_TRIES=2; }
teardown() { wv_teardown_env; }

@test "no args on a non-TTY prints usage and exits 2" {
  run BIN </dev/null
  [ "$status" -eq 2 ]
  [[ "$output" == *"USAGE"* ]]
}

@test "--help exits 0" {
  run BIN --help
  [ "$status" -eq 0 ]
  [[ "$output" == *"wine-vara-setup"* ]]
}

@test "install without --installer exits 2" {
  run BIN install --yes </dev/null
  [ "$status" -eq 2 ]
  [[ "$output" == *"--installer"* ]]
}

@test "install non-interactively without --yes is refused" {
  : >"$WV_TMP/v.exe"
  run BIN install --installer "$WV_TMP/v.exe" </dev/null
  [ "$status" -eq 2 ]
  [[ "$output" == *"--yes"* ]]
}

@test "install --yes --json on x86_64 completes green" {
  : >"$WV_TMP/v.exe"
  WV_FAKE_ARCH=x86_64 run BIN install --installer "$WV_TMP/v.exe" --yes --json </dev/null
  [ "$status" -eq 0 ]
  [[ "$output" == *'"event":"summary","ok":true'* ]]
}

@test "install refuses non-x86_64" {
  : >"$WV_TMP/v.exe"
  WV_FAKE_ARCH=aarch64 run BIN install --installer "$WV_TMP/v.exe" --yes </dev/null
  [ "$status" -ne 0 ]
  [[ "$output" == *"x86_64"* ]]
}

@test "status: not set up exits non-zero; set up exits 0" {
  run BIN status --json </dev/null
  [ "$status" -ne 0 ]
  wv_fixture prefix vara vb6 ocx
  run BIN status --json </dev/null
  [ "$status" -eq 0 ]
  [[ "$output" == *'"event":"summary","ok":true'* ]]
}

@test "unknown command exits 2" {
  run BIN frobnicate </dev/null
  [ "$status" -eq 2 ]
}
