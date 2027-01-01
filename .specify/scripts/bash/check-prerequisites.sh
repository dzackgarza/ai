#!/bin/sh
root=$(/usr/bin/realpath "$0")
exec "${root%/.specify/*}/scripts/speckit" prerequisites "$@"
