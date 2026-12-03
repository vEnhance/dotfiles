#!/usr/bin/env bash

set -euo pipefail

task sync
if [ "$(hostname)" = "$(cat ~/secrets/active-host)" ]; then
  # only one host should spawn recurring tasks, or they'd get duplicated
  task rc.recurrence.limit=1 list >/dev/null
  task sync
fi

# taskchampion is so fucking scuffed i can't believe this check is necessary
repo="$(task _get rc.sync.git.local_path)"
if [ -z "$repo" ]; then
  exit 0 # not using git sync
fi
if ! command -v sqlite3 >/dev/null; then
  echo "sqlite3 not found, not checking task base_version"
  exit 0
fi
data="$(task _get rc.data.location)"
db="$data/taskchampion.sqlite3"
if [ ! -f "$db" ]; then
  exit 0
fi
base="$(sqlite3 -readonly "$db" "select value from sync_meta where key='base_version'")"
base="${base//-/}"
if [ -z "$base" ]; then
  exit 0 # brand new replica
fi
if ! compgen -G "${repo%/}/v-*-$base" >/dev/null; then
  echo "task base_version $base is not in $repo:" >&2
  echo "this replica is off the sync chain and won't receive changes." >&2
  echo "Fix: export tasks, move $data aside, task sync, re-import." >&2
  exit 1
fi
