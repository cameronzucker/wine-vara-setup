#!/usr/bin/env bats

load helper

setup() {
  wv_setup_env
  wv_source env.sh; wv_source checkpoints.sh; wv_source render.sh; wv_source pipeline.sh; wv_source menu.sh
}
teardown() { wv_teardown_env; }

@test "wv_gauge_percent maps index/total to 0..100" {
  run wv_gauge_percent 1 7; [ "$output" = "14" ]
  run wv_gauge_percent 7 7; [ "$output" = "100" ]
}

@test "wv_jsonl_to_gauge emits a gauge block per running checkpoint" {
  input='{"event":"hello","contract":1}
{"event":"checkpoint","id":"vara","index":3,"total":7,"state":"running","detail":""}
{"event":"checkpoint","id":"vara","index":3,"total":7,"state":"done","detail":""}'
  run bash -c 'echo "$1" | { source '"$REPO_ROOT"'/lib/env.sh; source '"$REPO_ROOT"'/lib/checkpoints.sh; source '"$REPO_ROOT"'/lib/render.sh; source '"$REPO_ROOT"'/lib/pipeline.sh; source '"$REPO_ROOT"'/lib/menu.sh; wv_jsonl_to_gauge; }' _ "$input"
  [[ "$output" == *"XXX"* ]]
  [[ "$output" == *"42"* ]]                       # 3/7 → 42
  [[ "$output" == *"VARA HF installation"* ]]     # the running label
}

@test "wv_menu is a no-op under WV_NO_WHIPTAIL" {
  WV_NO_WHIPTAIL=1 run wv_menu
  [ "$status" -eq 0 ]
}
