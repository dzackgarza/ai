# workflow-authoring

Write an agent workflow in a small language, see which properties of a library it satisfies, and export it to
[Spec Kit](https://github.com/dzackgarza/spec-kit) and to TLA+. The goal, the research and the design are in
[docs/workflow-authoring-tool.md](../docs/workflow-authoring-tool.md).

The tool audits. A property that is not satisfied is reported with a run that breaks it, and it changes neither the
export nor the exit code. The author proves nothing.

## Install

All commands are run in this directory, in one shell.

1. **Lean 4.36.0.** With [elan](https://github.com/leanprover/elan) there is nothing to do, because it reads
   `lean-toolchain`. Without elan:

   ```bash
   mkdir -p ~/.local/share/lean
   curl -sSfL -o /tmp/lean.zip https://github.com/leanprover/lean4/releases/download/v4.36.0/lean-4.36.0-linux.zip
   unzip -q /tmp/lean.zip -d ~/.local/share/lean
   export PATH=~/.local/share/lean/lean-4.36.0-linux/bin:$PATH
   ```

2. **The tool.** The first build also fetches and builds the model checker
   [Lasso](https://github.com/verse-lab/Lasso).

   ```bash
   lake build
   ```

3. **Spec Kit**, to run an export. It has to be this fork: the exports use steps that Spec Kit itself does not have. The
   commit is the one that the [justfile](../justfile) of this repository installs.

   ```bash
   uv tool install --force specify-cli --from \
     "git+https://github.com/dzackgarza/spec-kit.git@$(sed -n 's/^specify_cli_release := "\(.*\)"/\1/p' ../justfile)"
   export PATH=~/.local/bin:$PATH
   ```

4. **TLC**, only for the second opinion on the verdicts. It needs Java.

   ```bash
   mkdir -p ~/.local/share/tla
   curl -sSfL -o ~/.local/share/tla/tla2tools.jar \
     https://github.com/tlaplus/tlaplus/releases/download/v1.7.4/tla2tools.jar
   echo "936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88 $HOME/.local/share/tla/tla2tools.jar" | sha256sum -c
   ```

## From a file to a finished run

**1. Write the workflow.** The file can be anywhere. Save this as `/tmp/release_note.lean`:

```lean
import WorkflowTool
open WorkflowTool

workflow release_note where
  roles writer, checker, owner
  apart writer from checker
  documents note
  goal note
  steps
    at_most 3 times
      draft: writer writes note
        "Write the release note, or revise it after the last check."
      check: checker judges note accepts ok rejects too_short | wrong
    until check is ok
    if not (check is ok) then
      give_up
    publish: owner answers now | later
    if publish is now then
      ship: writer delivers note
    finish

spec_kit release_note where
  writer is person
  checker is program "test -s \"$WORKFLOW_DOCUMENT\" && echo ok || echo too_short"
  owner is person
  note in "note.md"
```

**2. Audit it.**

```bash
lake exe workflow audit /tmp/release_note.lean
```

```text
release_note
  satisfied       L1 nobody judges a document that they wrote
  satisfied       L10 nothing is delivered before somebody accepted it as it stands
  does not apply  L11 an acceptance does not cover a later change of the work or of its standard
  satisfied       L12 after a rejection, no delivery before a change or a successful appeal
  NOT satisfied   L16 a finished run has delivered every goal
      11 draft; 13 check = ok; 17 publish = later; 20 finish
  satisfied       L16b every run ends by finishing or by giving up
  satisfied       L17 no finish after a loop gave up on rejected work, unless that work is accepted later
```

L16 is a finding: when the owner answers `later`, the run ends as finished although the note was not published.
Whether that is meant is the author's decision, and the workflow can be exported either way.

**3. Export it** to the directory `out/release_note`.

```bash
lake exe workflow export /tmp/release_note.lean out
```

| File | What it is |
|---|---|
| `workflow.yml` | the workflow for Spec Kit |
| `spec-kit-report.md` | who performs each role, how a person answers on the command line, and what Spec Kit does not enforce or shows differently |
| `report.txt` | the audit |
| `runs.json` | runs of the workflow, for the comparison in the next step |
| `tla/` | the workflow as a TLA+ module, with one configuration for each question |

**4. Compare the export with the workflow.** This runs `workflow.yml` in the real engine, once for each run in
`runs.json`, with stand-ins that give the answers of that run. Programs, agents and persons are not called.

```bash
python3 check/spec_kit.py out/release_note
python3 check/tla.py ~/.local/share/tla/tla2tools.jar out/release_note    # optional: TLC answers the same questions
```

**5. Run it**, in the project that the work is about.

```bash
export="$PWD/out/release_note/workflow.yml"
mkdir -p /tmp/project && cd /tmp/project
specify workflow run "$export"
```

At a terminal, each step of a person is a question with the declared results as its options. Without a terminal the run
pauses there. Then the answer is given on the command line. `spec-kit-report.md` lists the inputs and their values. Spec
Kit ignores an input that no step reads, and the run stays paused.

```bash
echo "First release." > note.md
run=$(ls -t .specify/workflows/runs | head -n 1)
specify workflow resume "$run" --input draft_result=done
specify workflow resume "$run" --input publish_result=now
specify workflow resume "$run" --input ship_result=done     # Status: completed
cd "$OLDPWD"
```

`specify workflow status "$run"` names the step that a paused run waits for. A step has the name that the
author gave it, with `-` for `_`. In a later round of a loop the id is longer, such as `limit-reached__loop:draft:1`, and
the input is still `draft_result`. The answers are in
`.specify/workflows/runs/$run/state.json`.

At a terminal, choose an option. Do not close a question with Ctrl-D, because Spec Kit then takes the last option.

## The language

A file starts with `import WorkflowTool` and `open WorkflowTool` and holds any number of workflows and bindings. It is
Lean, so an editor with the Lean extension shows an error at the word that causes it, and `--` starts a comment.

```text
workflow NAME where
  roles ROLE, ROLE, ...
  apart ROLE from ROLE          two roles that are never the same party       (any number)
  documents DOC, DOC, ...
  given DOC by ROLE             a document that exists before the run         (any number)
  goal DOC                      a document that a finished run has delivered  (any number)
  steps
    STEPS
```

The parts stand in this order. A step stands on a line of its own, and indentation shows what belongs to a loop, a list
or a branch.

| Step | Meaning |
|---|---|
| `NAME: ROLE writes DOC` | The role writes or changes the document. |
| `NAME: ROLE writes DOC succeeds A \| B fails C \| D` | The same, with results that say whether it succeeded. After a failed attempt the document counts as possibly changed, so an earlier acceptance no longer covers it, but a rejection still stands. `fails` can be left out. |
| `NAME: ROLE judges DOC accepts A \| B rejects C \| D` | One of the results. The author says which of them accept and which reject. |
| `NAME: ROLE judges DOC against DOC2 accepts ...` | The same, against a standard. |
| `NAME: ROLE judges DOC overruling STEP accepts ...` | An appeal: this judgement decides again what the earlier step judged. `against` comes before `overruling`. |
| `NAME: ROLE answers A \| B` | One of the results of any other question. |
| `NAME: ROLE delivers DOC` | The document leaves the workflow. `succeeds` and `fails` work as with `writes`: a failed delivery delivers nothing. |
| `finish` | The run ends here as finished, also inside a loop or a branch. |
| `give_up` | The run ends here as given up. `NAME: give_up "TEXT"` gives this end a name and says why. Both can be left out. |
| `if CONDITION then` ... `else` ... | `else` can be left out. |
| `at_most N times` ... `until CONDITION` | The body runs at least once and at most N times. The condition is tested after each round. |
| `for_each ITEM at_most N with DOC, DOC` ... | The body runs for each item of a list. Before each item the workflow asks whether there is one more. The documents after `with` exist once for each item, and `with` can be left out. |

- **Conditions** are `STEP is RESULT`, combined with `not`, `and`, `or` and brackets. `STEP` is a step further up in the
  file, and its latest result counts. If it has not run, `STEP is RESULT` is false. A step inside a `for_each` can be
  read by later steps of the same item only.
- **After a loop**, the workflow goes on, also when the maximum was reached. Test the condition again and say what
  happens then, for example with `give_up`.
- **A run that reaches the last line** without `finish` or `give_up` just ends.
- **Results** are separated by `|`, everything else by commas.
- **A text** in quotation marks after a step is the instruction for whoever performs it. No check reads it.
- **Names** consist of letters without accents, digits and `_`. Write a name that is a word of the language or of Lean
  in `«»`, such as `«end»` or `«goal»`. Without them Lean says `unexpected token 'end'; expected identifier`.

## Who performs a role

`spec_kit NAME where` says who performs each role of the workflow `NAME` and where its documents are. It stands after
the workflow, and the audit does not depend on it.

| Line | Meaning |
|---|---|
| `ROLE is person` | A question to a person. This is also what a role without a line gets. |
| `ROLE is program "COMMAND"` | A command for `sh`, run in the project. `timeout N` after it ends the run as failed when a step takes longer than N seconds. |
| `ROLE is agent "INTEGRATION" model "MODEL"` | An agent, through an integration of Spec Kit such as `claude` or `codex`. `model` can be left out. |
| `ITEM is ...` | Who says whether there is one more item, for the `ITEM` of a `for_each`: a person, program or agent that answers `yes` or `no`. |
| `STEP is ...` | Who performs this one step, instead of whoever performs the role. For a step with one result, `json` after the command (before `timeout`) says that the program prints JSON, which Spec Kit then keeps as the output of the step. |
| `DOC is input "QUESTION"` | A `given` document that the person who starts the run types in. Every question and every agent that uses it is shown the text. |
| `more inputs NAME, NAME` | Further inputs of the run, which are recorded and which no step reads. |
| `reject asks again` | Every question to a person also offers `reject`, which keeps the question open. Spec Kit records it, and the workflow does not see it. |
| `title "TEXT"`, `version "TEXT"`, `about "TEXT"` | What Spec Kit shows of the workflow. |
| `DOC in "PATH"` | The file of a document. Spec Kit then records the digest of the file at each step that uses it. For a document of a list, item 2 of `docs/change.md` is `docs/change-2.md`. |

- **A program answers with the last line that it prints**, and that line is one of the declared results. A program that
  signals with its exit code needs a translation: `just test && echo pass || echo fail`. If it exits with an error
  itself, the run fails. For a step with one result (`writes`, `delivers`) what it prints does not matter.
- **A program is told which step it performs** in the variables `WORKFLOW_STEP` (such as `check`, or `task 2: review`
  inside a list), `WORKFLOW_DOCUMENT` (the file of the step's document, if it has one) and `WORKFLOW_RUN` (the id of the
  run).
- **An agent** gets the step, the document, the text of the step and the declared results, and it is asked to end with a
  line that is one of them. An answer that is not declared ends the run as `failed`.
- **Nothing checks who answers.** That two roles are different parties, and that a role is one party for the whole run,
  is up to whoever writes the binding and answers the questions. The export report lists this.

## Reading the report

```text
panel_or
  satisfied       L1 nobody judges a document that they wrote
  satisfied       L10 nothing is delivered before somebody accepted it as it stands
  does not apply  L11 an acceptance does not cover a later change of the work or of its standard
  NOT satisfied   L12 after a rejection, no delivery before a change or a successful appeal
      11 draft; 12 sec = fail; 13 sp = pass; 15 ship; 16 finish
  does not apply  L16 a finished run has delivered every goal
  satisfied       L16b every run ends by finishing or by giving up
  does not apply  L17 no finish after a loop gave up on rejected work, unless that work is accepted later
```

| Verdict | Meaning |
|---|---|
| satisfied | Every run of the workflow satisfies the property. |
| NOT satisfied | The run below the line breaks it. Each entry is the line in the file, the step, and its result. `(...) x 9` is a part that repeats. `if these are the same party: a = b` says that the run breaks the property only if one party stands behind both roles, which `apart a from b` rules out. Where there is one, it is a run with few rounds of the loops and at most two items of the lists. |
| does not apply | No run of the workflow contains what the property speaks about. |
| not finished | There was no answer after the time limit. This says nothing about the workflow. `--seconds N` changes the limit. |

The properties, in detail:

- **L1.** After a party writes a document, that party does not judge the same document later in the run. Supplying it
  with `given` counts as writing. Two roles can be the same party unless the workflow keeps them `apart`.
- **L10.** A document is not delivered before a judgement of that document accepted it, and after each later change it is
  not delivered before a judgement accepts it again.
- **L11.** After a judgement accepted a document, and then the document or the standard that it was judged against is
  written, the document is not delivered before the same role accepts it again. L10 is content with the acceptance of
  anybody, and it does not look at standards.
- **L12.** After a judgement rejects a document, that document is not delivered before it is written again, or before a
  judgement that is declared as `overruling` this one accepts it. The acceptance of another reviewer does not count.
- **L16.** No run reaches `finish` before each document that is declared as a `goal` was delivered. A run that gives up is
  not a finished run. The property does not apply to a workflow that declares no goal, and `panel_or` declares none.
- **L16b.** Every run reaches `finish` or `give_up`. A run that goes past the last line ends without saying how the work
  stands.
- **L17.** A loop ends at its maximum, and the latest result of a judgement that its `until` reads was a rejection. Then
  no `finish` comes before a judgement accepts that same document. The property does not apply to a loop whose `until`
  reads no judgement.

## Size

The time grows with the number of results that a workflow has to remember, not much with the maximum of a loop. The
measured times are in the [design document](../docs/workflow-authoring-tool.md#sizes-in-the-tool). A `for_each`
becomes one copy of its body for each item, so it is what makes an export large: with tens of items, Spec Kit itself
becomes slow.

## Adding a property

An entry of the library is a function from any workflow to formulas. Define it in
[`WorkflowTool/Library.lean`](WorkflowTool/Library.lean) and put it into `library`. No workflow changes, and nothing has
to be proved, because the two theorems in [`WorkflowTool/Run.lean`](WorkflowTool/Run.lean) cover every formula. What
needs care is whether the formula says what the sentence says. So add a column to `tests/expected.txt`, worked out by
hand, with a workflow that satisfies the property, one that breaks it and one to which it does not apply. If the property
speaks of an acceptance or a rejection, say of which document, and add a workflow with two documents.

## Checks

```bash
python3 tests/run.py ~/.local/share/tla/tla2tools.jar    # without the jar, TLC is not asked
```

An export that is to replace a workflow file of this repository is compared with that file first. This plays every run of
`runs.json` through both, and lists what only one of them has:

```bash
python3 check/in_use.py out/writing ../spec-kit/workflows/writing.yml
```

`tests/run.py` compares the report of each test workflow with the one worked out by hand, run each export in Spec Kit, damage
exports on purpose to see that the comparison notices, and ask TLC. They take minutes and are apart from every other check
of this repository.

| Path | Content |
|---|---|
| `WorkflowTool/Object.lean`, `Run.lean` | what a workflow is, what its runs are, and the two theorems |
| `WorkflowTool/Language.lean`, `Binding.lean` | the author's text, and who performs a role |
| `WorkflowTool/Library.lean`, `Audit.lean` | the properties and the report |
| `WorkflowTool/SpecKit.lean`, `Tla.lean`, `Runs.lean` | the back ends, and the runs for the comparison |
| `tla/` | what a run and a property are in TLA+. The same for every workflow. |
| `workflows/` | two examples, and `writing`, which is the workflow for prose of this repository |
| `check/`, `tests/` | the comparisons of an export with its workflow and with a file in use, and the checks of the tool |
