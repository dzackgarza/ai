#!/bin/sh
set -eu
script=$(/usr/bin/realpath "$0")
root=${script%/spec-kit/extensions/*}
if [ "$root" != "$script" ]; then
    exec "$root/scripts/speckit" measure "$@"
fi
exec speckit measure "$@"
