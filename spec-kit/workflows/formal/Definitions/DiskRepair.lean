import Author

namespace OpenMath.Definitions.DiskRepair

def workflow : Workflow := {
  id := "disk-repair",
  name := "Disk repair of a worker",
  version := "4.4.0",
  description := "Measure the shared VM once. Reclaim only owned disposable data and preserve the working research environment.",
  inputs := [
    .required "work_unit",
    .optional "supersedes",
    .optional "block_reason",
    .optional "block_resolution",
    .optional "attribute_result",
    .optional "correct_result"
  ],
  steps := honestly [
    .shell "measure" {
      strict := false,
      json := true,
      timeout := some 1800,
      run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" disk measure 1073741824 80"
    },
    .branch "repair-if-due" (condition! "{{ steps.measure.output.data.due == 'yes' }}") [
      .shell "compiler-before" {
        json := true,
        timeout := some 75,
        env := [
          ("PHASE", "before"),
          ("RUN_ID", "{{ context.run_id }}")
        ],
        run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" disk compilers \"$PHASE\" \"$RUN_ID\""
      },
      .gate "attribute" {
        verdict := "attribute_result",
        first := "attributed",
        conduct := {
          outcomes := [.claim "attributed"],
          writes := ["stores.json"] },
        brief := .text ("Read the measure result in ~/repo/.specify/workflows/disk.json. The two roots describe the whole VM. Use its existing stores, copies and uid directly. Names such as texlive inside versioned sources do not establish duplication. Inspect the writer, actual content, owner and active consumers of each candidate before taking action. Use stores.json only for proposed removals and for unresolved space pressure, with the responsible uid, source and size. Refer to measure for the rest. A shared store or another uid's path belongs to its actual owner. attributed means this project's disposable candidates and any specific outside dependency have been identified. Check compiler-before for each consumer. An unavailable result is an existing installation failure. Preserve the stores and partial downloads and route the exact diagnostic to the environment owner. No cleanup may target a Lean project or any of its inputs.")
      },
      .gate "correct" {
        verdict := "correct_result",
        first := "corrected",
        conduct := {
          outcomes := [.shown "corrected" "floor"],
          writes := ["stores.json"] },
        brief := .text ("Act only on this uid's inactive, proven disposable scratch from completed or superseded work. Use speckit-flow reclaim for linked worktrees. Move disposable files with trash --trash-dir \"$HOME/.local/share/disk-repair-trash/{{ context.run_id }}\". The home trash is on the same filesystem and frees no space. compiler-after checks the compilers while those files can still be restored, and empty-trash then empties that directory. Preserve active and locked paths, repositories, authored sources, swarm records and data. The floor counts trashed bytes only after empty-trash, so stop reclaiming scratch once the free space plus the size of that directory would meet 70% used. Never retire a research image, launcher, toolchain or package tree in this pass. The environment owner alone can consolidate it after verifying the exact image digest, locked revisions and actual consumer commands from every affected project against the replacement with the candidate unavailable. This includes a successful Lean elaboration importing the pinned Mathlib in the assigned project. A stamp or listing is insufficient. Send an unresolved dependency to the existing environment owner by recording the affected uid, failing consumer and path in stores.json once. Record any removal and retained copy there. corrected means the owned disposable work is complete. The next step checks the actual floor.")
      },
      .shell "compiler-after" {
        json := true,
        timeout := some 75,
        env := [
          ("PHASE", "after"),
          ("RUN_ID", "{{ context.run_id }}")
        ],
        run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" disk compilers \"$PHASE\" \"$RUN_ID\""
      },
      .shell "empty-trash" {
        json := true,
        env := [
          ("RUN_ID", "{{ context.run_id }}")
        ],
        run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" disk empty \"$HOME/.local/share/disk-repair-trash/$RUN_ID\""
      },
      .shell "floor" {
        strict := false,
        json := true,
        run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" disk floor 70"
      },
      .branch "floor-not-met" (condition! "{{ steps.floor.output.data.met != 'yes' }}") [
        .halt "floor-not-met-failure" "The disk is more than 70% used after this project removed its duplicates and leftovers; stores.json of this run names the owner of each store that remains" true true
      ] []
    ] []
  ]
}

end OpenMath.Definitions.DiskRepair
