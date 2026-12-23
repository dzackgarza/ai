# Lean libraries for executable workflow programs: reading notes

These notes record which Lean 4 libraries can carry the workflow programs of
[#158](https://github.com/dzackgarza/ai/issues/158) with the least new code.
Captured 2026-12-23 against `main` at `9e75b247`. The plan that uses them is
[spec-kit/workflows/formal/PLAN.md](../spec-kit/workflows/formal/PLAN.md).

## Finding

The Lean toolchain and one small library cover the library need. No effect
system, transition-system framework or temporal-logic library is necessary: a
pure decision function with a thin `IO` caller is enough. The libraries do not
supply the decisions. A reading of every program against every Lean definition
body found that Lean computes 13 of 325 decision points as the programs compute
them, part of 109 and none of 203. The plan file holds the table for each
program. Most of the work is therefore new Lean definitions and theorems over
the records that the programs use, after the duplicated Python is deleted.

## Evidence

| Need | Candidate | Status | Verdict |
| --- | --- | --- | --- |
| Build, executable targets, pinned dependencies | Lake, in the toolchain | `formal/` has no lakefile; `build.py` compiles each file with `lean -o` | Use |
| JSON in and out with typed records | `Lean.Data.Json`, `deriving FromJson, ToJson` | Checked locally on Lean 4.37.0-rc2; `Evidence.lean` and `Replay.lean` already use it | Use; replaces the pydantic models |
| Subprocesses (`git`, `gh`, `specify`, `openmath-status`) | `IO.Process.output` | Checked locally | Use |
| File lock | `IO.FS.Handle.lock` | Checked locally; replaces `fcntl` | Use |
| Timestamps and deadlines | `Std.Time` | Imports locally | Use |
| Proofs about stateful `do` code | `Std.Do` Hoare triples and the `vcgen` tactic (`import Std.WP`) | Both resolve locally. The [4.37.0-rc2 reference](https://lean-lang.org/doc/reference/4.37.0-rc2/The--mvcgen--tactic/Overview/) says `vcgen` supersedes `mvcgen` | Use only for loops with state; pure functions need ordinary theorems |
| Command-line parsing | [leanprover/lean4-cli](https://github.com/leanprover/lean4-cli) | Tag `v4.37.0` exists; no tag for 4.37.1 | Use, pinned to `v4.37.0` |
| SHA-256 | [etheorem/LeanSha256](https://reservoir.lean-lang.org/@etheorem/LeanSha256) | Pure Lean, version 0.1.0, described as NIST CAVP-validated. Toolchain compatibility not checked | Use if it builds on 4.37.1; otherwise call `sha256sum` |
| YAML | [nasa-jpl/L4YAML](https://nasa-jpl.github.io/L4YAML/) | Pure Lean YAML 1.2.2 | Not needed: the generated definitions can be written as JSON, which YAML 1.2 parsers read |
| Transition systems with SMT and model checking | [verse-lab/veil](https://github.com/verse-lab/veil) | CAV 2025 | Not adopted: `Control`, `Fleet`, `Ordered` and `Supervision` hold the progress proofs of the present models. Reconsider if the 203 new decisions need SMT automation |
| Temporal logic | [LeanLTL](https://arxiv.org/abs/2507.01780), [verse-lab/lentil](https://reservoir.lean-lang.org/@verse-lab/lentil) | ITP 2025; port of coq-tla | Not needed, for the same reason |
| Effects as data | [Verified-zkEVM/PolyFun](https://reservoir.lean-lang.org/@Verified-zkEVM/PolyFun), [palladin/lean-eff](https://github.com/palladin/lean-eff) | Free monads and interaction trees | Not needed: a pure decision function with a thin `IO` caller gives the same separation |
| Past-time runtime monitor | [Causal Past Logic](https://arxiv.org/abs/2605.20923) | Lean 4 proof of monitor correctness; no repository found | Read before the monitor phase; `Replay.lean` is the local base |
| YAML agent workflows in Lean | [Lean4Agent](https://arxiv.org/abs/2606.06523) | Repository announced, not verified as public | No code to reuse yet |

## Local facts that shape the plan

- Lean already emits Python source text for four decision procedures:
  `Ordered.python`, `Recovery.python`, `Supervision.python`, `Cycle.python`.
- 34 shell steps of the definitions load a Python helper by Git blob hash and run
  it with `python3 -c`; 31 of them name blob `6c0191e7`, which is not a file of
  `HEAD`.
- `scripts/speckit-flow` calls the Spec Kit engine at 8 sites. The engine stays
  the interpreter of the generated definitions.
- The laptop and rack run Lean through the `sage-research` container
  (`sage-docker` launchers of `dzackgarza/ai-review-ci`). Its elan home is
  root-owned and holds one toolchain, the Mathlib pin, now 4.37.0-rc2.
  `formal/lean-toolchain` names that toolchain, so each host and CI build the
  same package. When the container moves to a new pin, move
  `formal/lean-toolchain` with it and regenerate.
- An executable that Lake builds in the container links only glibc and runs on
  the host. A trial `flow` that imports `Ordered` and `Lean.Data.Json` is 137 MB
  and takes 0.18 s for one decision.
- The laptop has no `tlapm`.

## Limits

No candidate library was built against the pinned toolchain. Veil, LeanLTL, Lentil and PolyFun
were judged from their descriptions, not from their sources.
