#!/usr/bin/env bats

load helper

setup() { wv_setup_env; wv_source env.sh; }
teardown() { wv_teardown_env; }

@test "wv_arch reflects uname -m via the fake" {
  WV_FAKE_ARCH=x86_64 run wv_arch
  [ "$status" -eq 0 ]
  [ "$output" = "x86_64" ]
}

@test "wv_preflight succeeds on x86_64" {
  WV_FAKE_ARCH=x86_64 run wv_preflight
  [ "$status" -eq 0 ]
}

@test "wv_preflight fails on aarch64 with an x86_64 message" {
  WV_FAKE_ARCH=aarch64 run wv_preflight
  [ "$status" -ne 0 ]
  [[ "$output" == *x86_64* ]]
}

@test "wv_prefix honors WINE_VARA_PREFIX" {
  WINE_VARA_PREFIX=/tmp/custom run wv_prefix
  [ "$output" = "/tmp/custom" ]
}

@test "wv_prefix defaults under HOME/.local/share when unset" {
  unset WINE_VARA_PREFIX
  run wv_prefix
  [ "$output" = "$HOME/.local/share/wine-vara/prefix" ]
}
