import Author

namespace OpenMath.Definitions.ResearchPlan

def workflow : Workflow := {
  id := "research-plan",
  name := "Plan an authorized research feature",
  version := "3.1.1",
  description := "Mathematical statement and definition work releases an independently reviewed, native-checked and published proposition to a separate proof workflow; other domains retain existing planning.",
  required := [
    ("mathematical-statement-route", ["bind-lean-statement", "formalize-statement", "check-lean-statement", "check-premises", "await-statement-review", "review-statement", "verify-statement-publication", "record-proof-assignment"])
  ],
  research := true,
  inputs := [
    .required "work_unit",
    .optional "supersedes",
    .required "feature_directory",
    .choice "domain" ["mathematical-research", "lean-formalization", "mathematical-computation", "qual-corpus", "lattice-records", "research-contract", "research-infrastructure", "software"],
    .optional "block_reason",
    .optional "block_resolution",
    .optional "intake_result",
    .optional "design_result",
    .optional "await_design_review_result",
    .optional "specify_result",
    .optional "await_spec_review_result",
    .optional "prepare_tasks_result",
    .optional "await_plan_review_result",
    .optional "publish_plan_result",
    .required "plan_authority",
    .required "allocation",
    .optional "task_ids",
    .optional "plan_revision",
    .optional "lean_project",
    .optional "statement_module",
    .optional "proposition",
    .optional "formalize_statement_result",
    .optional "await_statement_review_result",
    .optional "publish_statement_result"
  ],
  steps := [
    .branch "mathematical-statement-route" (condition! "{{ inputs.domain == 'mathematical-research' or inputs.domain == 'lean-formalization' or inputs.domain == 'mathematical-computation' or inputs.domain == 'qual-corpus' or inputs.domain == 'lattice-records' or inputs.domain == 'research-contract' }}") [
      .shell "capture-mathematical-plan" {
        json := true,
        timeout := some 120,
        env := [
          ("REVIEW_RUN_ID", "{{ context.run_id }}"),
          ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
          ("REVIEW_ROLE", "planner"),
          ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
          ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
          ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
          ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
          ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
          ("REVIEW_ALLOCATION", "{{ inputs.allocation }}"),
          ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
          ("REVIEW_PLAN", "{{ inputs.plan_revision }}")
        ],
        run := "set -eu\n" ++
          "\n" ++
          "helper=\"$(git -C \"$HOME/ai\" cat-file blob 6c0191e78d0ed68e2b3031c6794590d5e016a4e2)\"\n" ++
          "\n" ++
          "printf '%s\\n' \"$helper\" | PYTHONPATH=\"$HOME/ai/scripts\" uv run --no-project - capture \"$REVIEW_RUN_ID\""
      },
      .shell "bind-lean-statement" {
        json := true,
        timeout := some 120,
        env := [
          ("NATIVE_RUN_ID", "{{ context.run_id }}")
        ],
        run := "set -eu\n" ++
          "\"$HOME/ai/scripts/speckit-flow\" statement-inputs \"$NATIVE_RUN_ID\""
      },
      .loop "statement-fidelity" (condition! "{{ steps.review-statement.output.data.verdict != 'accepted' }}") 5 [
        .gate "formalize-statement" {
          verdict := "formalize_statement_result",
          first := "submitted",
          recovery := true,
          brief := .start ("Start by opening the assigned primary statement and the bound Lean project. Work on the first\n" ++
              "missing definition or declaration now. Keep this gate open while working on your own definitions\n" ++
              "or awaiting an assigned construction. A native block disables the child's binding and verification.\n" ++
              "Use it only for a genuine external obstacle. Define local prerequisites in the statement module\n" ++
              "yourself. Delegate only to a separate importable module. Before delegating, record it in this run's\n" ++
              "premises.json under constructions, keyed by fully qualified declaration. Give module, source locator\n" ++
              "(source), complete Lean type (type) and exact consuming expression (consumer). Use an empty object\n" ++
              "for constructions only when nothing was delegated. Preserve the assignments when recording premises.\n" ++
              "For each prerequisite start `") "statement-construction" (" construction:{{ context.run_id }}:Module:Declaration` here, with its real module and fully qualified declaration.\n" ++
              "The planning authority remains this statement assignment. Use that workflow for every construction\n" ++
              "assigned to a swarm. Check its publication, import it and use it in the actual proposition. The\n" ++
              "native consumer check rejects unfinished or unused constructions. This is the statement and\n" ++
              "definition workflow for the exact ordered tasks {{ inputs.task_ids }} at approved assignment {{ inputs.plan_revision }}. Read and preserve the complete original request, actual source statements\n" ++
              "and every assigned requirement in the existing native work context. Use speckit-specify,\n" ++
              "speckit-plan and speckit-tasks in mathematical statement mode. Define the literal proposition {{ steps.bind-lean-statement.output.data.proposition }} in {{ steps.bind-lean-statement.output.data.statement_module }} at {{ steps.bind-lean-statement.output.data.project }}. Preserve every hypothesis, quantifier, map,\n" ++
              "structure and universal property; use existing semantic definitions and actual library declarations.\n" ++
              "Discover available Lean agent tools from their real help and repository instructions, and use\n" ++
              "library retrieval before creating definitions. Apply steps 1 to 3 of the section Proof discovery in\n" ++
              "opencode/skills/mathematics/research/research.md to the definitions and the statement: read the\n" ++
              "actual sources and formalizations, and check them before reuse. Read\n" ++
              "opencode/skills/mathematics/research/references/statement-fidelity.md; apply SOURCE003, SOURCE007,\n" ++
              "SOURCE011 and DEF-51 when reconstructing the assigned source and its defining objects. Read the\n" ++
              "Literature Links procedure in $HOME/ai/spec-kit/workflows/README.md#literature-links. Search\n" ++
              "existing annotations by the exact source work, numbered result and declaration; resolve each\n" ++
              "relevant endpoint and compare the actual mathematics before defining P. Record useful\n" ++
              "correspondences in the existing source context, not in the independent reviewer briefing. A match\n" ++
              "may guide definition reuse but does not establish a proof of P. Ground tool choice in the installed\n" ++
              "interfaces, including the effective Google formal-papers agent workflow. Do not replace the intended\n" ++
              "mathematics by a prose verdict, record of desired conclusions, chosen weaker statement, missing-case\n" ++
              "assumption or new axiom. Cover the whole assigned task set. This workflow defines P and its\n" ++
              "prerequisites; it does not attempt the proof or disproof. Commit attributable source as required,\n" ++
              "preserve unrelated work, and record actual source/library locators, commands and feature-repository\n" ++
              "commits in the existing native context. The next native step must compile and check the actual\n" ++
              "proposition before the independent fidelity review. Submit only when that concrete definition is\n" ++
              "ready. Write premises.json in this run's directory with the key premises: an array, empty when P\n" ++
              "uses no outside result. Each entry names one hypothesis of P that a proof may use without proving\n" ++
              "it, with its basis. For basis citation give hypothesis, source (the repository-relative path of the\n" ++
              "source text), locator (numbered statement and page) and quote (the statement, copied from that\n" ++
              "source). For basis certificate give hypothesis, command (an argument array that prints the\n" ++
              "certificate) and sha256 (the digest of that output). The next check finds each quote in its source\n" ++
              "and runs each command again.")
        },
        .shell "retain-statement-request" {
          json := true,
          timeout := some 120,
          env := [
            ("REVIEW_RUN_ID", "{{ context.run_id }}"),
            ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
            ("REVIEW_ROLE", "planner"),
            ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
            ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
            ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
            ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
            ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
            ("REVIEW_ALLOCATION", "{{ inputs.allocation }}"),
            ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
            ("REVIEW_PLAN", "{{ inputs.plan_revision }}")
          ],
          run := "set -eu\n" ++
            "\n" ++
            "helper=\"$(git -C \"$HOME/ai\" cat-file blob 6c0191e78d0ed68e2b3031c6794590d5e016a4e2)\"\n" ++
            "\n" ++
            "printf '%s\\n' \"$helper\" | PYTHONPATH=\"$HOME/ai/scripts\" uv run --no-project - freeze \"$REVIEW_RUN_ID\""
        },
        .shell "check-lean-statement" {
          json := true,
          timeout := some 600,
          env := [
            ("NATIVE_RUN_ID", "{{ context.run_id }}"),
            ("LEAN_PROJECT", "{{ steps.bind-lean-statement.output.data.project }}"),
            ("LEAN_MODULE", "{{ steps.bind-lean-statement.output.data.statement_module }}"),
            ("LEAN_PROPOSITION", "{{ steps.bind-lean-statement.output.data.proposition }}")
          ],
          run := "set -eu\n" ++
            "\"$HOME/ai/scripts/prepare-lean-statement\" --project \"$LEAN_PROJECT\" --statement-module \"$LEAN_MODULE\" --proposition \"$LEAN_PROPOSITION\" --output \"$PWD/.specify/workflows/runs/$NATIVE_RUN_ID/lean-statement\"\n" ++
            "PYTHONPATH=\"$HOME/ai/scripts\" uv run --no-project --python 3.14 --with 'pydantic>=2' - <<'PYTHON'\n" ++
            "import json, os, runpy, subprocess\n" ++
            "from pathlib import Path\n" ++
            "parent = os.environ[\"NATIVE_RUN_ID\"]\n" ++
            "project = Path(os.environ[\"LEAN_PROJECT\"])\n" ++
            "runs = Path(\".specify/workflows/runs\")\n" ++
            "rejected = runpy.run_path(str(Path.home() / \"ai/scripts/speckit-flow\"))[\"rejected_self_reference\"]\n" ++
            "parents = {parent: json.loads((runs / parent / \"state.json\").read_text())}\n" ++
            "assigned = json.loads((runs / parent / \"premises.json\").read_text())[\"constructions\"]\n" ++
            "if not isinstance(assigned, dict):\n" ++
            "    raise SystemExit(\"Expected the constructions keyed by declaration\")\n" ++
            "required = set()\n" ++
            "for path in runs.glob(\"*/state.json\"):\n" ++
            "    child = json.loads(path.read_text())\n" ++
            "    if child[\"workflow_id\"] != \"statement-construction\" or not child[\"inputs\"][\"work_unit\"].startswith(\"construction:\" + parent + \":\"):\n" ++
            "        continue\n" ++
            "    if rejected(child, parents):\n" ++
            "        continue\n" ++
            "    if child[\"status\"] != \"completed\":\n" ++
            "        raise SystemExit(\"Finish the assigned construction \" + child[\"run_id\"])\n" ++
            "    artifact = child[\"step_results\"][\"verify-construction\"][\"output\"][\"data\"]\n" ++
            "    if not artifact[\"verified\"] or Path(artifact[\"project\"]) != project:\n" ++
            "        raise SystemExit(\"Unpublished construction \" + child[\"run_id\"])\n" ++
            "    subprocess.run([\"git\", \"merge-base\", \"--is-ancestor\", artifact[\"revision\"], \"HEAD\"], cwd=project, check=True)\n" ++
            "    frozen = child[\"step_results\"][\"bind-parent\"][\"output\"][\"data\"]\n" ++
            "    name = frozen[\"name\"]\n" ++
            "    if frozen[\"target\"] != os.environ[\"LEAN_PROPOSITION\"] or frozen[\"assignment\"] != assigned.get(name):\n" ++
            "        raise SystemExit(\"Construction does not match the statement assignment: \" + name)\n" ++
            "    required.add(name)\n" ++
            "if required != set(assigned):\n" ++
            "    raise SystemExit(\"Missing checked construction: \" + \", \".join(sorted(set(assigned) - required)))\n" ++
            "if required:\n" ++
            "    export = runs / parent / \"lean-statement/statement.ndjson\"\n" ++
            "    names = {0: \"\"}\n" ++
            "    unused = set(required)\n" ++
            "    with export.open() as stream:\n" ++
            "        for line in stream:\n" ++
            "            row = json.loads(line)\n" ++
            "            if \"in\" in row and \"str\" in row:\n" ++
            "                part = row[\"str\"]\n" ++
            "                prefix = names.get(part[\"pre\"])\n" ++
            "                if prefix is not None:\n" ++
            "                    names[row[\"in\"]] = (prefix + \".\" if prefix else \"\") + part[\"str\"]\n" ++
            "            for key in (\"def\", \"opaque\", \"thm\"):\n" ++
            "                if key in row:\n" ++
            "                    unused.discard(names.get(row[key][\"name\"]))\n" ++
            "            for item in row.get(\"inductive\", {}).get(\"types\", []):\n" ++
            "                unused.discard(names.get(item[\"name\"]))\n" ++
            "    if unused:\n" ++
            "        raise SystemExit(\"Missing from the checked proposition's dependency export: \" + \", \".join(sorted(unused)))\n" ++
            "PYTHON"
        },
        .shell "check-premises" {
          json := true,
          timeout := some 600,
          env := [
            ("REVIEW_RUN_ID", "{{ context.run_id }}"),
            ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
            ("REVIEW_ROLE", "planner"),
            ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
            ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
            ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
            ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
            ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
            ("REVIEW_ALLOCATION", "{{ inputs.allocation }}"),
            ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
            ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
            ("REVIEW_ORIGINAL_SHA", "{{ steps.retain-statement-request.output.data.sha256 }}"),
            ("REVIEW_WORKFLOW_REVISION", "{{ steps.capture-mathematical-plan.output.data.workflow_revision }}")
          ],
          run := "set -eu\n" ++
            "\n" ++
            "helper=\"$(git -C \"$HOME/ai\" cat-file blob 6c0191e78d0ed68e2b3031c6794590d5e016a4e2)\"\n" ++
            "\n" ++
            "printf '%s\\n' \"$helper\" | PYTHONPATH=\"$HOME/ai/scripts\" uv run --no-project - premises \"$REVIEW_RUN_ID\""
        },
        .shell "prepare-statement-review" {
          json := true,
          timeout := some 120,
          env := [
            ("REVIEW_RUN_ID", "{{ context.run_id }}"),
            ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
            ("REVIEW_ROLE", "planner"),
            ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
            ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
            ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
            ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
            ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
            ("REVIEW_ALLOCATION", "{{ inputs.allocation }}"),
            ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
            ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
            ("REVIEW_ORIGINAL_SHA", "{{ steps.retain-statement-request.output.data.sha256 }}"),
            ("REVIEW_WORKFLOW_REVISION", "{{ steps.capture-mathematical-plan.output.data.workflow_revision }}")
          ],
          run := "set -eu\n" ++
            "\n" ++
            "helper=\"$(git -C \"$HOME/ai\" cat-file blob 6c0191e78d0ed68e2b3031c6794590d5e016a4e2)\"\n" ++
            "\n" ++
            "printf '%s\\n' \"$helper\" | PYTHONPATH=\"$HOME/ai/scripts\" uv run --no-project - prepare \"$REVIEW_RUN_ID\" statement"
        },
        .gate "await-statement-review" {
          verdict := "await_statement_review_result",
          first := "reviewed",
          brief := .start ("The candidate is frozen at {{ steps.prepare-statement-review.output.data.directory }}. A fresh independent reviewer dispatched under Reviewer invocation in the runbook runs the review in this checkout. Give it this command and nothing else: ") "review" (" --request {{ steps.prepare-statement-review.output.data.directory }} review:{{ steps.prepare-statement-review.output.data.directory }} . Do not state the task, your reasoning or your conclusions to it. Its run writes policies.json, reconstruction.md, findings.json, verdict.json and receipt.json into that directory. Advance received when receipt.json exists. The next step reads the verdict; you do not choose it. The review compares P, its definitions and premises.json with the original assignment and its sources; it does no proof work.")
        },
        .shell "review-statement" {
          json := true,
          timeout := some 120,
          env := [
            ("REVIEW_RUN_ID", "{{ context.run_id }}"),
            ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
            ("REVIEW_ROLE", "planner"),
            ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
            ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
            ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
            ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
            ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
            ("REVIEW_ALLOCATION", "{{ inputs.allocation }}"),
            ("REVIEW_TASKS", "{{ inputs.task_ids }}"),
            ("REVIEW_PLAN", "{{ inputs.plan_revision }}"),
            ("REVIEW_DIRECTORY", "{{ steps.prepare-statement-review.output.data.directory }}"),
            ("REVIEW_REQUEST_SHA", "{{ steps.prepare-statement-review.output.data.request_sha256 }}"),
            ("REVIEW_PHASE", "statement")
          ],
          run := "set -eu\n" ++
            "\n" ++
            "helper=\"$(git -C \"$HOME/ai\" cat-file blob 6c0191e78d0ed68e2b3031c6794590d5e016a4e2)\"\n" ++
            "\n" ++
            "printf '%s\\n' \"$helper\" | PYTHONPATH=\"$HOME/ai/scripts\" uv run --no-project - consume \"$REVIEW_DIRECTORY\""
        }
      ],
      .branch "require-reviewed-statement" (condition! "{{ steps.review-statement.output.data.verdict != 'accepted' }}") [
        .halt "statement-not-accepted" "The original mathematical statement has not passed independent fidelity review" true false
      ] [],
      .gate "publish-statement" {
        verdict := "publish_statement_result",
        first := "submitted",
        brief := .text ("Publish the exact independently reviewed Lean statement and its owned source dependencies at the lean-categories owner on origin/main. Preserve the reviewed proposition and definitions. Commit the actual source and project inputs, including the actual dependency manifest, and publish through the repository's authorized contribution path. Apply the Literature Links publication procedure to the source units and definitions just accepted by statement review. Publish their correspondence annotations at their existing mathematical owner, with the actual committed Lean revision and no claim that an unproved P is proved. Apply Research preservation in AGENTS.global.md and the runbook Durable context and attributable work to the established source findings, definition comparisons and mathematical obstructions from this assignment. Preserve them in their maintained source owners, not solely in the issue or private run. Do not substitute a status document or a review receipt for the Lean source. The next native step recompiles committed source privately, compares its export with the reviewed proposition and verifies actual main reachability. The completed producer's reviewed exports will be the unchanged input to the separate proof/disproof workflow. Write proof.json in .specify/workflows/runs/{{ context.run_id }}/ with exactly two strings, solution_module (the Lean module in this project where the proof author will define theorem result for P or Not P) and budget (the permitted number of submitted candidates, 1 through 20). Preserve the original assignment. If validation fails, correct that file and resume this run.")
      },
      .shell "verify-statement-publication" {
        json := true,
        timeout := some 600,
        env := [
          ("NATIVE_RUN_ID", "{{ context.run_id }}")
        ],
        run := "set -eu\n" ++
          "\"$HOME/ai/scripts/speckit-flow\" statement-publication \"$NATIVE_RUN_ID\""
      },
      .shell "record-proof-assignment" {
        json := true,
        timeout := some 120,
        env := [
          ("NATIVE_RUN_ID", "{{ context.run_id }}")
        ],
        run := "\"$HOME/ai/scripts/speckit-flow\" proof-assignment \"$NATIVE_RUN_ID\""
      }
    ] [
      .shell "capture-baseline" {
        json := true,
        timeout := some 120,
        env := [
          ("REVIEW_RUN_ID", "{{ context.run_id }}"),
          ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
          ("REVIEW_ROLE", "planner"),
          ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
          ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
          ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
          ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
          ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
          ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
        ],
        run := "set -eu\n" ++
          "helper=\"$(git -C \"$HOME/ai\" cat-file blob 6c0191e78d0ed68e2b3031c6794590d5e016a4e2)\"\n" ++
          "python3 -c \"$helper\" capture \"$REVIEW_RUN_ID\""
      },
      .gate "intake" {
        verdict := "intake_result",
        first := "grounded",
        brief := .text ("Separate authorized planner for {{ inputs.feature_directory }} ({{ inputs.domain }}). Read the separately authorized original planning assignment, actual constitution, existing spec, plan, tasks, task order, issue and primary sources; record the original request and source locators in private request.md before editing. Preserve predecessor evidence and all original requirements. If existing approved tasks are ready, the allocator uses them directly rather than assigning planning. Planning changes only its assigned artifacts and existing ordering authority. Set SPECIFY_FEATURE_DIRECTORY to the bound feature_directory and SPECIFY_FEATURE_NO_PERSIST=1 for every native planning command; never let the active feature pointer choose a different feature.")
      },
      .shell "freeze-request" {
        json := true,
        timeout := some 120,
        env := [
          ("REVIEW_RUN_ID", "{{ context.run_id }}"),
          ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
          ("REVIEW_ROLE", "planner"),
          ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
          ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
          ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
          ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
          ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
          ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
        ],
        run := "set -eu\n" ++
          "helper=\"$(git -C \"$HOME/ai\" cat-file blob 6c0191e78d0ed68e2b3031c6794590d5e016a4e2)\"\n" ++
          "python3 -c \"$helper\" freeze \"$REVIEW_RUN_ID\""
      },
      .loop "planning-loop" (condition! "{{ not (((steps.review-new-design.output.condition_result == false and steps.design.output.choice == 'retained') or (steps.review-new-design.output.condition_result == true and steps.review-design.output.data.verdict == 'accepted')) and ((steps.review-new-spec.output.condition_result == false and steps.specify.output.choice == 'retained') or (steps.review-new-spec.output.condition_result == true and steps.review-spec.output.data.verdict == 'accepted')) and steps.review-plan.output.data.verdict == 'accepted' and (steps.publish-plan.output.choice == 'submitted' and steps.verify-plan-publication.output.data.verified == true)) }}") 5 [
        .loop "design-loop" (condition! "{{ not ((steps.review-new-design.output.condition_result == false and steps.design.output.choice == 'retained') or (steps.review-new-design.output.condition_result == true and steps.review-design.output.data.verdict == 'accepted')) }}") 5 [
          .gate "design" {
            verdict := "design_result",
            first := "retained",
            alternatives := ["submitted"],
            brief := .text ("Separate authorized planner for {{ inputs.feature_directory }} ({{ inputs.domain }}). Read the original owner requirement, source authority, applicable domain planning standard and existing accepted design. For new/changed design perform the actual source/ordinary-use/prior-art and mathematical design work in the feature's research/design artifacts. Retain a sound unchanged previously reviewed design with its actual review locator; do not redo it for a task-only repair. An outstanding redesign or repair_design verdict, or a design-review repair finding, invalidates prior acceptance of that design. Correct the actual design and submit it for independent review; retained does not release a rejected design. No product implementation. Record only attributable commits, in history order, one SHA per line in this native run's commits.txt (empty only for an evidence-only deliverable). Record exact source and check locators in work.md. Commit the actual candidate before requesting review. Preserve unrelated dirty work, earlier accepted evidence and actual checkpoints.")
          },
          .branch "review-new-design" (condition! "{{ steps.design.output.choice == 'submitted' or steps.review-design.output.data.verdict == 'repair' or steps.review-spec.output.data.verdict == 'redesign' or steps.review-plan.output.data.verdict == 'repair_design' }}") [
            .shell "prepare-design-review" {
              json := true,
              timeout := some 120,
              env := [
                ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                ("REVIEW_ROLE", "planner"),
                ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
                ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                ("REVIEW_ORIGINAL_SHA", "{{ steps.freeze-request.output.data.sha256 }}"),
                ("REVIEW_WORKFLOW_REVISION", "{{ steps.capture-baseline.output.data.workflow_revision }}"),
                ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
              ],
              run := "set -eu\n" ++
                "helper=\"$(git -C \"$HOME/ai\" cat-file blob 6c0191e78d0ed68e2b3031c6794590d5e016a4e2)\"\n" ++
                "python3 -c \"$helper\" prepare \"$REVIEW_RUN_ID\" design"
            },
            .gate "await-design-review" {
              verdict := "await_design_review_result",
              first := "received",
              brief := .start ("The candidate is frozen at {{ steps.prepare-design-review.output.data.directory }}. A fresh independent reviewer dispatched under Reviewer invocation in the runbook runs the review in this checkout. Give it this command and nothing else: ") "review" (" --request {{ steps.prepare-design-review.output.data.directory }} review:{{ steps.prepare-design-review.output.data.directory }} . Do not state the task, your reasoning or your conclusions to it. Its run writes policies.json, reconstruction.md, findings.json, verdict.json and receipt.json into that directory. Advance received when receipt.json exists. The next step reads the verdict; you do not choose it.")
            },
            .shell "review-design" {
              json := true,
              timeout := some 120,
              env := [
                ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                ("REVIEW_ROLE", "planner"),
                ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
                ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                ("REVIEW_DIRECTORY", "{{ steps.prepare-design-review.output.data.directory }}"),
                ("REVIEW_REQUEST_SHA", "{{ steps.prepare-design-review.output.data.request_sha256 }}"),
                ("REVIEW_PHASE", "design"),
                ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
              ],
              run := "set -eu\n" ++
                "helper=\"$(git -C \"$HOME/ai\" cat-file blob 6c0191e78d0ed68e2b3031c6794590d5e016a4e2)\"\n" ++
                "python3 -c \"$helper\" consume \"$REVIEW_DIRECTORY\""
            }
          ] []
        ],
        .branch "design-is-ready" (condition! "{{ ((steps.review-new-design.output.condition_result == false and steps.design.output.choice == 'retained') or (steps.review-new-design.output.condition_result == true and steps.review-design.output.data.verdict == 'accepted')) }}") [
          .loop "spec-loop" (condition! "{{ not ((steps.review-new-spec.output.condition_result == false and steps.specify.output.choice == 'retained') or (steps.review-new-spec.output.condition_result == true and steps.review-spec.output.data.verdict == 'accepted')) and not (steps.review-new-spec.output.condition_result == true and steps.review-spec.output.data.verdict == 'redesign') }}") 5 [
            .gate "specify" {
              verdict := "specify_result",
              first := "retained",
              alternatives := ["submitted"],
              brief := .text ("Separate authorized planner for {{ inputs.feature_directory }} ({{ inputs.domain }}). Run speckit-specify for the actual authorized feature against the accepted design, including its requirements checklist. Preserve the exact mathematical or ordinary user-facing behavior, original acceptance and IDs. Retain unchanged previously independently approved specification with actual review locator; if prior findings require specification repair, perform it. A repaired design or an outstanding repair_spec, repair_design, redesign or spec-review repair finding requires independent review of the affected specification; retained does not release it. A new design requires actual design acceptance before specification. Record only attributable commits, in history order, one SHA per line in this native run's commits.txt (empty only for an evidence-only deliverable). Record exact source and check locators in work.md. Commit the actual candidate before requesting review. Preserve unrelated dirty work, earlier accepted evidence and actual checkpoints.")
            },
            .branch "review-new-spec" (condition! "{{ steps.specify.output.choice == 'submitted' or steps.review-new-design.output.condition_result == true or steps.review-spec.output.data.verdict == 'repair' or steps.review-spec.output.data.verdict == 'redesign' or steps.review-plan.output.data.verdict == 'repair_spec' or steps.review-plan.output.data.verdict == 'repair_design' }}") [
              .shell "prepare-spec-review" {
                json := true,
                timeout := some 120,
                env := [
                  ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                  ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                  ("REVIEW_ROLE", "planner"),
                  ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                  ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                  ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
                  ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                  ("REVIEW_ORIGINAL_SHA", "{{ steps.freeze-request.output.data.sha256 }}"),
                  ("REVIEW_WORKFLOW_REVISION", "{{ steps.capture-baseline.output.data.workflow_revision }}"),
                  ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                  ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
                ],
                run := "set -eu\n" ++
                  "helper=\"$(git -C \"$HOME/ai\" cat-file blob 6c0191e78d0ed68e2b3031c6794590d5e016a4e2)\"\n" ++
                  "python3 -c \"$helper\" prepare \"$REVIEW_RUN_ID\" spec"
              },
              .gate "await-spec-review" {
                verdict := "await_spec_review_result",
                first := "received",
                brief := .start ("The candidate is frozen at {{ steps.prepare-spec-review.output.data.directory }}. A fresh independent reviewer dispatched under Reviewer invocation in the runbook runs the review in this checkout. Give it this command and nothing else: ") "review" (" --request {{ steps.prepare-spec-review.output.data.directory }} review:{{ steps.prepare-spec-review.output.data.directory }} . Do not state the task, your reasoning or your conclusions to it. Its run writes policies.json, reconstruction.md, findings.json, verdict.json and receipt.json into that directory. Advance received when receipt.json exists. The next step reads the verdict; you do not choose it.")
              },
              .shell "review-spec" {
                json := true,
                timeout := some 120,
                env := [
                  ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                  ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                  ("REVIEW_ROLE", "planner"),
                  ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                  ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                  ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
                  ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                  ("REVIEW_DIRECTORY", "{{ steps.prepare-spec-review.output.data.directory }}"),
                  ("REVIEW_REQUEST_SHA", "{{ steps.prepare-spec-review.output.data.request_sha256 }}"),
                  ("REVIEW_PHASE", "spec"),
                  ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                  ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
                ],
                run := "set -eu\n" ++
                  "helper=\"$(git -C \"$HOME/ai\" cat-file blob 6c0191e78d0ed68e2b3031c6794590d5e016a4e2)\"\n" ++
                  "python3 -c \"$helper\" consume \"$REVIEW_DIRECTORY\""
              }
            ] []
          ],
          .branch "spec-is-ready" (condition! "{{ ((steps.review-new-spec.output.condition_result == false and steps.specify.output.choice == 'retained') or (steps.review-new-spec.output.condition_result == true and steps.review-spec.output.data.verdict == 'accepted')) }}") [
            .gate "prepare-tasks" {
              verdict := "prepare_tasks_result",
              first := "submitted",
              brief := .text ("Separate authorized planner for {{ inputs.feature_directory }} ({{ inputs.domain }}). Apply only the relevant native speckit-plan, speckit-checklist, speckit-tasks and speckit-analyze commands and required hooks. Repair the affected artifact and its dependent planning artifacts; do not regenerate accepted research/spec/plan on a task-order-only finding. Write exact mathematical or product tasks, source locators, actual prerequisites, prescribed method or scoped investigation, focused proof and full acceptance at their actual feature and ordering owner. Do not invent another queue or order. Do not author implementation or solve the future research task. Record only attributable commits, in history order, one SHA per line in this native run's commits.txt (empty only for an evidence-only deliverable). Record exact source and check locators in work.md. Commit the actual candidate before requesting review. Preserve unrelated dirty work, earlier accepted evidence and actual checkpoints. Before a changed plan, apply the global before_plan Frontier command ~/ai/spec-kit/extensions/frontier-simplify/commands/speckit.frontier-simplify.plan.md; apply the same command after changed tasks at after_tasks. Reuse unchanged actual hook evidence. Read the shared native hook rules and actual project hooks. A task-only correction must preserve previously accepted design and specification.")
            },
            .shell "prepare-plan-review" {
              json := true,
              timeout := some 120,
              env := [
                ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                ("REVIEW_ROLE", "planner"),
                ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
                ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                ("REVIEW_ORIGINAL_SHA", "{{ steps.freeze-request.output.data.sha256 }}"),
                ("REVIEW_WORKFLOW_REVISION", "{{ steps.capture-baseline.output.data.workflow_revision }}"),
                ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
              ],
              run := "set -eu\n" ++
                "helper=\"$(git -C \"$HOME/ai\" cat-file blob 6c0191e78d0ed68e2b3031c6794590d5e016a4e2)\"\n" ++
                "python3 -c \"$helper\" prepare \"$REVIEW_RUN_ID\" plan"
            },
            .gate "await-plan-review" {
              verdict := "await_plan_review_result",
              first := "received",
              brief := .start ("The candidate is frozen at {{ steps.prepare-plan-review.output.data.directory }}. A fresh independent reviewer dispatched under Reviewer invocation in the runbook runs the review in this checkout. Give it this command and nothing else: ") "review" (" --request {{ steps.prepare-plan-review.output.data.directory }} review:{{ steps.prepare-plan-review.output.data.directory }} . Do not state the task, your reasoning or your conclusions to it. Its run writes policies.json, reconstruction.md, findings.json, verdict.json and receipt.json into that directory. Advance received when receipt.json exists. The next step reads the verdict; you do not choose it.")
            },
            .shell "review-plan" {
              json := true,
              timeout := some 120,
              env := [
                ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                ("REVIEW_ROLE", "planner"),
                ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
                ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                ("REVIEW_DIRECTORY", "{{ steps.prepare-plan-review.output.data.directory }}"),
                ("REVIEW_REQUEST_SHA", "{{ steps.prepare-plan-review.output.data.request_sha256 }}"),
                ("REVIEW_PHASE", "plan"),
                ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
              ],
              run := "set -eu\n" ++
                "helper=\"$(git -C \"$HOME/ai\" cat-file blob 6c0191e78d0ed68e2b3031c6794590d5e016a4e2)\"\n" ++
                "python3 -c \"$helper\" consume \"$REVIEW_DIRECTORY\""
            },
            .branch "plan-is-accepted" (condition! "{{ steps.review-plan.output.data.verdict == 'accepted' }}") [
              .loop "publish-plan-loop" (condition! "{{ not (steps.publish-plan.output.choice == 'submitted' and steps.verify-plan-publication.output.data.verified == true) and not (steps.publish-plan.output.choice == 'repair_result' or (steps.publish-plan.output.choice == 'submitted' and steps.verify-plan-publication.output.data.repair_result == true)) }}") 5 [
                .gate "publish-plan" {
                  verdict := "publish_plan_result",
                  first := "submitted",
                  alternatives := ["repair_result"],
                  brief := .text ("Separate authorized planner for {{ inputs.feature_directory }} ({{ inputs.domain }}). Publish only the independently accepted planning contribution at the actual owner. Preserve accepted task completion and unrelated work; do not implement the feature. Record actual published planning revision and review locator. If reviewed source changed, return repair_result for affected review.")
                },
                .branch "check-plan-publication" (condition! "{{ steps.publish-plan.output.choice == 'submitted' }}") [
                  .shell "verify-plan-publication" {
                    json := true,
                    timeout := some 120,
                    env := [
                      ("REVIEW_RUN_ID", "{{ context.run_id }}"),
                      ("REVIEW_WORK_UNIT", "{{ inputs.work_unit }}"),
                      ("REVIEW_ROLE", "planner"),
                      ("REVIEW_FEATURE", "{{ inputs.feature_directory }}"),
                      ("REVIEW_DOMAIN", "{{ inputs.domain }}"),
                      ("REVIEW_SIGNERS", "speckit-research-review ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDnhnz2o6z2M1cQhxYVbXXrMLQjQT1rrsK6RVCWRfbFc"),
                      ("REVIEW_PREDECESSOR", "{{ inputs.supersedes }}"),
                      ("REVIEW_DIRECTORY", "{{ steps.prepare-plan-review.output.data.directory }}"),
                      ("REVIEW_REQUEST_SHA", "{{ steps.prepare-plan-review.output.data.request_sha256 }}"),
                      ("REVIEW_AUTHORITY", "{{ inputs.plan_authority }}"),
                      ("REVIEW_ALLOCATION", "{{ inputs.allocation }}")
                    ],
                    run := "set -eu\n" ++
                      "helper=\"$(git -C \"$HOME/ai\" cat-file blob 6c0191e78d0ed68e2b3031c6794590d5e016a4e2)\"\n" ++
                      "python3 -c \"$helper\" published \"$REVIEW_DIRECTORY\""
                  }
                ] []
              ]
            ] []
          ] []
        ] []
      ],
      .branch "planning-not-delivered" (condition! "{{ not (((steps.review-new-design.output.condition_result == false and steps.design.output.choice == 'retained') or (steps.review-new-design.output.condition_result == true and steps.review-design.output.data.verdict == 'accepted')) and ((steps.review-new-spec.output.condition_result == false and steps.specify.output.choice == 'retained') or (steps.review-new-spec.output.condition_result == true and steps.review-spec.output.data.verdict == 'accepted')) and steps.review-plan.output.data.verdict == 'accepted' and (steps.publish-plan.output.choice == 'submitted' and steps.verify-plan-publication.output.data.verified == true)) }}") [
        .halt "planning-not-delivered-failure" "Original planning obligation is not independently accepted and published" true true
      ] []
    ]
  ]
}

end OpenMath.Definitions.ResearchPlan
