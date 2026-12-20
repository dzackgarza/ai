import Author

namespace OpenMath.Definitions.OpenmathOrchestrator

def workflow : Workflow := {
  id := "openmath-orchestrator",
  name := "OpenMath orchestration cycle",
  version := "6.6.0",
  description := "Collect each lane's plain fields, ask the agent the typed questions that need its reading, compute every lane's and every held run's action deterministically and take all actions of the cycle together.",
  required := [
    ("", ["collect", "select-lane", "inspect-holds", "cycle-action-evidence"]),
    ("lane-actions", ["act", "check-actions"]),
    ("stalled-assignments", ["compose", "check-dispatch", "dispatch", "check-returns"]),
    ("host-operations", ["host-work", "check-host-work"])
  ],
  inputs := [
    .required "work_unit",
    .optional "supersedes",
    .optional "block_reason",
    .optional "block_resolution",
    .optional "recover_result",
    .optional "answer_result",
    .optional "act_result",
    .optional "host_result"
  ],
  steps := [
    .shell "agents" {
      json := true,
      run := "python3 \"$HOME/ai/spec-kit/workflows/openmath-cycle.py\" stop"
    },
    .shell "collect" {
      json := true,
      timeout := some 900,
      env := [
        ("RUN", "{{ context.run_id }}")
      ],
      run := "set -eu\n" ++
        "run=\".specify/workflows/runs/$RUN\"\n" ++
        "[ -f \"$run/openmath-lanes.json\" ] || \"$HOME/ai/scripts/openmath-lanes\" > \"$run/openmath-lanes.json\"\n" ++
        "[ -f \"$run/allocations.json\" ] || \"$HOME/ai/scripts/speckit-flow\" allocate --lanes \"$run/openmath-lanes.json\" > /dev/null\n" ++
        "openmath-status meter > \"$run/meter.json\"\n" ++
        "openmath-status vm agents --json > \"$run/agents.json\"\n" ++
        "openmath-status vm resources --json > \"$run/resources.json\"\n" ++
        "python3 \"$HOME/ai/spec-kit/workflows/openmath-cycle.py\" collect \"$run\""
    },
    .branch "questionnaire" (condition! "{{ steps.collect.output.data.ask == 'yes' }}") [
      .gate "answer" {
        verdict := "answer_result",
        first := "answered",
        brief := .text ("Read the complete questions.json for this run. The list below groups questions by the first word of subject when several groups exist. You choose no action: the select-lane step computes every lane's action, the daily disk pass and its chat from these answers and the plain fields of the snapshot. Read the lane's block, run directory, owning issue and the holder's chat as each question needs, with `openmath-status log` and `openmath-status files get` for the worker side, and the disk measurement in the snapshot for the disk pass. Do not send anything.\n" ++
            "\n" ++
            "Give each group to a local `general` reader in parallel. Supply this gate's evidence requirements and the exact path `.specify/workflows/runs/{{ context.run_id }}/questions.json`. Each reader filters by the first word of subject, reads the primary evidence, and writes only its own `answers.d/GROUP.json` beside the questions file. Use the group name with slashes replaced by underscores. Include the daily group when listed. Never delegate gate decisions, dispatch, worker edits or research tasks.\n" ++
            "\n" ++
            "Each file maps applicable question IDs to `{\"value\": VALUE, \"evidence\": \"LOCATOR\"}`. Use booleans for bool, listed options for enum and nonempty strings for locator and text. Cite a file and line, issue comment URL or chat turn. Omit inapplicable answers. Check the evidence. The native step validates all groups together and writes answers.json. On error have the responsible reader correct only its file, then run `speckit-flow resume {{ context.run_id }}`. Never reuse another cycle's answers.\n" ++
            "\n" ++
            "{{ steps.collect.output.data.questionnaire }}\n" ++
            "\n" ++
            "answered: answers.d covers every applicable question exactly once.")
      },
      .shell "check-answers" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}")
        ],
        run := "python3 \"$HOME/ai/spec-kit/workflows/openmath-cycle.py\" answers \".specify/workflows/runs/$RUN\""
      }
    ] [],
    .shell "select-lane" {
      json := true,
      env := [
        ("RUN", "{{ context.run_id }}")
      ],
      run := "python3 \"$HOME/ai/spec-kit/workflows/openmath-cycle.py\" decide \".specify/workflows/runs/$RUN\""
    },
    .branch "lane-actions" (condition! "{{ steps.select-lane.output.data.has_commands == 'yes' }}") [
      .gate "act" {
        verdict := "act_result",
        first := "acted",
        brief := .text ("The select-lane step computed these actions from the snapshot and your answers. Run `bash .specify/workflows/runs/{{ context.run_id }}/actions.sh` once. It runs each command below in order, skips a command whose earlier run succeeded, and records each output and exit status under receipts/ in this cycle's run directory. Exit status 3 of `openmath-status say --if-idle` means the chat became busy before delivery; that lane waits for the next cycle. Compose no message and send nothing else.\n" ++
            "\n" ++
            "{{ steps.select-lane.output.data.listing }}\n" ++
            "\n" ++
            "acted: actions.sh has recorded the command receipts. Advance immediately so held runs can continue. The host-work gate owns all work.json entries.")
      },
      .shell "check-actions" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}")
        ],
        run := "python3 \"$HOME/ai/spec-kit/workflows/openmath-cycle.py\" command-receipts \".specify/workflows/runs/$RUN\""
      }
    ] [],
    .shell "inspect-holds" {
      json := true,
      env := [
        ("CYCLE", "{{ context.run_id }}")
      ],
      run := "python3 - <<'PYTHON'\n" ++
        "import json, os, re, subprocess\n" ++
        "from pathlib import Path\n" ++
        "root = Path(\".specify/workflows/runs\") / os.environ[\"CYCLE\"]\n" ++
        "holds = []\n" ++
        "fleet = json.loads((root / \"openmath-lanes.json\").read_text())\n" ++
        "plan = json.loads((root / \"allocations.json\").read_text())\n" ++
        "decided = json.loads((root / \"plan.json\").read_text())\n" ++
        "lanes = {lane[\"key\"]: lane for lane in json.loads((root / \"facts.json\").read_text())[\"lanes\"]}\n" ++
        "history = {}\n" ++
        "receipts = set()\n" ++
        "pending = {}\n" ++
        "for path in sorted(root.parent.glob(\"*/returns.json\"), key=lambda p: p.stat().st_mtime_ns, reverse=True):\n" ++
        "    if path.parent == root:\n" ++
        "        continue\n" ++
        "    state = json.loads((path.parent / \"state.json\").read_text())\n" ++
        "    checked = state[\"step_results\"].get(\"check-returns\", {})\n" ++
        "    if checked.get(\"status\") == \"completed\":\n" ++
        "        for run, result in checked[\"output\"][\"data\"].items():\n" ++
        "            history.setdefault(run, []).append(result)\n" ++
        "            if result.get(\"delivery\"):\n" ++
        "                receipts.add(result[\"delivery\"])\n" ++
        "    else:\n" ++
        "        approval = state[\"step_results\"].get(\"check-dispatch\", {})\n" ++
        "        if approval.get(\"status\") == \"completed\":\n" ++
        "            for run in approval[\"output\"][\"data\"][\"targets\"]:\n" ++
        "                if run not in history:\n" ++
        "                    pending.setdefault(run, str(path.parent))\n" ++
        "corrections = {}\n" ++
        "for path in root.parent.glob(\"*/corrections/*.json\"):\n" ++
        "    correction = json.loads(path.read_text())\n" ++
        "    if not correction.get(\"verified\"):\n" ++
        "        corrections.setdefault(path.stem, []).append(dict(correction, path=str(path)))\n" ++
        "for key in decided[\"recover\"]:\n" ++
        "    lane = lanes[key]\n" ++
        "    repo, checkout = lane[\"repository\"], lane[\"checkout\"]\n" ++
        "    project = fleet[repo]\n" ++
        "    allocation = plan.get(repo, {})\n" ++
        "    maintenance = lane[\"workflow\"] == \"disk-repair\"\n" ++
        "    hold = {name: lane[name] for name in (\"run_id\", \"state\", \"holder\", \"work_unit\", \"checkout\")}\n" ++
        "    hold[\"holder\"] = decided[\"decisions\"][key][\"chat\"]\n" ++
        "    hold[\"bind_holder\"] = hold[\"holder\"] != lane[\"holder\"]\n" ++
        "    if operation := decided[\"decisions\"][key].get(\"research_operation\"):\n" ++
        "        hold[\"research_operation\"] = operation\n" ++
        "    if maintenance:\n" ++
        "        hold[\"uid\"] = (project.get(\"disk\") or {}).get(\"uid\")\n" ++
        "    entry, = [row for row in project[\"lanes\"][checkout] if row[\"run_id\"] == hold[\"run_id\"]]\n" ++
        "    run = entry[\"run_id\"]\n" ++
        "    job = re.search(r\"\\bjob (j[a-z0-9]+)\\b\", entry.get(\"block\", \"\"))\n" ++
        "    if job:\n" ++
        "        hold = dict(hold, job=job[1])\n" ++
        "    notes = [note for note in corrections.get(run, []) if note[\"repository\"] == repo and note[\"checkout\"] == checkout and note[\"work_unit\"] == entry[\"work_unit\"]]\n" ++
        "    records = history.get(run, [])\n" ++
        "    prior = records[0] if records else None\n" ++
        "    waits = 0\n" ++
        "    for row in records:\n" ++
        "        if (row.get(\"delivery\") or row.get(\"wait\", {}).get(\"kind\") != \"writer\"\n" ++
        "                or any(row.get(key) != entry[key] for key in (\"work_unit\", \"holder\", \"step\", \"updated\"))\n" ++
        "                or row[\"repository\"] != repo or row[\"checkout\"] != checkout):\n" ++
        "            break\n" ++
        "        waits += 1\n" ++
        "    if prior and (prior[\"repository\"], prior[\"checkout\"], prior[\"work_unit\"]) != (repo, checkout, entry[\"work_unit\"]):\n" ++
        "        raise SystemExit(\"Changed assignment for \" + run)\n" ++
        "    delivered = (prior or {}).get(\"delivered_state\")\n" ++
        "    if prior and prior.get(\"delivery\") and not delivered:\n" ++
        "        delivered = {\"step\": prior[\"step\"], \"updated\": prior[\"updated\"]}\n" ++
        "    since = None if not delivered else (\n" ++
        "        \"unchanged\" if (delivered[\"step\"], delivered[\"updated\"]) == (entry[\"step\"], entry[\"updated\"]) else \"changed\")\n" ++
        "    holds.append(dict(hold, repository=repo, issue=None if maintenance else allocation.get(\"issue\"), step=entry[\"step\"], updated=entry[\"updated\"],\n" ++
        "                      prior=prior, delivered_state=delivered, since_delivery=since,\n" ++
        "                      corrections=notes, writer_waits=waits, maintenance=maintenance,\n" ++
        "                      pending=pending.get(run), attempted=[r[\"evidence_digest\"] for r in records if r.get(\"evidence_digest\")],\n" ++
        "                      attempted_preparations=[r[\"preparation_digest\"] for r in records\n" ++
        "                          if r.get(\"preparation_digest\") and (r.get(\"delivery\") or r.get(\"wait\", {}).get(\"kind\") == \"uncertain\")],\n" ++
        "                      attempted_attachments=sorted({r[\"attachment\"] for r in records\n" ++
        "                          if r.get(\"attachment\") and (r.get(\"delivery\") or r.get(\"wait\", {}).get(\"kind\") == \"uncertain\")})))\n" ++
        "resources = {}\n" ++
        "if holds:\n" ++
        "    meter = json.loads((root / \"meter.json\").read_text())\n" ++
        "    if not meter[\"rows\"]:\n" ++
        "        raise SystemExit(\"Missing team usage\")\n" ++
        "    agents = json.loads((root / \"agents.json\").read_text())\n" ++
        "    disk = json.loads((root / \"resources.json\").read_text())[\"disk\"]\n" ++
        "    resources = dict(meter=meter, disk=disk, agents=[agent[\"chat\"] for agent in agents])\n" ++
        "    holds.sort(key=lambda h: (-h[\"writer_waits\"], h[\"state\"] == \"blocked\"))\n" ++
        "print(json.dumps({\"due\": \"yes\" if holds else \"no\", \"holds\": holds, \"resources\": resources, \"receipts\": sorted(receipts)}))\n" ++
        "PYTHON"
    },
    .branch "stalled-assignments" (condition! "{{ steps.inspect-holds.output.data.due == 'yes' }}") [
      .shell "ask-holds" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}")
        ],
        run := "python3 \"$HOME/ai/spec-kit/workflows/openmath-cycle.py\" holds \".specify/workflows/runs/$RUN\""
      },
      .branch "recover-questions" (condition! "{{ steps.ask-holds.output.data.ask == 'yes' }}") [
        .gate "recover" {
          verdict := "recover_result",
          first := "answered",
          brief := .text ("Read the complete recover-questions.json for the held runs in inspect-holds of this cycle's state.json. The list below groups questions by the first word of subject when several groups exist. You choose no send and no wait: the compose step computes each run's remedy, wait and recovery.md from your answers and the hold's plain fields, check-dispatch checks them, and dispatch sends them. Read without sending messages or writing to any worker.\n" ++
              "\n" ++
              "Read the exact holder's latest return, its native occurrence and source with `openmath-status log` and `openmath-status files get`. Use the actual issue and approved task order. A delivery receipt establishes transport only: inspect-holds gives since_delivery, and unchanged means the native run did not move after the last delivery. An idle chat's last tool call without its result leaves that operation unresolved; inspect the original output path, run and job. A status read or repeated plan is a status-only return; acknowledgement, dispatch and swarm labels establish nothing. A changed source that compiled still needs its export, independent review and publication.\n" ++
              "\n" ++
              "If research_operation is present, distinguish the holder's own unfinished assignment from a missing input. Check the live source and assignment again. Classify a concrete change or check by its result, and a report without either as status-only. A difficult proof within the assignment does not require a new source authority. Name the next consumer of the last checked result and the library result or source argument to reuse. Respect the boundary between defining a statement and proving it.\n" ++
              "\n" ++
              "For the next source, name the exact first source and declaration, the next consuming declaration after a partial result, or for a wrong premise the owning issue correction, the primary source locator and the distinction to test in the actual target. For a missing definition name the fully qualified declaration with its module, source, Lean type and consuming expression. Missing definitions go to the statement planner, faulty premises to the source authority, tools to the installation owner and unused review receipts to their original consumer. Never clear a worker block. A completed download alone does not establish a usable toolchain. For a blocked maintenance run, only the shared environment owner's provider check, printed for this run and provider UID, establishes the prerequisite; host checks and inventory do not.\n" ++
              "\n" ++
              "Give each group to a local `general` reader in parallel. Supply this gate's evidence requirements and the exact path `.specify/workflows/runs/{{ context.run_id }}/recover-questions.json`. Each reader filters by the first word of subject, reads the primary evidence, and writes only its own `recover-answers.d/GROUP.json` beside the questions file. Use the group name with slashes replaced by underscores. Include the daily group when listed. Never delegate gate decisions, dispatch, worker edits or research tasks.\n" ++
              "\n" ++
              "Each file maps applicable question IDs to `{\"value\": VALUE, \"evidence\": \"LOCATOR\"}`. Use booleans for bool, listed options for enum and nonempty strings for locator and text. Cite a file and line, issue comment URL or chat turn. Omit inapplicable answers. Check the evidence. The native step validates all groups together and writes recover-answers.json. On error have the responsible reader correct only its file, then run `speckit-flow resume {{ context.run_id }}`. Never reuse another cycle's answers.\n" ++
              "\n" ++
              "{{ steps.ask-holds.output.data.questionnaire }}\n" ++
              "\n" ++
              "answered: recover-answers.d covers every applicable question exactly once.")
        }
      ] [],
      .shell "compose" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}")
        ],
        run := "python3 \"$HOME/ai/spec-kit/workflows/openmath-cycle.py\" compose \".specify/workflows/runs/$RUN\""
      },
      .shell "check-dispatch" {
        json := true,
        env := [
          ("CYCLE", "{{ context.run_id }}")
        ],
        run := "python3 - <<'PYTHON'\n" ++
          "import hashlib, json, os, shlex\n" ++
          "from datetime import datetime\n" ++
          "from pathlib import Path\n" ++
          "root = Path(\".specify/workflows/runs\") / os.environ[\"CYCLE\"]\n" ++
          "state = json.loads((root / \"state.json\").read_text())\n" ++
          "inspection = state[\"step_results\"][\"inspect-holds\"][\"output\"][\"data\"]\n" ++
          "holds = inspection[\"holds\"]\n" ++
          "resources = inspection[\"resources\"]\n" ++
          "agents = set(resources[\"agents\"])\n" ++
          "full = len(agents) >= 30 or state[\"step_results\"][\"collect\"][\"output\"][\"data\"][\"capacity\"] == \"full\"\n" ++
          "limited = any(row[\"pct_used\"] >= 100 for row in resources[\"meter\"][\"rows\"])\n" ++
          "targets = {}\n" ++
          "target_refs = {}\n" ++
          "fleet = json.loads((root / \"openmath-lanes.json\").read_text())\n" ++
          "maintenance = None\n" ++
          "preparations = {}\n" ++
          "rows = json.loads((root / \"returns.json\").read_text())\n" ++
          "if set(rows) != {item[\"run_id\"] for item in holds}:\n" ++
          "    raise SystemExit(\"Account for each inspected assignment exactly once\")\n" ++
          "sent = {}\n" ++
          "for item in holds:\n" ++
          "    run = item[\"run_id\"]\n" ++
          "    row = rows[run]\n" ++
          "    prior = item[\"prior\"]\n" ++
          "    if row == \"unchanged\":\n" ++
          "        if not prior or prior[\"updated\"] != item[\"updated\"] or prior[\"holder\"] != item[\"holder\"] or prior.get(\"delivery\") or item[\"state\"] != \"blocked\" or set(prior.get(\"corrections\", [])) != {note[\"path\"] for note in item[\"corrections\"]}:\n" ++
          "            raise SystemExit(\"Inspect the new return for \" + run)\n" ++
          "        if item[\"pending\"] or not prior.get(\"wait\") or prior[\"wait\"][\"kind\"] in {\"writer\", \"uncertain\"}:\n" ++
          "            raise SystemExit(\"Reassess the obstacle for \" + run)\n" ++
          "        rows[run] = prior\n" ++
          "        continue\n" ++
          "    if row[\"cause\"] not in {\"partial\", \"status\", \"construction\", \"premise\", \"review\", \"tool\", \"pause\", \"job\", \"capacity\"}:\n" ++
          "        raise SystemExit(\"Identify the cause for \" + run)\n" ++
          "    for field in (\"return\", \"source\", \"consumer\", \"owner\", \"action\"):\n" ++
          "        if not isinstance(row[field], str) or not row[field].strip():\n" ++
          "            raise SystemExit(\"Missing \" + field + \" for \" + run)\n" ++
          "    if prior and prior.get(\"delivery\") and not row.get(\"effect\", \"\").strip():\n" ++
          "        raise SystemExit(\"Compare the previous intervention with its consumer for \" + run)\n" ++
          "    if set(row.get(\"corrections\", [])) != {note[\"path\"] for note in item[\"corrections\"]}:\n" ++
          "        raise SystemExit(\"Account for the affected corrections for \" + run)\n" ++
          "    if any(field in row for field in (\"delivery\", \"last_sent\", \"evidence_digest\", \"preparation_digest\", \"attachment\", \"delivered_state\")):\n" ++
          "        raise SystemExit(\"Only check-returns records deliveries for \" + run)\n" ++
          "    if (item[\"pending\"] or (prior or {}).get(\"wait\", {}).get(\"kind\") == \"uncertain\") and not row.get(\"reconciliation\", \"\").strip() and row.get(\"wait\", {}).get(\"kind\") != \"uncertain\":\n" ++
          "        raise SystemExit(\"Reconcile the interrupted dispatch for \" + run)\n" ++
          "    if prior:\n" ++
          "        row[\"last_sent\"] = prior.get(\"last_sent\")\n" ++
          "    if item[\"delivered_state\"]:\n" ++
          "        row[\"delivered_state\"] = item[\"delivered_state\"]\n" ++
          "    attachment_file = row.pop(\"attachment_file\", None)\n" ++
          "    if row.pop(\"send\", False) is True:\n" ++
          "        key = item[\"repository\"], item[\"checkout\"]\n" ++
          "        writes = row.get(\"writes\")\n" ++
          "        if not isinstance(writes, list) or not writes or not all(isinstance(path, str) and path.strip() for path in writes):\n" ++
          "            raise SystemExit(\"Name the files that the sent operation writes for \" + run)\n" ++
          "        if any(set(writes) & peer_writes for _, peer_writes in sent.get(key, [])):\n" ++
          "            raise SystemExit(\"Two sends in one checkout write the same files for \" + run)\n" ++
          "        if \"wait\" in row or row[\"cause\"] in {\"pause\", \"capacity\"}:\n" ++
          "            raise SystemExit(\"Conflicting or ineligible dispatch for \" + run)\n" ++
          "        preparing = bool(row.get(\"prepare_file\"))\n" ++
          "        if row[\"action\"] == \"unchanged\" or row[\"action\"] == row.get(\"last_sent\") and item[\"since_delivery\"] != \"unchanged\":\n" ++
          "            raise SystemExit(\"Repeated intervention for \" + run)\n" ++
          "        if preparing:\n" ++
          "            if attachment_file:\n" ++
          "                raise SystemExit(\"A preparation sends its checked command, not an attachment, for \" + run)\n" ++
          "        else:\n" ++
          "            if not attachment_file:\n" ++
          "                raise SystemExit(\"Give the complete attachment_file for \" + run)\n" ++
          "            attachment = Path(attachment_file).resolve(strict=True)\n" ++
          "            if attachment.parent != (root / \"attachments\").resolve() or not attachment.is_file():\n" ++
          "                raise SystemExit(\"Write the attachment under this cycle's attachments directory for \" + run)\n" ++
          "            digest = hashlib.sha256(attachment.read_bytes()).hexdigest()\n" ++
          "            if digest in item[\"attempted_attachments\"]:\n" ++
          "                raise SystemExit(\"Repeated attachment for \" + run)\n" ++
          "            row.update(attachment=digest, attachment_file=str(attachment))\n" ++
          "        if preparing and (not item[\"maintenance\"] or item[\"state\"] != \"blocked\" or row[\"cause\"] != \"tool\"\n" ++
          "                          or row.get(\"resolution\") or row.get(\"evidence_file\") or item[\"pending\"]):\n" ++
          "            raise SystemExit(\"Preparation is installation only for a blocked maintenance holder\")\n" ++
          "        if item[\"state\"] == \"blocked\" and not preparing and not row.get(\"resolution\", \"\").strip():\n" ++
          "            raise SystemExit(\"Missing prerequisite evidence for \" + run)\n" ++
          "        chat = item[\"repository\"].split(\"/\", 1)[1] + \"/\" + item[\"holder\"]\n" ++
          "        if limited or (chat not in agents and (full or len(agents) >= 30)):\n" ++
          "            raise SystemExit(\"No agent or usage capacity for \" + run)\n" ++
          "        if chat in targets.values():\n" ++
          "            raise SystemExit(\"Holder already selected for \" + run)\n" ++
          "        if preparing:\n" ++
          "            if maintenance or preparations:\n" ++
          "                raise SystemExit(\"Only one maintenance operation across the VM\")\n" ++
          "            request_path = Path(row[\"prepare_file\"]).resolve(strict=True)\n" ++
          "            owner = request_path.parent\n" ++
          "            record = json.loads((owner / \"state.json\").read_text())\n" ++
          "            if (owner.parent != (Path.home() / \"ai/.specify/workflows/runs\").resolve()\n" ++
          "                    or record[\"run_id\"] != owner.name or record[\"inputs\"][\"work_unit\"] != \"openmath-worker-shared-environment\"\n" ++
          "                    or request_path.name != f\"provider-trash-{run}-preparation.json\"):\n" ++
          "                raise SystemExit(\"Use the existing shared-environment owner's preparation authorization\")\n" ++
          "            request = json.loads(request_path.read_text())\n" ++
          "            if any(request.get(k) != item.get(k) for k in (\"run_id\", \"uid\", \"repository\", \"checkout\", \"holder\", \"updated\", \"block\", \"work_unit\", \"step\")):\n" ++
          "                raise SystemExit(\"Preparation must match the original blocked assignment\")\n" ++
          "            holder, = [entry for entry in fleet[item[\"repository\"]][\"chats\"] if entry[\"chat\"] == item[\"holder\"]]\n" ++
          "            home = \"/workspace/nucleus/work/projects/\" + holder[\"ref\"][\"project\"]\n" ++
          "            if (request[\"ref\"] != holder[\"ref\"] or request[\"home\"] != home\n" ++
          "                    or request[\"operation\"] != \"managed-trash\" or item[\"uid\"] is None\n" ++
          "                    or item[\"step\"] != \"correct\" or \"trash\" not in item[\"block\"]\n" ++
          "                    or holder[\"state\"] != \"idle\" or holder[\"queued\"]):\n" ++
          "                raise SystemExit(\"Wrong provider identity or preparation operation\")\n" ++
          "            if not 0 < request[\"observed_install_bytes\"] <= resources[\"disk\"][\"available_bytes\"]:\n" ++
          "                raise SystemExit(\"Preparation does not fit the observed disk\")\n" ++
          "            payload = (owner / f\"provider-trash-{run}-bootstrap.sh\").read_bytes()\n" ++
          "            digest = hashlib.sha256(payload).hexdigest()\n" ++
          "            if (digest != request[\"bootstrap_sha256\"] or digest in item.get(\"attempted_preparations\", [])\n" ++
          "                    or (prior or {}).get(\"preparation_digest\") == digest and\n" ++
          "                       ((prior or {}).get(\"delivery\") or (prior or {}).get(\"wait\", {}).get(\"kind\") == \"uncertain\")):\n" ++
          "                raise SystemExit(\"Unapproved or previously attempted preparation\")\n" ++
          "            checkout = Path(item[\"checkout\"])\n" ++
          "            if checkout.is_absolute() or \"..\" in checkout.parts:\n" ++
          "                raise SystemExit(\"Invalid original checkout\")\n" ++
          "            pins = request[\"pins\"]\n" ++
          "            if set(pins) != {\".\", str(checkout)} or not all(pins.values()):\n" ++
          "                raise SystemExit(\"Require the original root and assigned checkout pins\")\n" ++
          "            pin_checks = [\n" ++
          "                'test \"$(cat ' + shlex.quote(str(Path(home) / \"repo\" / name / \"lean-toolchain\")) + ')\" = ' + shlex.quote(pin)\n" ++
          "                for name, pin in pins.items()\n" ++
          "            ]\n" ++
          "            native = f\".specify/workflows/runs/{run}\"\n" ++
          "            receipt = native + \"/preparation-trash-\" + digest\n" ++
          "            expected = {\"run_id\": run, \"status\": \"paused\", \"current_step_id\": item[\"step\"]}\n" ++
          "            state_check = \"import json,sys; s=json.load(open(sys.argv[1])); e=json.loads(sys.argv[2]); sys.exit(0 if all(s.get(k)==v for k,v in e.items()) and s['inputs']['work_unit']==sys.argv[3] and s['inputs']['block_reason']==sys.argv[4] else 1)\"\n" ++
          "            shell = \"\\n\".join([\n" ++
          "                \"set -euo pipefail\",\n" ++
          "                'if [[ \"$(id -u)\" != ' + shlex.quote(str(item[\"uid\"])) + ' || \"$HOME\" != ' + shlex.quote(home) + ' ]]; then printf \"Refusing preparation: run=%s actual_uid=%s actual_home=%s\\\\n\" ' + shlex.quote(run) + ' \"$(id -u)\" \"$HOME\" >&2; exit 1; fi',\n" ++
          "                'cd \"$HOME/repo\"/' + shlex.quote(str(checkout)),\n" ++
          "                shlex.join([\"python3\", \"-c\", state_check, native+\"/state.json\", json.dumps(expected), item[\"work_unit\"], item[\"block\"]]),\n" ++
          "                *pin_checks,\n" ++
          "                \"mkdir \" + shlex.quote(receipt),\n" ++
          "                \"cd \" + shlex.quote(receipt),\n" ++
          "                \"printf %s \" + shlex.quote(payload.decode()) + \" > bootstrap.sh\",\n" ++
          "                \"printf '%s  %s\\\\n' \" + shlex.quote(digest) + \" bootstrap.sh | sha256sum -c -\",\n" ++
          "                \"date -u +%FT%TZ > started\",\n" ++
          "                \"set +e\",\n" ++
          "                \"bash bootstrap.sh > provider-trash.stdout 2> provider-trash.stderr\",\n" ++
          "                \"result=$?\",\n" ++
          "                \"set -e\",\n" ++
          "                'printf \\'%s\\\\n\\' \"$result\" > provider-trash.exit',\n" ++
          "                \"date -u +%FT%TZ > finished\",\n" ++
          "                \"cat provider-trash.stdout\",\n" ++
          "                \"cat provider-trash.stderr >&2\",\n" ++
          "                \"printf '%s\\\\n' \" + shlex.quote(receipt),\n" ++
          "                'exit \"$result\"',\n" ++
          "            ])\n" ++
          "            preparations[run] = {\"command\": shlex.join([\"bash\", \"-c\", shell]), \"receipt\": receipt, \"sha256\": digest}\n" ++
          "            row[\"preparation_digest\"] = digest\n" ++
          "        elif item[\"maintenance\"]:\n" ++
          "            if maintenance or preparations or not row.get(\"evidence_file\"):\n" ++
          "                raise SystemExit(\"One maintenance retest requires new provider evidence\")\n" ++
          "            evidence = Path(row[\"evidence_file\"]).resolve(strict=True)\n" ++
          "            owner = evidence.parent\n" ++
          "            record = json.loads((owner / \"state.json\").read_text())\n" ++
          "            if (not owner.is_relative_to((Path.home() / \"ai\").resolve()) or record[\"run_id\"] != owner.name\n" ++
          "                    or record[\"inputs\"][\"work_unit\"] != \"openmath-worker-shared-environment\"\n" ++
          "                    or evidence.suffix != \".stdout\" or evidence.with_suffix(\".exit\").read_text().strip() != \"0\"\n" ++
          "                    or evidence.stat().st_mtime <= datetime.fromisoformat(item[\"updated\"]).timestamp()):\n" ++
          "                raise SystemExit(\"Use new evidence from the shared environment owner for \" + run)\n" ++
          "            proof = evidence.read_bytes()\n" ++
          "            digest = hashlib.sha256(proof).hexdigest()\n" ++
          "            if (item[\"uid\"] is None or str(item[\"uid\"]).encode() not in proof or run.encode() not in proof\n" ++
          "                    or row[\"resolution\"].strip().encode() not in proof or digest in item[\"attempted\"]):\n" ++
          "                raise SystemExit(\"Missing or repeated maintenance evidence for \" + run)\n" ++
          "            if \"trash\" in item[\"block\"] and \"absent launcher\" in item[\"block\"]:\n" ++
          "                holder, = [entry for entry in fleet[item[\"repository\"]][\"chats\"] if entry[\"chat\"] == item[\"holder\"]]\n" ++
          "                home = \"/workspace/nucleus/work/projects/\" + holder[\"ref\"][\"project\"]\n" ++
          "                trash = f\"run={run} uid={item['uid']} managed-trash={home}/.local/bin/trash version=0.23.11.10\"\n" ++
          "                if evidence.name != f\"provider-prerequisites-{run}.stdout\" or trash.encode() not in proof.splitlines():\n" ++
          "                    raise SystemExit(\"Managed trash alone is not maintenance readiness\")\n" ++
          "                compiler = next((json.loads(line) for line in proof.splitlines() if line.startswith(b'{\"projects\":')), {})\n" ++
          "                request = json.loads((owner / f\"provider-trash-{run}-preparation.json\").read_text())\n" ++
          "                if (request[\"ref\"] != holder[\"ref\"] or request[\"uid\"] != item[\"uid\"]\n" ++
          "                        or request[\"run_id\"] != run or request[\"checkout\"] != item[\"checkout\"]\n" ++
          "                        or set(request[\"pins\"]) != {\".\", item[\"checkout\"]}):\n" ++
          "                    raise SystemExit(\"Use the original preparation and pinned checkout identities\")\n" ++
          "                if compiler.get(\"launcher\") != home + \"/.local/bin/lean\" or not compiler.get(\"shared_release\"):\n" ++
          "                    raise SystemExit(\"Require the actual pinned compiler probe before maintenance retest\")\n" ++
          "                for checkout, pin in request[\"pins\"].items():\n" ++
          "                    project = compiler.get(\"projects\", {}).get(str(Path(home) / \"repo\" / checkout), {})\n" ++
          "                    if project.get(\"pin\") != pin or \"version \" + pin.split(\":\")[-1].removeprefix(\"v\") + \",\" not in project.get(\"compiler\", \"\"):\n" ++
          "                        raise SystemExit(\"Require the actual pinned compiler probe before maintenance retest\")\n" ++
          "            row[\"evidence_digest\"] = digest\n" ++
          "            maintenance = run\n" ++
          "        holder, = [entry for entry in fleet[item[\"repository\"]][\"chats\"] if entry[\"chat\"] == item[\"holder\"]]\n" ++
          "        target_refs[run] = holder[\"ref\"]\n" ++
          "        targets[run] = chat\n" ++
          "        agents.add(chat)\n" ++
          "        sent.setdefault(key, []).append((item, set(writes)))\n" ++
          "    row.update({k: item[k] for k in (\"repository\", \"checkout\", \"work_unit\", \"holder\", \"updated\", \"step\")})\n" ++
          "for item in holds:\n" ++
          "    run = item[\"run_id\"]\n" ++
          "    if run in targets:\n" ++
          "        continue\n" ++
          "    wait = rows[run].get(\"wait\", {})\n" ++
          "    kind = wait.get(\"kind\")\n" ++
          "    if kind not in {\"pause\", \"dependency\", \"writer\", \"uncertain\", \"space\", \"agents\", \"quota\"} or not all(wait.get(k, \"\").strip() for k in (\"operation\", \"evidence\")):\n" ++
          "        raise SystemExit(\"Missing delivery or immediate obstacle for \" + run)\n" ++
          "    if kind == \"space\" and wait.get(\"required_bytes\", 0) <= resources[\"disk\"][\"available_bytes\"]:\n" ++
          "        raise SystemExit(\"The current operation fits on disk for \" + run)\n" ++
          "    if kind == \"quota\" and not limited or kind == \"agents\" and not full and len(agents) < 30:\n" ++
          "        raise SystemExit(\"Capacity remains for \" + run)\n" ++
          "    if kind == \"writer\":\n" ++
          "        writes = set(rows[run].get(\"writes\") or [])\n" ++
          "        peers = [peer for peer, peer_writes in sent.get((item[\"repository\"], item[\"checkout\"]), []) if writes & peer_writes]\n" ++
          "        if not peers:\n" ++
          "            raise SystemExit(\"A writer wait needs a send in the same checkout that writes one of the same files for \" + run)\n" ++
          "        if any(item[\"writer_waits\"] > peer[\"writer_waits\"] for peer in peers):\n" ++
          "            raise SystemExit(\"Resolve the longer writer wait before dispatch for \" + run)\n" ++
          "    if kind == \"agents\" and item[\"repository\"].split(\"/\", 1)[1] + \"/\" + item[\"holder\"] in agents:\n" ++
          "        raise SystemExit(\"Holder already has an agent for \" + run)\n" ++
          "print(json.dumps(dict(rows=rows, targets=targets, target_refs=target_refs, maintenance=maintenance, preparations=preparations)))\n" ++
          "PYTHON"
      },
      .shell "dispatch" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}")
        ],
        run := "python3 \"$HOME/ai/spec-kit/workflows/openmath-cycle.py\" dispatch \".specify/workflows/runs/$RUN\""
      },
      .shell "check-returns" {
        json := true,
        env := [
          ("CYCLE", "{{ context.run_id }}"),
          ("DECISION", "{{ steps.dispatch.output.data.decision }}")
        ],
        run := "python3 - <<'PYTHON'\n" ++
          "import json, os\n" ++
          "from pathlib import Path\n" ++
          "root = Path(\".specify/workflows/runs\") / os.environ[\"CYCLE\"]\n" ++
          "steps = json.loads((root / \"state.json\").read_text())[\"step_results\"]\n" ++
          "approved = steps[\"check-dispatch\"][\"output\"][\"data\"]\n" ++
          "rows = approved[\"rows\"]\n" ++
          "targets = approved[\"targets\"]\n" ++
          "seen = set(steps[\"inspect-holds\"][\"output\"][\"data\"][\"receipts\"])\n" ++
          "priors = {item[\"run_id\"]: (item[\"prior\"] or {}).get(\"wait\") or {} for item in steps[\"inspect-holds\"][\"output\"][\"data\"][\"holds\"]}\n" ++
          "receipts = json.loads((root / \"receipts.json\").read_text())\n" ++
          "if receipts.keys() != targets.keys():\n" ++
          "    raise SystemExit(\"Reconcile every approved target and only those targets\")\n" ++
          "sent = False\n" ++
          "for run, chat in targets.items():\n" ++
          "    receipt = receipts[run]\n" ++
          "    row = rows[run]\n" ++
          "    if \"wait\" in receipt:\n" ++
          "        wait = receipt[\"wait\"]\n" ++
          "        if (\"message_id\" in receipt or wait[\"kind\"] not in {\"uncertain\", \"pause\", \"dependency\", \"agents\", \"quota\", \"writer\", \"space\"}\n" ++
          "                or not all(wait[k].strip() for k in (\"operation\", \"evidence\"))):\n" ++
          "            raise SystemExit(\"Identify the changed condition for \" + run)\n" ++
          "        prior = priors.get(run, {})\n" ++
          "        if wait[\"kind\"] == \"uncertain\" and prior.get(\"kind\") == \"uncertain\" and prior.get(\"operation\") == wait[\"operation\"] and not str(wait.get(\"filed\", \"\")).startswith(\"https://\"):\n" ++
          "            raise SystemExit(\"Route the repeated \" + wait[\"operation\"] + \" failure of \" + run + \" to a filed cause\")\n" ++
          "        row[\"wait\"] = wait\n" ++
          "        if wait[\"kind\"] != \"uncertain\":\n" ++
          "            row.pop(\"evidence_digest\", None)\n" ++
          "        continue\n" ++
          "    ref = receipt[\"chat\"]\n" ++
          "    if receipt[\"outcome\"] != \"delivered\" or ref != approved[\"target_refs\"][run]:\n" ++
          "        raise SystemExit(\"Confirm delivery to the approved holder for \" + run)\n" ++
          "    delivery = receipt[\"message_id\"].strip()\n" ++
          "    if not delivery or delivery in seen:\n" ++
          "        raise SystemExit(\"Supply a distinct confirmed delivery for \" + run)\n" ++
          "    if \"attachment\" in row and receipt.get(\"attachment_sha256\") != row[\"attachment\"]:\n" ++
          "        raise SystemExit(\"The recovery.md readback is not the approved attachment for \" + run)\n" ++
          "    seen.add(delivery)\n" ++
          "    row.update(delivery=delivery, last_sent=row[\"action\"], delivered_state={\"step\": row[\"step\"], \"updated\": row[\"updated\"]})\n" ++
          "    sent = True\n" ++
          "if sent != (os.environ[\"DECISION\"] == \"intervened\"):\n" ++
          "    raise SystemExit(\"The recovery decision must agree with actual deliveries\")\n" ++
          "print(json.dumps(rows))\n" ++
          "PYTHON"
      }
    ] [],
    .branch "host-operations" (condition! "{{ steps.select-lane.output.data.has_work == 'yes' }}") [
      .gate "host-work" {
        verdict := "host_result",
        first := "recorded",
        brief := .text ("The native dispatch steps are finished. Perform the following host operations under their existing authority. Give independent items to local `general` subagents in parallel. Check the named operation at its source. For GitHub evidence use the allowed `gh issue view` with comments or a bounded local reader. Never delegate dispatch, unblocking or research work.\n" ++
            "\n" ++
            "{{ steps.select-lane.output.data.tasks }}\n" ++
            "\n" ++
            "One local writer saves `.specify/workflows/runs/{{ context.run_id }}/work.json` keyed by item ID. Each value is {\"outcome\": \"done\" or \"obstacle\", \"evidence\": \"LOCATOR\"}. An unavailable capability is an obstacle. Retain any valid results already written for this run.\n" ++
            "\n" ++
            "recorded: every listed operation has a result and evidence.")
      },
      .shell "check-host-work" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}")
        ],
        run := "python3 \"$HOME/ai/spec-kit/workflows/openmath-cycle.py\" receipts \".specify/workflows/runs/$RUN\""
      }
    ] [],
    .shell "cycle-action-evidence" {
      json := true,
      env := [
        ("CYCLE", "{{ context.run_id }}")
      ],
      run := "python3 - <<'PYTHON'\n" ++
        "import json, os\n" ++
        "from pathlib import Path\n" ++
        "root = Path(\".specify/workflows/runs\") / os.environ[\"CYCLE\"]\n" ++
        "steps = json.loads((root / \"state.json\").read_text())[\"step_results\"]\n" ++
        "def data(step_id):\n" ++
        "    entry = steps.get(step_id) or {}\n" ++
        "    return (entry.get(\"output\") or {}).get(\"data\") or {} if entry.get(\"status\") == \"completed\" else {}\n" ++
        "plan = json.loads((root / \"plan.json\").read_text())\n" ++
        "actions = [row[\"id\"] for row in data(\"check-actions\").get(\"executed\", []) if row[\"exit\"] == 0]\n" ++
        "actions += [\"agents\"] if data(\"agents\").get(\"stopped\") else []\n" ++
        "actions += [\"dispatch\"] if data(\"dispatch\").get(\"decision\") == \"intervened\" else []\n" ++
        "work = json.loads((root / \"work.json\").read_text()) if (root / \"work.json\").is_file() else {}\n" ++
        "actions += [key for key, result in work.items() if result.get(\"outcome\") == \"done\"]\n" ++
        "recorded = [key for key, decision in plan[\"decisions\"].items() if decision[\"kind\"] == \"wait\"]\n" ++
        "rows = data(\"check-returns\")\n" ++
        "recovery_evidenced = any(isinstance(row, dict) and (\"delivery\" in row or \"wait\" in row) for row in rows.values())\n" ++
        "if not actions and not recorded and not recovery_evidenced:\n" ++
        "    raise SystemExit(\"Cycle recorded no concrete native action and no evidenced pause; settled alone cannot complete\")\n" ++
        "print(json.dumps({\"actions\": actions, \"recorded\": recorded, \"evidenced_pause\": bool(recorded) or recovery_evidenced}))\n" ++
        "PYTHON"
    }
  ]
}

end OpenMath.Definitions.OpenmathOrchestrator
