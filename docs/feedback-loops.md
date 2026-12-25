# Feedback loops

The total cost of a correct result is the number of feedback loops multiplied by the
time of each loop. A stronger check needs fewer loops, but each loop is longer. A weaker
check gives shorter loops, but more of them, because each one says less about whether the
idea is correct. When the check is too strong, the time of each loop dominates the cost.
When the check is too weak, the number of loops dominates it.

Before a run, estimate both factors and select the check with the lowest product. The
time of a loop can be measured. The number of loops that a weak check will cost is a
guess, so call it a guess. A very long loop usually means that the feedback is not built
from minimal proofs that the idea is correct.

To shorten a long loop:

1. Divide the idea into separate claims.
2. For each claim, find the smallest nontrivial case that fails if the claim is wrong.
3. Run that case. If the repository has `specs/000-feedback-loop/spec.md`, use the focused
   recipe that it names.
4. Run the full suite, such as parity with upstream fixtures, after the code is complete.

**CI runs.** A run that each push starts is a feedback loop, so the same cost applies. To
shorten it, first replace long tests with smaller proofs of the same claims. Move long work
that is really necessary to a separate workflow that runs on a schedule and that no push
starts. No change then waits for it.

**Polling.** Do not sleep, watch or poll for CI, a long command or another agent, because
a wait adds time and no information. Read the state once, then do work that does not need
the result, or end the turn.

**Toolchain and dependency builds.** These builds test no claim, so they are not feedback
loops. Run one only when the focused check needs it, once for each change of its inputs,
in the background, as `long_build <command>`.
[command-limit.sh](../hooks/command-limit.sh) lists the commands that `long_build` accepts.
