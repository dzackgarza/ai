import Author

namespace OpenMath.Definitions.WorkflowDesign

def workflow : Workflow := {
  id := "workflow-design",
  name := "Design and improve a recurring workflow",
  version := "1.4.1",
  description := "Ground a workflow intervention in recorded cases and check delivery against its agreed scope.",
  inputs := [
    .required "work_unit",
    .optional "resume_context" "work.md",
    .optional "block_reason",
    .optional "block_resolution",
    .optional "frame_result",
    .optional "observe_result",
    .optional "diagnose_result",
    .optional "plan_result",
    .optional "implement_result",
    .optional "bind_result",
    .optional "evaluate_result",
    .optional "reconsider_result"
  ],
  steps := [
    .gate "frame" {
      verdict := "frame_result",
      first := "framed",
      brief := .text ("What recurring decision is yours to improve? A failed invocation and a supervisor that repeatedly leaves failures unattended have different owners. Preserve the operational assignment and its driver. Use the coordinator constitution and procedure-enforcement. Identify the actual caller and its authority.\n" ++
          "\n" ++
          "Record the original request, starting revision and corrections privately in request.md. For a cited discussion, use reading-transcripts on the actual user turns and surrounding exchange. Record locators, verified decisions and any missing source. Treat a summary as a lead.\n" ++
          "\n" ++
          "Recover the feature's spec.md, research.md and plan.md. For new work establish the scope, governing sources, owners and acceptance in spec.md. Compare the full objective with the proposed intervention. A sandbox repair alone cannot cover fleet utilization. Identify what finishes this attempt. Limit work to intake and primary evidence.")
    },
    .loop "design" (condition! "{{ (steps.plan.output.choice == 'change' and steps.implement.output.choice == 'replan') or steps.evaluate.output.choice == 'revise' }}") 3 [
      .shell "authority" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}")
        ],
        run := "python3 - <<'PYTHON'\n" ++
          "import json, os\n" ++
          "from pathlib import Path\n" ++
          "run = Path('.specify/workflows/runs') / os.environ['RUN']\n" ++
          "request = (run / \"request.md\").read_text().strip()\n" ++
          "rules = (Path.home() / \"ai/opencode/skills/procedure-enforcement/SKILL.md\").read_text()\n" ++
          "constitution = Path(\".specify/memory/constitution.md\").read_text()\n" ++
          "def section(source, heading):\n" ++
          "    start = source.index(heading)\n" ++
          "    return source[start:].split(\"\\n## \", 1)[0].strip()\n" ++
          "if not request:\n" ++
          "    raise SystemExit(\"Record the original request, starting revision and corrections\")\n" ++
          "print(json.dumps(dict(request=request, recovery=section(rules, \"## Repair procedure\"), validation=section(rules, \"## Validation checklist\"), principles=section(constitution, \"## Core Principles\"))))\n" ++
          "PYTHON"
      },
      .gate "observe" {
        verdict := "observe_result",
        first := "recorded",
        brief := .text ("Trace a stalled assignment in the frozen workflow.yml and state.json from its last useful result to the first decision permitting drift. Compare a success and a failed remedy where available. For new work, state the predicted recurrence. Compare the actual caller's prompt and mandate below with its decision.\n" ++
            "\n" ++
            "Record the evidence in research.md under stable finding IDs; stage it and write commit-message.txt in this run's directory, and the workflow commits and pushes it. Preserve prior attempts, dated sources, original acceptance, contrary evidence and unknowns. Compare similar work across versions including supervision and failed attempts. A receipt establishes delivery. Find the result used by the original consumer.\n" ++
            "\n" ++
            "{{ steps.authority.output.data.principles }}")
      },
      .shell "git-commit-observe" {
        json := true,
        env := [
          ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
          ("SPECKIT_GIT_STEP", "git-commit-observe")
        ],
        run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
      },
      .shell "git-push-observe" {
        json := true,
        timeout := some 3600,
        env := [
          ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
          ("SPECKIT_GIT_STEP", "git-push-observe")
        ],
        run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
      },
      .shell "observations" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}"),
          ("DOCUMENT", "research.md")
        ],
        run := "python3 - <<'PYTHON'\n" ++
          "import json, os\n" ++
          "from pathlib import Path\n" ++
          "run = Path('.specify/workflows/runs') / os.environ['RUN']\n" ++
          "import subprocess\n" ++
          "unit = json.loads((run / \"state.json\").read_text())[\"inputs\"][\"work_unit\"]\n" ++
          "prefix, feature, intervention = unit.split(\":\", 2)\n" ++
          "if prefix != \"design\" or not intervention.strip() or not feature.startswith(\"specs/\") or \"..\" in Path(feature).parts:\n" ++
          "    raise SystemExit(\"Use design:specs/FEATURE:INTERVENTION for the process under study\")\n" ++
          "path = Path(feature) / os.environ[\"DOCUMENT\"]\n" ++
          "rev = subprocess.check_output([\"git\", \"rev-parse\", \"HEAD\"], text=True).strip()\n" ++
          "content = subprocess.check_output([\"git\", \"show\", f\"{rev}:{path}\"], text=True)\n" ++
          "if not content.strip() or content != path.read_text():\n" ++
          "    raise SystemExit(f\"Commit the current {path} before continuing\")\n" ++
          "print(json.dumps(dict(path=str(path), revision=rev, content=content)))\n" ++
          "PYTHON"
      },
      .gate "diagnose" {
        verdict := "diagnose_result",
        first := "compared",
        brief := .text ("Identify the first decision that could have changed the outcome. Compare rival explanations against the recorded cases. For example, task order can prevent allocation even after disk recovery. Check the next operation of each independent assignment. Trace failed recovery through its actual owner and identify who can arrange a different remedy. Inspect the implicated workflow decisions only.\n" ++
            "\n" ++
            "{{ steps.authority.output.data.recovery }}\n" ++
            "\n" ++
            "{{ steps.observations.output.data.content }}")
      },
      .shell "git-commit-diagnose" {
        json := true,
        env := [
          ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
          ("SPECKIT_GIT_STEP", "git-commit-diagnose")
        ],
        run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
      },
      .shell "git-push-diagnose" {
        json := true,
        timeout := some 3600,
        env := [
          ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
          ("SPECKIT_GIT_STEP", "git-push-diagnose")
        ],
        run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
      },
      .shell "objective" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}"),
          ("DOCUMENT", "spec.md")
        ],
        run := "python3 - <<'PYTHON'\n" ++
          "import json, os\n" ++
          "from pathlib import Path\n" ++
          "run = Path('.specify/workflows/runs') / os.environ['RUN']\n" ++
          "import subprocess\n" ++
          "unit = json.loads((run / \"state.json\").read_text())[\"inputs\"][\"work_unit\"]\n" ++
          "prefix, feature, intervention = unit.split(\":\", 2)\n" ++
          "if prefix != \"design\" or not intervention.strip() or not feature.startswith(\"specs/\") or \"..\" in Path(feature).parts:\n" ++
          "    raise SystemExit(\"Use design:specs/FEATURE:INTERVENTION for the process under study\")\n" ++
          "path = Path(feature) / os.environ[\"DOCUMENT\"]\n" ++
          "rev = subprocess.check_output([\"git\", \"rev-parse\", \"HEAD\"], text=True).strip()\n" ++
          "content = subprocess.check_output([\"git\", \"show\", f\"{rev}:{path}\"], text=True)\n" ++
          "if not content.strip() or content != path.read_text():\n" ++
          "    raise SystemExit(f\"Commit the current {path} before continuing\")\n" ++
          "print(json.dumps(dict(path=str(path), revision=rev, content=content)))\n" ++
          "PYTHON"
      },
      .gate "plan" {
        verdict := "plan_result",
        first := "change",
        alternatives := ["reuse"],
        brief := .text ("Reconcile the objective below with request.md and later corrections. Compare changing the workflow with reuse and simplification. A requirement to message every idle author would violate an owner pause. Preserve permissions and identify independent work.\n" ++
            "\n" ++
            "Write plan.md against the findings in {{ steps.observations.output.data.path }} before implementation; stage it and write commit-message.txt in this run's directory, and the workflow commits and pushes it. Identify the failure, governing decision, intended result, possible regression, cost limit and observation that could reverse the choice. Distinguish required delivery checks from later comparisons. Name who recovers the original operation.\n" ++
            "\n" ++
            "Record 'Finding: ID' per finding in work.md. Bind the actual decision with 'Workflow: NAME' and 'Decision: STEP_ID' on separate lines. Use the shared workflow and the specific gate, guard or branch to change or reuse. For a new decision give its intended ID. Only choose reuse when the existing decision already suffices.\n" ++
            "\n" ++
            "{{ steps.objective.output.data.content }}\n" ++
            "\n" ++
            "Private intake\n" ++
            "{{ steps.authority.output.data.request }}")
      },
      .shell "git-commit-plan" {
        json := true,
        env := [
          ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
          ("SPECKIT_GIT_STEP", "git-commit-plan")
        ],
        run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
      },
      .shell "git-push-plan" {
        json := true,
        timeout := some 3600,
        env := [
          ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
          ("SPECKIT_GIT_STEP", "git-push-plan")
        ],
        run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
      },
      .shell "proposal" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}"),
          ("DOCUMENT", "plan.md"),
          ("RESEARCH", "{{ steps.observations.output.data.path }}")
        ],
        run := "python3 - <<'PYTHON'\n" ++
          "import json, os\n" ++
          "from pathlib import Path\n" ++
          "run = Path('.specify/workflows/runs') / os.environ['RUN']\n" ++
          "import subprocess\n" ++
          "unit = json.loads((run / \"state.json\").read_text())[\"inputs\"][\"work_unit\"]\n" ++
          "prefix, feature, intervention = unit.split(\":\", 2)\n" ++
          "if prefix != \"design\" or not intervention.strip() or not feature.startswith(\"specs/\") or \"..\" in Path(feature).parts:\n" ++
          "    raise SystemExit(\"Use design:specs/FEATURE:INTERVENTION for the process under study\")\n" ++
          "path = Path(feature) / os.environ[\"DOCUMENT\"]\n" ++
          "rev = subprocess.check_output([\"git\", \"rev-parse\", \"HEAD\"], text=True).strip()\n" ++
          "content = subprocess.check_output([\"git\", \"show\", f\"{rev}:{path}\"], text=True)\n" ++
          "if not content.strip() or content != path.read_text():\n" ++
          "    raise SystemExit(f\"Commit the current {path} before continuing\")\n" ++
          "import re\n" ++
          "findings = re.findall(r\"^Finding: (\\S+)$\", (run / \"work.md\").read_text(), re.M)\n" ++
          "research = Path(os.environ[\"RESEARCH\"]).read_text()\n" ++
          "if not findings or any(not re.search(r\"(?<!\\w)\" + re.escape(item) + r\"(?!\\w)\", source) for item in findings for source in (research, content)):\n" ++
          "    raise SystemExit(\"Cite the same finding IDs in the observations, plan and decision\")\n" ++
          "notes = (run / \"work.md\").read_text()\n" ++
          "name, = re.findall(r\"^Workflow: ([a-z0-9-]+)$\", notes, re.M)\n" ++
          "decision, = re.findall(r\"^Decision: ([A-Za-z0-9_-]+)$\", notes, re.M)\n" ++
          "import hashlib, yaml\n" ++
          "definition = Path.home() / \"ai/spec-kit/workflows\" / (name + \".yml\")\n" ++
          "def decision_text():\n" ++
          "    if not definition.is_file():\n" ++
          "        return \"\"\n" ++
          "    workflow = yaml.safe_load(definition.read_text())\n" ++
          "    if workflow[\"workflow\"][\"id\"] != name:\n" ++
          "        raise SystemExit(\"The installed workflow ID differs from the assignment\")\n" ++
          "    pending = list(workflow[\"steps\"])\n" ++
          "    while pending:\n" ++
          "        step = pending.pop()\n" ++
          "        if step[\"id\"] == decision:\n" ++
          "            return yaml.safe_dump({k: v for k, v in step.items() if k not in (\"steps\", \"then\", \"else\")}, allow_unicode=True, width=100)\n" ++
          "        for branch in (\"steps\", \"then\", \"else\"):\n" ++
          "            pending.extend(step.get(branch, []))\n" ++
          "    return \"\"\n" ++
          "before = decision_text()\n" ++
          "print(json.dumps(dict(path=str(path), revision=rev, content=content, findings=findings, name=name, decision=decision, before=before, digest=hashlib.sha256(before.encode()).hexdigest())))\n" ++
          "PYTHON"
      },
      .branch "change-procedure" (condition! "{{ steps.plan.output.choice == 'change' }}") [
        .shell "guard-commission-implement" {
          json := true,
          timeout := some 120,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "guard-commission-implement")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage guard-commission"
        },
        .gate "implement" {
          verdict := "implement_result",
          first := "delivered",
          alternatives := ["replan"],
          guarded := true,
          brief := .text ("Change {{ steps.proposal.output.data.name }} at {{ steps.proposal.output.data.decision }}. The decision at planning is shown below.\n" ++
              "\n" ++
              "{{ steps.proposal.output.data.before }}\n" ++
              "\n" ++
              "Supply the lesson in the prompt at the moment of choice. Enforce observable conditions with a native guard. A delivery to author A cannot discharge a failed check for author B. Bind the affected assignment and inspect every exit, retry, wait and failed remedy. Keep the original acceptance and worker authority. Use the planner for decomposition and the shared owner for a common prerequisite. For separate implementation work use its owning workflow.\n" ++
              "\n" ++
              "Author every shared workflow in spec-kit/workflows/formal/Definitions/*.lean. Run just generate-workflows, include the generated YAML and manifest with the source, then run just check-workflow-proofs.\n" ++
              "\n" ++
              "Check the caller and recorded case using the native engine. Stop when the permitted action is clear. More replay cannot tell whether recovery got faster. Deliver the definition and entry point. Choose replan if the premise or target changed.\n" ++
              "\n" ++
              "{{ steps.proposal.output.data.content }}\n" ++
              "\n" ++
              "{{ steps.authority.output.data.validation }}")
        }
      ] [],
      .branch "ready-for-use" (condition! "{{ steps.plan.output.choice == 'reuse' or steps.implement.output.choice == 'delivered' }}") [
        .gate "bind" {
          verdict := "bind_result",
          first := "bound",
          guarded := true,
          brief := .text ("Locate the actual caller of {{ steps.proposal.output.data.name }} at {{ steps.proposal.output.data.decision }}. Record its installed revision, the version in any frozen runs and the case checked. Preserve in-flight assignments. Name the next ordinary opportunity to observe a regression.\n" ++
              "\n" ++
              "{{ steps.proposal.output.data.content }}")
        },
        .shell "installed" {
          json := true,
          env := [
            ("RUN", "{{ context.run_id }}"),
            ("NAME", "{{ steps.proposal.output.data.name }}"),
            ("DECISION", "{{ steps.proposal.output.data.decision }}"),
            ("DIGEST", "{{ steps.proposal.output.data.digest }}"),
            ("ROUTE", "{{ steps.plan.output.choice }}")
          ],
          run := "python3 - <<'PYTHON'\n" ++
            "import json, os\n" ++
            "from pathlib import Path\n" ++
            "name, decision = os.environ[\"NAME\"], os.environ[\"DECISION\"]\n" ++
            "import hashlib, yaml\n" ++
            "definition = Path.home() / \"ai/spec-kit/workflows\" / (name + \".yml\")\n" ++
            "def decision_text():\n" ++
            "    if not definition.is_file():\n" ++
            "        return \"\"\n" ++
            "    workflow = yaml.safe_load(definition.read_text())\n" ++
            "    if workflow[\"workflow\"][\"id\"] != name:\n" ++
            "        raise SystemExit(\"The installed workflow ID differs from the assignment\")\n" ++
            "    pending = list(workflow[\"steps\"])\n" ++
            "    while pending:\n" ++
            "        step = pending.pop()\n" ++
            "        if step[\"id\"] == decision:\n" ++
            "            return yaml.safe_dump({k: v for k, v in step.items() if k not in (\"steps\", \"then\", \"else\")}, allow_unicode=True, width=100)\n" ++
            "        for branch in (\"steps\", \"then\", \"else\"):\n" ++
            "            pending.extend(step.get(branch, []))\n" ++
            "    return \"\"\n" ++
            "after = decision_text()\n" ++
            "if not after:\n" ++
            "    raise SystemExit(\"Install the planned decision before resuming\")\n" ++
            "changed = hashlib.sha256(after.encode()).hexdigest() != os.environ[\"DIGEST\"]\n" ++
            "if os.environ[\"ROUTE\"] == \"change\" and not changed:\n" ++
            "    raise SystemExit(\"The planned decision is unchanged. Deliver the workflow change and resume this check\")\n" ++
            "print(json.dumps(dict(name=name, decision=decision, after=after, sha256=hashlib.sha256(definition.read_bytes()).hexdigest())))\n" ++
            "PYTHON"
        },
        .gate "evaluate" {
          verdict := "evaluate_result",
          first := "complete",
          alternatives := ["revise"],
          guarded := true,
          brief := .text ("Inspect the installed decision for {{ steps.proposal.output.data.findings }}. What will the next agent actually see or be required to do?\n" ++
              "\n" ++
              "{{ steps.installed.output.data.after }}\n" ++
              "\n" ++
              "Compare the delivered change or justified reuse with the plan, recorded case and latest request.md. Check the consequences of corrections at the affected caller. Record the result in {{ steps.observations.output.data.path }} with its evidence, risks and next comparison; stage it and write commit-message.txt in this run's directory, and the workflow commits and pushes it. Choose revise for a concrete omission. Choose complete when the agreed delivery and required checks are satisfied. A delivered design can close while a broken build still needs recovery at its own owner.\n" ++
              "\n" ++
              "Report the requested result and material limits only. Use delivery records for design status. Future comparisons belong to ordinary management. A regression can warrant a new intervention without reopening the historical delivery.\n" ++
              "\n" ++
              "{{ steps.proposal.output.data.content }}\n" ++
              "\n" ++
              "{{ steps.objective.output.data.content }}")
        },
        .shell "git-commit-evaluate" {
          json := true,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "git-commit-evaluate")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage commit"
        },
        .shell "git-push-evaluate" {
          json := true,
          timeout := some 3600,
          env := [
            ("SPECKIT_GIT_RUN", "{{ context.run_id }}"),
            ("SPECKIT_GIT_STEP", "git-push-evaluate")
          ],
          run := "\"$SPECKIT_WORKFLOW_DIR/formal/.lake/build/bin/flow\" stage push"
        },
        .shell "comparison" {
          json := true,
          env := [
            ("RUN", "{{ context.run_id }}"),
            ("DOCUMENT", "research.md")
          ],
          run := "python3 - <<'PYTHON'\n" ++
            "import json, os\n" ++
            "from pathlib import Path\n" ++
            "run = Path('.specify/workflows/runs') / os.environ['RUN']\n" ++
            "import subprocess\n" ++
            "unit = json.loads((run / \"state.json\").read_text())[\"inputs\"][\"work_unit\"]\n" ++
            "prefix, feature, intervention = unit.split(\":\", 2)\n" ++
            "if prefix != \"design\" or not intervention.strip() or not feature.startswith(\"specs/\") or \"..\" in Path(feature).parts:\n" ++
            "    raise SystemExit(\"Use design:specs/FEATURE:INTERVENTION for the process under study\")\n" ++
            "path = Path(feature) / os.environ[\"DOCUMENT\"]\n" ++
            "rev = subprocess.check_output([\"git\", \"rev-parse\", \"HEAD\"], text=True).strip()\n" ++
            "content = subprocess.check_output([\"git\", \"show\", f\"{rev}:{path}\"], text=True)\n" ++
            "if not content.strip() or content != path.read_text():\n" ++
            "    raise SystemExit(f\"Commit the current {path} before continuing\")\n" ++
            "print(json.dumps(dict(path=str(path), revision=rev, content=content)))\n" ++
            "PYTHON"
        }
      ] []
    ],
    .branch "incomplete-delivery" (condition! "{{ (steps.plan.output.choice == 'change' and steps.implement.output.choice == 'replan') or steps.evaluate.output.choice == 'revise' }}") [
      .gate "reconsider" {
        verdict := "reconsider_result",
        first := "resolved",
        guarded := true,
        brief := .text ("Identify which deliverable or required check still fails. Use the existing planning owner for decomposition or a missing prerequisite. Preserve the original scope. Record the completed work and its actual checks before closing. Assess future behaviour during ordinary use.")
      }
    ] []
  ]
}

end OpenMath.Definitions.WorkflowDesign
