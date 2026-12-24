command_limit_seconds=600
command_limit_build_seconds=7200
command_limit_builds='
apt-get install
apt-get update
bun add
bun install
cargo fetch
cargo install
docker build
docker pull
elan toolchain install
lake build Mathlib
lake exe cache get
lake update
opam install
rustup toolchain install
speckit-flow advance
speckit-flow resume
uv python install
uv sync
uv tool install
'
command_limit_policy=https://raw.githubusercontent.com/dzackgarza/ai/main/docs/feedback-loops.md

command_limit_start() {
  command_limit_pid=$({
    sleep "$1"
    trap '' TERM
    if kill -0 "$$" 2>/dev/null; then
      printf '\n%s\n' "Stopped: this command is too long for a feedback loop. Read $command_limit_policy before the next command." >&2
    fi
    exec 2>/dev/null
    id=$COMMAND_LIMIT_ID
    unset COMMAND_LIMIT_ID
    kill -TERM -- "-$$"
    sleep 5
    kill -KILL "$$"
    if [ "$CLAUDE_CODE_REMOTE" = true ]; then
      grep -lsz "^COMMAND_LIMIT_ID=$id\$" /proc/[0-9]*/environ | cut -d/ -f3 | xargs -r kill -KILL
    fi
    kill -KILL -- "-$$"
  } >/dev/null & echo $!)
}

long_build() {
  if ! printf '%s\n' "$command_limit_builds" | grep . | while read -r build; do
    case "$* " in "$build "*) echo listed ;; esac
  done | grep -q listed; then
    printf '%s\n' "long_build does not cover this command. Read $command_limit_policy." >&2
    return 2
  fi
  kill "$command_limit_pid"
  command_limit_start "$command_limit_build_seconds"
  "$@"
  set -- $?
  kill "$command_limit_pid"
  command_limit_start "$command_limit_seconds"
  return "$1"
}

if [ -z "$command_limit_pid" ]; then
  export COMMAND_LIMIT_ID="$$-$(date +%s%N)"
  command_limit_start "$command_limit_seconds"
fi
