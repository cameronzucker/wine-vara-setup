#!/usr/bin/env bats

load helper

setup() { wv_setup_env; wv_source env.sh; wv_source checkpoints.sh; wv_source render.sh; }
teardown() { wv_teardown_env; }

@test "json hello carries the contract version" {
  WV_RENDER=json run wv_hello
  [ "$output" = '{"event":"hello","contract":1}' ]
}

@test "json checkpoint event has the frozen fields" {
  WV_RENDER=json run wv_emit ocx 5 7 running "Registering OCX"
  [ "$output" = '{"event":"checkpoint","id":"ocx","index":5,"total":7,"state":"running","detail":"Registering OCX"}' ]
}

@test "json summary reports ok and prefix" {
  WV_RENDER=json run wv_summary true "/p" "VARA HF v4.9.0"
  [[ "$output" == *'"event":"summary"'* ]]
  [[ "$output" == *'"ok":true'* ]]
  [[ "$output" == *'"vara_version":"VARA HF v4.9.0"'* ]]
}

@test "json detail is escaped (quotes and backslashes)" {
  WV_RENDER=json run wv_emit vara 3 7 failed 'bad "C:\VARA"'
  [[ "$output" == *'\"C:\\VARA\"'* ]]
}

@test "json detail with newlines stays valid single-line JSONL" {
  detail="$(printf 'line one\nline two\ttabbed')"
  WV_RENDER=json run wv_emit vara 3 7 failed "$detail"
  [ "${#lines[@]}" -eq 1 ]                 # exactly one physical line
  [[ "$output" == *'line one\nline two\ttabbed'* ]]
  [[ "$output" != *$'\n'* ]]              # no raw newline in the emitted object
}

@test "text render is human-readable and references the label" {
  WV_RENDER=text run wv_emit vara 3 7 done ""
  [[ "$output" == *"[3/7]"* ]]
  [[ "$output" == *"VARA HF installation"* ]]
}

@test "default render is text (no json braces)" {
  run wv_emit deps 1 7 running ""
  [[ "$output" != *"{"* ]]
}
