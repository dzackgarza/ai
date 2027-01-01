import Author

namespace OpenMath.Definitions.HourlyGithubImplementation

def workflow : Workflow := {
  id := "hourly-github-implementation",
  name := "Complete one GitHub issue",
  version := "1.1.0",
  description := "Recover, select, execute, verify and settle one complete implementation delivery across repositories",
  promises := [
    {
      says := "The issue selected last was bound, prepared, executed, verified by the program and cleaned up, in this order.",
      about := ["select", "bind", "prepare", "execute", "verify-publication", "cleanup"],
      claim := .every (.printed "verify-publication" "verified" "true") [
        .since "bind" "select",
        .since "prepare" "bind",
        .since "execute" "prepare",
        .since "verify-publication" "execute",
        .since "cleanup" "verify-publication"]
    }
  ],
  inputs := [
    .required "work_unit" "Unique scheduled implementation assignment identity",
    .optional "supersedes",
    .optional "resume_context" "work.json",
    .optional "block_reason",
    .optional "block_resolution",
    .optional "recover_result",
    .optional "select_result",
    .optional "prepare_result",
    .optional "execute_result",
    .optional "retain_result",
    .optional "cleanup_result",
    .optional "reselect_result",
    .optional "repair_verification_result"
  ],
  steps := honestly [
    .gate "recover" {
      verdict := "recover_result",
      first := "ready",
      conduct := {
        outcomes := [.claim "ready"],
        writes := ["request.jsonl", "work.json"] },
      brief := .text ("Recover the actual implementation assignment on rack. Claim the scheduled message's unique Core2 workstream before ordinary connector calls; use its returned ID throughout. Read the shared runbook, the authenticated GitHub identity and ~/.local/state/hourly-pr-review/state.json. Record the original acceptance standard in this native run's private request.jsonl and actual current evidence in work.json. Recover unfinished implementation-owned child runs/checkouts and explicit transfers (owner=implementation with repair_issue and blocked_pr); verify live records, heads, dependencies and ownership. Skip reviewer-owned repairs and active authors. Recheck the exact prerequisite of previously blocked work; an unchanged unavailable credential, reviewer or service does not monopolize subsequent runs. Check available disk and required tools; use the existing safe cleanup and environment owners for genuine resource failures. Preserve unrelated work. Recover valid evidence and native occurrences; do not recreate plans, rerun unchanged tests or discard valid local commits. The goal is one complete tested non-draft closure-ready PR or transferred repair, not discovery or an audit. Advance ready after this check; block only if the entire assignment has an actual unmet dependency.")
    },
    .loop "attempts" (condition! "{{ steps.select.output.choice == 'selected' and (steps.bind.output.data.ready != true or (steps.bind.output.data.ready == true and steps.retain.output.choice == 'deferred' and (steps.prepare.output.choice == 'blocked' or (steps.prepare.output.choice == 'prepared' and steps.execute.output.choice == 'blocked')))) }}") 100 [
      .gate "select" {
        verdict := "select_result",
        first := "selected",
        alternatives := ["exhausted"],
        conduct := {
          outcomes := [.noted "selected" "bind" ["assignment.json"] .route, .setback "exhausted"],
          writes := ["assignment.json", "work.json"] },
        brief := .text ("Select one actionable existing issue, prioritizing verified explicit transfers and genuinely owned unfinished work whose blocker can be resolved. Discover all authenticated writable nonarchived repositories; use actual substantive landed work in the preceding 14 days and longer history or explicit owner direction to establish ongoing development. Maintenance, audit, CI, scaffold churn and isolated fixes by recurring workers do not reactivate a dormant project. Reuse previous evidence until its relevant inputs change. Among active projects follow their actual issue-tree/Spec Kit order and dependencies. Prefer bounded relevant defects with concrete acceptance. Read the selected complete issue, comments, related PRs/branches/claims, repository rules and governing artifacts. Do not duplicate active work or select a fragment of a larger issue. Do not demand advance certainty of implementation success. Select promptly when the first suitable issue is established. Write assignment.json in this run directory with issue (canonical GitHub issue URL), mode (fresh, owned or transfer), base (required integration branch), and existing_pr (canonical URL or null); for transfer also supply blocked_pr (canonical URL). Use the original shared state to establish ownership. The next shell step binds live GitHub evidence. Return selected; if there truly is no actionable candidate, record concrete exclusion evidence in work.json and return exhausted, which is a failed run, never a delivery.")
      },
      .branch "selected-issue" (condition! "{{ steps.select.output.choice == 'selected' }}") [
        .shell "bind" {
          json := true,
          timeout := some 60,
          env := [
            ("HOURLY_RUN_ID", "{{ context.run_id }}")
          ],
          run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" hourly bind \"$HOURLY_RUN_ID\""
        },
        .branch "invalid-binding" (condition! "{{ steps.bind.output.data.ready != true }}") [
          .gate "reselect" {
            verdict := "reselect_result",
            first := "retry",
            conduct := {
              outcomes := [.route "retry"],
              writes := ["work.json"] },
            brief := .text ("Read bind output and correct the actual invalid assignment or choose another eligible issue. Do not retry an unchanged rejected candidate. Record the exact reason and next action in work.json. Return retry to the selection gate.")
          }
        ] [],
        .branch "bound-issue" (condition! "{{ steps.bind.output.data.ready == true }}") [
          .gate "prepare" {
            verdict := "prepare_result",
            first := "prepared",
            alternatives := ["blocked"],
            conduct := {
              outcomes := [.claim "prepared", .setback "blocked"],
              writes := ["work.json"] },
            brief := .text ("Use the bound issue and integration branch from bind. Claim the exact issue by its repository convention and coordinate the existing PR branch for an explicit transfer. Use an isolated checkout in an approved directory, retaining an existing valid owned checkout when present; never touch another worker's dirty tree. Start or recover its actual native work-unit workflow (owner-sdd, writing, or an authentically assigned research-task as the repository requires). Follow the global trivial-task exception only where it genuinely applies. Record the checkout, exact baseline, native run and occurrence and claim in work.json and the existing shared ownership state. Preserve the original acceptance. Resolve actual tool/environment failures; if an external prerequisite still prevents preparation, return blocked with the exact attempted command and evidence. No code changes before the governing work-unit intake and required reproduction. Advance prepared only after the actual executable route is ready.")
          },
          .branch "execute-prepared" (condition! "{{ steps.prepare.output.choice == 'prepared' }}") [
            .loop "submission-loop" (condition! "{{ steps.execute.output.choice == 'submitted' and steps.verify-publication.output.data.verified != true }}") 10 [
              .gate "execute" {
                verdict := "execute_result",
                first := "submitted",
                alternatives := ["blocked"],
                conduct := {
                  outcomes := [.noted "submitted" "verify-publication" ["delivery.json"],
                    .setback "blocked"],
                  writes := ["delivery.json"] },
                brief := .text ("Execute the complete bound issue in its owning checkout through its current native work-unit run, from the next actual stage through verified delivery. Establish the original defect or acceptance witness, implement the complete fix, run focused red/green and required acceptance, obtain required genuine independent review, and correct real failures. Distinguish an attributable failure from a verified unchanged baseline failure; resolve every failure required by the issue. Reuse valid review and test evidence. Repair setup, resource or review prerequisites at their actual owner when authorized; never weaken checks or invent a verdict. Do not abandon a candidate on a speculative difficulty, unrelated audit, or untried dependency. Continue on the bound issue rather than searching again. Recheck actual PR/base/head/claims and publish the complete tested contribution on a non-force topic branch with a non-draft PR and closing reference. A verified transfer uses its agreed existing PR or linked repair PR, with the new head recorded on the repair issue. No merge, auto-merge, direct integration push or self-closure. Once the owning workflow has verified delivery, write delivery.json in this run directory with pr (canonical URL), head (exact tested SHA), checkout (absolute path), native_runs (completed owning run IDs), and evidence (actual test/review locator); use trivial_reason only for the authorized trivial exception and an empty native_runs list. Return submitted. If verification rejected a prior submission, repair the actual missing condition here. Return blocked only for a demonstrated external dependency or failed implementation which cannot be resolved within this run; retain its actual evidence and native state. Do not publish incomplete fresh PRs.")
              },
              .branch "submitted-delivery" (condition! "{{ steps.execute.output.choice == 'submitted' }}") [
                .shell "verify-publication" {
                  json := true,
                  timeout := some 60,
                  env := [
                    ("HOURLY_RUN_ID", "{{ context.run_id }}")
                  ],
                  run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" hourly verify \"$HOURLY_RUN_ID\""
                },
                .branch "invalid-delivery" (condition! "{{ steps.verify-publication.output.data.verified != true }}") [
                  .gate "repair-verification" {
                    verdict := "repair_verification_result",
                    first := "retry",
                    conduct := { outcomes := [.route "retry"] },
                    brief := .text ("Read verify-publication output. Identify and correct the specific missing delivery evidence or actual defect in the owning work-unit workflow. Retain the tested checkout. Return retry to execution, not to issue selection. An actual external dependency may be deferred through execute; never mark delivery verified on prose.")
                  }
                ] []
              ] []
            ]
          ] [],
          .branch "defer-blocked" (condition! "{{ steps.prepare.output.choice == 'blocked' or (steps.prepare.output.choice == 'prepared' and steps.execute.output.choice == 'blocked') or (steps.prepare.output.choice == 'prepared' and steps.execute.output.choice == 'submitted' and steps.verify-publication.output.data.verified != true) }}") [
            .gate "retain" {
              verdict := "retain_result",
              first := "deferred",
              conduct := { outcomes := [.setback "deferred"] },
              brief := .text ("The bound issue has a demonstrated blocker, or its submitted delivery did not pass verify-publication in any round. For such a delivery record the last output of verify-publication and what it still misses. Record the actual failing command or unmet dependency, evidence and precise condition for resumption at the existing child run and shared ownership record. Preserve viable commits, review/test evidence and the resumable checkout; remove only disposable run-owned resources and release the exclusive issue claim when deferring. No partial PR, no new administrative issue, no deletion of viable work to start over. A non-actionable blocked item does not prevent selection of another eligible issue. Return deferred and continue selection in this same native run.")
            },
            .shell "remember-deferred" {
              json := true,
              timeout := some 60,
              env := [
                ("HOURLY_RUN_ID", "{{ context.run_id }}")
              ],
              run := "\"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow\" hourly defer \"$HOURLY_RUN_ID\""
            }
          ] [],
          .branch "settle-delivery" (condition! "{{ steps.prepare.output.choice == 'prepared' and steps.execute.output.choice == 'submitted' and steps.verify-publication.output.data.verified == true }}") [
            .gate "cleanup" {
              verdict := "cleanup_result",
              first := "cleaned",
              conduct := {
                outcomes := [.claim "cleaned"],
                writes := ["work.json"] },
              brief := .text ("The shell guard has verified the exact tested non-draft GitHub delivery for the bound issue. Release only this worker's issue/branch claim, clean its disposable isolated checkout and scratch files after verifying remote persistence, preserve the remote branch and unrelated work, and update the existing shared ownership state atomically under its established lock. For a transferred repair, hand the actual tested new head back to the reviewer; leave merge and closure to the maintainer. Record the verified PR, SHA, tests and cleanup in work.json. Return cleaned only after the actual checks; then release the Core2 workstream and report the verified outcome. Do not count an incomplete or draft PR as delivery.")
            }
          ] []
        ] []
      ] []
    ],
    .branch "incomplete" (condition! "{{ not (steps.select.output.choice == 'selected' and steps.bind.output.data.ready == true and steps.prepare.output.choice == 'prepared' and steps.execute.output.choice == 'submitted' and steps.verify-publication.output.data.verified == true and steps.cleanup.output.choice == 'cleaned') }}") [
      .halt "hourly-delivery-not-complete" "No verified closure-ready delivery; preserve the unresolved native work and evidence" true true
    ] []
  ]
}

end OpenMath.Definitions.HourlyGithubImplementation
