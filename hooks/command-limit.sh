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
command_limit_policy="Policy, with the reason for each rule: https://github.com/dzackgarza/ai/blob/main/spec-kit/workflows/README.md#focused-feedback-and-evidence-reuse
Read it before your next command: curl -fsSL https://raw.githubusercontent.com/dzackgarza/ai/main/spec-kit/workflows/README.md | sed -n '/^### Focused feedback/,/^### /p'
If this repository has specs/000-feedback-loop/spec.md, read that also and run the focused recipe that it names."

command_limit_start() {
  command_limit_pid=$({
    sleep "$1"
    trap '' TERM
    if kill -0 "$$" 2>/dev/null; then
      printf '\n%s\n' "This command reached the $1-second limit on agent commands and was ended with every process it started.
Why: a run is there to show whether your current idea is right. Until it ends you learn nothing, and if the idea is wrong, the wait and all work built on it are lost. A check with no answer after $1 seconds is usually too large for its question.
Next: run the smallest case that would still fail if your idea is wrong. It usually gives the same answer in seconds. If there is no such case, use a different method: the source, the documentation or a measurement of one step.
A longer limit, or the same run cut into pieces, gives the same late answer. Do not wait or poll for CI or another process, because that tells you nothing new: do other work or end the turn.
A toolchain or dependency build tests no idea and cannot be made smaller, so it has a longer limit. Run it in the background as: long_build <command>
$command_limit_policy" >&2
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
    printf '%s\n' "long_build did not run this command, because it is not on the list below.
Why: a listed build installs or compiles a toolchain or a dependency. It tests no idea and cannot be made smaller, so a late end delays no correction. A test, a benchmark, a search or a build of the repository's own code does test an idea: if the idea is wrong, the wait and all work built on it are lost. The list is short because each entry can run for $command_limit_build_seconds seconds with no answer.
Next: without long_build, run the smallest case that would still fail if your idea is wrong, or use a different method. The limit there is $command_limit_seconds seconds.
The list, with two speckit-flow steps whose checks have their own bounds:${command_limit_builds}$command_limit_policy" >&2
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
