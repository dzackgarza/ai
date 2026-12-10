#!/bin/bash

SNAPSHOT_DIR="$HOME/.local/share/opencode/snapshot"

if [ -d "$SNAPSHOT_DIR" ]; then
    for repo in "$SNAPSHOT_DIR"/*/; do
        if [ -d "$repo/.git" ] || [ -d "$repo/objects" ]; then
            echo "[$(date -Iseconds)] GC: $repo"
            (cd "$repo" && git gc --prune=now --aggressive 2>&1)
            echo "[$(date -Iseconds)] Done: $repo"
        fi
    done
fi
