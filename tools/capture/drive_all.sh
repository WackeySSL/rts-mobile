#!/usr/bin/env bash
# TEMPORARY: every drive, 20 seeds.
for x in "$@"; do for s in $(seq 1 20); do echo "$x,seed=$s"; done; done | xargs -P4 -n40 godot --headless --path . res://tools/capture/crush_drive.tscn -- 2>&1 | grep -a "^D\|ERROR"
