#!/usr/bin/env bats

load helper

setup() { wv_setup_env; wv_source env.sh; wv_source checkpoints.sh; }
teardown() { wv_teardown_env; }

@test "checkpoint order is exact" {
  [ "$WV_CHECKPOINTS" = "deps prefix vara vb6 ocx verify autostart" ]
}

@test "detect_deps passes when wine/winetricks/regsvr32 are on PATH" {
  run detect_deps   # fakes provide all three
  [ "$status" -eq 0 ]
}

@test "detect_prefix: absent then present" {
  run detect_prefix; [ "$status" -ne 0 ]
  wv_fixture prefix
  run detect_prefix; [ "$status" -eq 0 ]
}

@test "detect_vara: absent then present" {
  run detect_vara; [ "$status" -ne 0 ]
  wv_fixture vara
  run detect_vara; [ "$status" -eq 0 ]
}

@test "detect_vb6: absent then present" {
  run detect_vb6; [ "$status" -ne 0 ]
  wv_fixture vb6
  run detect_vb6; [ "$status" -eq 0 ]
}

@test "detect_ocx: absent then present" {
  run detect_ocx; [ "$status" -ne 0 ]
  wv_fixture ocx
  run detect_ocx; [ "$status" -eq 0 ]
}

@test "detect_autostart: absent then present" {
  run detect_autostart; [ "$status" -ne 0 ]
  wv_fixture autostart
  run detect_autostart; [ "$status" -eq 0 ]
}

@test "wv_label returns a human string for each id" {
  for id in $WV_CHECKPOINTS; do
    run wv_label "$id"
    [ "$status" -eq 0 ]
    [ -n "$output" ]
  done
}
