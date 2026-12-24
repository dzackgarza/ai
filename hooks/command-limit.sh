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
command_limit_policy="The policy is \"Focused feedback and evidence reuse\": https://github.com/dzackgarza/ai/blob/main/spec-kit/workflows/README.md#focused-feedback-and-evidence-reuse
Read it before your next command: curl -fsSL https://raw.githubusercontent.com/dzackgarza/ai/main/spec-kit/workflows/README.md | sed -n '/^### Focused feedback/,/^### /p'
If this repository has specs/000-feedback-loop/spec.md, read that also and run the focused recipe that it names."

command_limit_start() {
  command_limit_pid=$({
    sleep "$1"
    trap '' TERM
    if kill -0 "$$" 2>/dev/null; then
      printf '\n%s\n%s\n%s\n' "This command reached the $1-second limit on agent commands and was ended with every process it started. That breaks the feedback-loop policy." "$command_limit_policy" "In short: do not run it again with a longer limit. Show the same fact on a smaller specimen, or use a different method. Do not wait or poll for CI or for another process: do other work or end the turn. Only a toolchain or dependency build that cannot be smaller has a longer limit. Run it in the background as: long_build <command>" >&2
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
    printf '%s\n' "long_build accepts only these toolchain and dependency builds:${command_limit_builds}Every other command keeps the $command_limit_seconds-second limit of the feedback-loop policy. Use a smaller specimen or a different method." "$command_limit_policy" >&2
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
