import Author

namespace OpenMath.Definitions.CoordinateWorkstream

def workflow : Workflow := {
  id := "coordinate-workstream",
  name := "Coordinate a durable workstream",
  version := "1.7.0",
  description := "Recover authorized work, organize and direct it through its existing owners, and verify the requested result",
  inputs := [
    .required "work_unit" "Stable identity of this authorized coordination assignment",
    .optional "resume_context" "work.md",
    .optional "block_reason",
    .optional "block_resolution",
    .optional "ground_result",
    .optional "act_result",
    .optional "verify_result",
    .optional "recover_capacity_result",
    .optional "prepare_workflow_result"
  ],
  steps := [
    .shell "portfolio-entry" {
      json := true,
      env := [
        ("RUN", "{{ context.run_id }}"),
        ("UNIT", "{{ inputs.work_unit }}")
      ],
      run := "python3 - <<'PYTHON'\n" ++
        "import json, os, subprocess\n" ++
        "unit = os.environ[\"UNIT\"]\n" ++
        "watch = json.loads(subprocess.check_output([\"sh\", \"-c\", 'if [ \"$(hostname)\" = racknerd-dd7c4e1 ]; then python3 \"$HOME/coordinator/scripts/commitment-watch\" gate; else ssh -o BatchMode=yes rack \\'python3 \"$HOME/coordinator/scripts/commitment-watch\" gate\\'; fi'], text=True))\n" ++
        "opened, history = watch[\"report\"].split(\"Open commitments:\\n\")\n" ++
        "current, records = history.split(\"Recorded drops:\\n\")\n" ++
        "drops, stalled = records.split(\"Driverless commissions now:\\n\")\n" ++
        "due = {line.strip().removeprefix(unit + \" due \") for line in current.splitlines()\n" ++
        "       if line.strip().startswith(unit + \" due \")}\n" ++
        "missed = sorted(stamp for stamp in due if \"  \" + unit + \" \" + stamp in drops.splitlines())\n" ++
        "idle = [line.split(\" of \", 1)[0].strip() for line in stalled.splitlines()\n" ++
        "        if line.partition(\" of \")[2].partition(\" idle since \")[0] == unit]\n" ++
        "watch[\"pending\"] = bool(missed or idle)\n" ++
        "if watch[\"pending\"]:\n" ++
        "    assignment = dict(coordinator=os.environ[\"RUN\"], workstream=unit, drops=missed, driverless=idle)\n" ++
        "    watch[\"recovery\"] = assignment\n" ++
        "    watch[\"report\"] += (\"Recovery assigned to this coordinator: \" + json.dumps(assignment) +\n" ++
        "        \"\\nReconcile each missed commitment and each named run through its designated driver. \"\n" ++
        "        \"Honor owner pauses and cancellations. Escalate a failed remedy at its owner. \"\n" ++
        "        \"Keep the original acceptance. Fulfilment requires a fresh clear watch for this assignment.\\n\")\n" ++
        "print(json.dumps(watch))\n" ++
        "PYTHON"
    },
    .gate "ground" {
      verdict := "ground_result",
      first := "one_off",
      alternatives := ["covered", "design"],
      brief := .text ("{{ steps.portfolio-entry.output.data.report }}Each open commitment above is updated, closed or escalated before it is due. A recorded drop stays recorded.\n" ++
          "\n" ++
          "Coordination {{ inputs.work_unit }}. Recover the request, every correction, existing native runs and the workspace constitution. Verify cited user turns with reading-transcripts. Save the private request verbatim in request.md. Record the exact deliverable, decision owner, driver and acceptance in work.md. Use ~/coordinator/engines.md for role authority. Keep each worker's run with that worker. OpenMath workers have one driver, the OpenCode orchestrator.\n" ++
          "\n" ++
          "Classify the assignment before acting. A single restart recovers one invocation. Recurrent missed starts require a decision about supervision. Use one_off only for an isolated assignment. For covered work record 'Workflow: NAME' with its installed workflow ID. When work is likely to recur and lacks a procedure, or a procedure repeatedly fails, choose design. Apply this to your own decisions. Preserve prior findings and compare contrary evidence at the same owner.\n" ++
          "\n" ++
          "A question alone requires an answer and grants no new work. For software, writing or research use its own workflow. Keep unrelated assignments moving.")
    },
    .branch "covered-work" (condition! "{{ steps.ground.output.choice == 'covered' }}") [
      .shell "existing-workflow" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}")
        ],
        run := "python3 - <<'PYTHON'\n" ++
          "import json, os\n" ++
          "from pathlib import Path\n" ++
          "run = Path('.specify/workflows/runs') / os.environ['RUN']\n" ++
          "import re\n" ++
          "name, = re.findall(r\"^Workflow: ([a-z0-9-]+)$\", (run / \"work.md\").read_text(), re.M)\n" ++
          "path = Path.home() / \"ai/spec-kit/workflows\" / (name + \".yml\")\n" ++
          "if not path.is_file():\n" ++
          "    raise SystemExit(\"Identify the installed workflow or use the design route\")\n" ++
          "print(json.dumps(dict(name=name)))\n" ++
          "PYTHON"
      }
    ] [],
    .branch "recurring-work" (condition! "{{ steps.ground.output.choice == 'design' }}") [
      .gate "prepare-workflow" {
        verdict := "prepare_workflow_result",
        first := "prepared",
        brief := .start ("Find the process feature in this workspace. Recover its open intervention with speckit-flow next RUN_ID. For a new intervention use ") "workflow-design" (" design:specs/FEATURE:INTERVENTION. Use the stable assignment identifier for INTERVENTION. A completed run belongs to its original decision.\n" ++
            "\n" ++
            "After completion put 'Design: RUN_ID' in this occurrence's work.md. Identify the consuming operation and its remaining acceptance. Resume with the installed procedure.")
      },
      .shell "use-workflow" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}")
        ],
        run := "python3 - <<'PYTHON'\n" ++
          "import json, os\n" ++
          "from pathlib import Path\n" ++
          "run = Path('.specify/workflows/runs') / os.environ['RUN']\n" ++
          "import hashlib, re\n" ++
          "design, = re.findall(r\"^Design: ([0-9a-f]+)$\", (run / \"work.md\").read_text(), re.M)\n" ++
          "state = json.loads((run.parent / design / \"state.json\").read_text())\n" ++
          "installed = state[\"step_results\"].get(\"installed\", {})\n" ++
          "if state[\"workflow_id\"] != \"workflow-design\" or state[\"status\"] != \"completed\" or installed.get(\"status\") != \"completed\":\n" ++
          "    raise SystemExit(\"Resume the design run through its delivery decision\")\n" ++
          "record = installed[\"output\"][\"data\"]\n" ++
          "path = Path.home() / \"ai/spec-kit/workflows\" / (record[\"name\"] + \".yml\")\n" ++
          "if hashlib.sha256(path.read_bytes()).hexdigest() != record[\"sha256\"]:\n" ++
          "    raise SystemExit(\"The installed workflow changed. Reconcile the design decision before use\")\n" ++
          "print(json.dumps(record))\n" ++
          "PYTHON"
      }
    ] [],
    .loop "coordination" (condition! "{{ steps.check-capacity.output.data.pending == true or steps.verify.output.choice != 'fulfilled' or steps.check-fulfilled.output.data.established != true or steps.portfolio-exit.output.data.pending == true }}") 100 [
      .shell "check-capacity" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}")
        ],
        run := "python3 - <<'PYTHON'\n" ++
          "import json, os, subprocess\n" ++
          "from pathlib import Path\n" ++
          "run = Path(\".specify/workflows/runs\") / os.environ[\"RUN\"]\n" ++
          "current = json.loads((run / \"state.json\").read_text())\n" ++
          "task = \"run-kPRjGqZI5gP1_\"\n" ++
          "if task not in current[\"inputs\"][\"work_unit\"] and ('workstream=\"' + task) not in (run / \"request.md\").read_text():\n" ++
          "    print(json.dumps({\"pending\": False, \"focus\": \"\"}))\n" ++
          "    raise SystemExit\n" ++
          "\n" ++
          "driver = Path.home() / \"gitclones/openmath-status/.specify/workflows/runs\"\n" ++
          "service = subprocess.check_output([\"systemctl\", \"--user\", \"show\", \"openmath-cycle.service\",\n" ++
          "                                   \"-p\", \"Result\", \"-p\", \"ActiveState\", \"-p\", \"ExecMainExitTimestamp\"], text=True)\n" ++
          "cycles = sorted((json.loads(p.read_text()) for p in driver.glob(\"*/state.json\")),\n" ++
          "                key=lambda c: c[\"created_at\"], reverse=True)\n" ++
          "open_work = {}\n" ++
          "if \"Result=success\" not in service.splitlines() or \"ActiveState=inactive\" not in service.splitlines() or not cycles or cycles[0][\"status\"] != \"completed\":\n" ++
          "    open_work[\"driver\"] = service + (cycles[0][\"run_id\"] + \" \" + cycles[0][\"status\"] if cycles else \"\")\n" ++
          "latest = next((c for c in cycles if c[\"workflow_id\"] == \"openmath-orchestrator\" and c[\"status\"] == \"completed\"\n" ++
          "               and (driver / c[\"run_id\"] / \"allocations.json\").is_file()), None)\n" ++
          "if not latest:\n" ++
          "    open_work[\"cycle\"] = \"No completed allocation\"\n" ++
          "else:\n" ++
          "    directory = driver / latest[\"run_id\"]\n" ++
          "    fleet = json.loads((directory / \"openmath-lanes.json\").read_text())\n" ++
          "    allocations = json.loads((directory / \"allocations.json\").read_text())\n" ++
          "    repairs = {entry[\"run_id\"]: dict(repository=repo, checkout=checkout, state=entry[\"state\"],\n" ++
          "               step=entry[\"step\"], holder=entry.get(\"holder\"), block=entry.get(\"block\"))\n" ++
          "               for repo, project in fleet.items()\n" ++
          "               for checkout, lanes in (project[\"lanes\"] or {}).items() for entry in lanes\n" ++
          "               if entry[\"workflow\"] == \"disk-repair\" and entry.get(\"run_id\")}\n" ++
          "    results = latest[\"step_results\"]\n" ++
          "    returns_data = results.get(\"check-returns\", {}).get(\"output\", {}).get(\"data\", {})\n" ++
          "    if not isinstance(returns_data, dict):\n" ++
          "        returns_data = {}\n" ++
          "    fit_failures = {}\n" ++
          "    for run_id, row in returns_data.items():\n" ++
          "        if not isinstance(row, dict):\n" ++
          "            continue\n" ++
          "        wait = row.get(\"wait\") if isinstance(row.get(\"wait\"), dict) else {}\n" ++
          "        if wait.get(\"kind\") == \"space\" or row.get(\"cause\") == \"capacity\":\n" ++
          "            fit_failures[run_id] = dict(repository=row.get(\"repository\"), checkout=row.get(\"checkout\"), cause=row.get(\"cause\"), wait=wait, owner=row.get(\"owner\"))\n" ++
          "    environment_failure = bool(fit_failures or any(entry[\"state\"] in {\"blocked\", \"failed\"} for entry in repairs.values()))\n" ++
          "    if repairs or environment_failure:\n" ++
          "        disk = dict(repairs=repairs, environment_failure=environment_failure, failures=fit_failures, dispatch=results[\"disk-repair\"][\"output\"][\"choice\"])\n" ++
          "        open_work[\"disk\"] = disk\n" ++
          "        if environment_failure and disk[\"dispatch\"] == \"none\":\n" ++
          "            ai = Path.home() / \"ai\"\n" ++
          "            index = json.loads((ai / \".specify/workflows/lanes.json\").read_text())\n" ++
          "            for checkout, lanes in index.items():\n" ++
          "                for lane in lanes:\n" ++
          "                    if lane[\"work_unit\"] != \"openmath-worker-shared-environment\":\n" ++
          "                        continue\n" ++
          "                    path = ai / checkout / \".specify/workflows/runs\" / lane[\"run_id\"] / \"state.json\"\n" ++
          "                    state = json.loads(path.read_text())\n" ++
          "                    if state[\"run_id\"] != lane[\"run_id\"] or state[\"inputs\"][\"work_unit\"] != lane[\"work_unit\"]:\n" ++
          "                        raise SystemExit(\"Resolve the stale environment binding at \" + str(path))\n" ++
          "                    if \"owner\" in disk:\n" ++
          "                        raise SystemExit(\"Reconcile conflicting environment assignments before dispatch\")\n" ++
          "                    disk[\"owner\"] = dict(path=str(path.resolve()), step=state[\"current_step_id\"],\n" ++
          "                                         status=state[\"status\"], block=state[\"inputs\"].get(\"block_reason\"))\n" ++
          "    for repo, item in allocations.items():\n" ++
          "        if item[\"state\"] == \"ready\" and not item.get(\"started\") or item[\"state\"] not in {\"ready\", \"not_ready\"} or (\n" ++
          "                item[\"state\"] == \"not_ready\" and item.get(\"issue\") and not item.get(\"held_by\")):\n" ++
          "            open_work[repo] = item.get(\"reason\", item[\"state\"])\n" ++
          "    checked = {}\n" ++
          "    earlier = {}\n" ++
          "    for cycle in cycles:\n" ++
          "        result = cycle[\"step_results\"].get(\"check-returns\", {})\n" ++
          "        if result.get(\"status\") == \"completed\":\n" ++
          "            for key, row in result[\"output\"][\"data\"].items():\n" ++
          "                if key in checked:\n" ++
          "                    earlier.setdefault(key, row)\n" ++
          "                else:\n" ++
          "                    checked[key] = (cycle[\"run_id\"], row)\n" ++
          "    for key, (source, row) in checked.items():\n" ++
          "        project = fleet.get(row[\"repository\"], {})\n" ++
          "        bindings = (project.get(\"bindings\") or {}).get(row[\"checkout\"], [])\n" ++
          "        if any(b[\"run_id\"] == key and b[\"status\"] == \"completed\" for b in bindings):\n" ++
          "            continue\n" ++
          "        if row[\"cause\"] == \"pause\":\n" ++
          "            continue\n" ++
          "        pending = {name: row[name] for name in (\"repository\", \"checkout\", \"work_unit\", \"step\", \"consumer\",\n" ++
          "                   \"owner\", \"cause\", \"delivery\", \"effect\", \"wait\") if name in row}\n" ++
          "        prior = earlier.get(key)\n" ++
          "        if prior and all(prior.get(k) == row[k] for k in (\"repository\", \"checkout\", \"work_unit\", \"step\")):\n" ++
          "            if row.get(\"wait\") and prior.get(\"wait\", {}).get(\"kind\") == row[\"wait\"][\"kind\"]:\n" ++
          "                pending[\"previous_wait\"] = prior[\"wait\"]\n" ++
          "            if prior.get(\"delivery\"):\n" ++
          "                pending[\"previous_delivery\"] = prior[\"delivery\"]\n" ++
          "        open_work[key] = dict(pending, cycle=source)\n" ++
          "previous = {}\n" ++
          "blocked = {}\n" ++
          "history = sorted((json.loads(p.read_text()) for p in run.parent.glob(\"*/state.json\") if p.parent != run),\n" ++
          "                 key=lambda s: s[\"updated_at\"], reverse=True)\n" ++
          "for attempt in history:\n" ++
          "    if attempt[\"workflow_id\"] != \"coordinate-workstream\" or not attempt[\"inputs\"][\"work_unit\"].startswith(task):\n" ++
          "        continue\n" ++
          "    steps = attempt[\"step_results\"]\n" ++
          "    reason = attempt[\"inputs\"].get(\"block_reason\")\n" ++
          "    if reason and not blocked:\n" ++
          "        keys = steps.get(\"check-capacity\", {}).get(\"output\", {}).get(\"data\", {}).get(\"open\", {})\n" ++
          "        shared = sorted(open_work.keys() & keys.keys())\n" ++
          "        if shared:\n" ++
          "            blocked = dict(run=attempt[\"run_id\"], step=attempt[\"current_step_id\"], reason=reason, keys=shared)\n" ++
          "    result = steps.get(\"check-uptake\", {})\n" ++
          "    if result.get(\"status\") == \"completed\":\n" ++
          "        for key, record in result[\"output\"][\"data\"].items():\n" ++
          "            if key in open_work:\n" ++
          "                previous.setdefault(key, record[\"evidence\"])\n" ++
          "focus = \"\"\n" ++
          "if open_work:\n" ++
          "    focus = (\"You are the coordinator. OpenMath’s OpenCode orchestrator alone selects and directs its workers. \"\n" ++
          "             \"Allocate capacity across owners and engines. Read check-capacity.output.data.open for \" + \", \".join(open_work) + \". \")\n" ++
          "    if blocked:\n" ++
          "        focus += (\"Recover the previous blocked attempt \" + blocked[\"run\"] + \" at \" + blocked[\"step\"] +\n" ++
          "                  \". Check its outstanding prerequisites against current owner executions before relying on its reasons. \")\n" ++
          "    disk = open_work.get(\"disk\", {})\n" ++
          "    if disk.get(\"environment_failure\") and disk[\"dispatch\"] == \"none\":\n" ++
          "        focus += (\"The last completed cycle recorded an environment operation-fit failure and dispatched no shared maintenance. Check for work already in progress. \"\n" ++
          "                  \"Inspect open.disk for the original operations and the environment assignment. \"\n" ++
          "                  \"Resolve the first unmet prerequisite with its owner. Commission eligible work there \"\n" ++
          "                  \"using available capacity outside the constrained VM, or attach to the active execution. \"\n" ++
          "                  \"Separate provider access, installation and publisher work. Do not wait for a release to arrange independent access. \"\n" ++
          "                  \"Preserve the existing repair, pins and floor. Verify resumption through the orchestrator’s evidence. \")\n" ++
          "    waits = [key for key, value in open_work.items() if isinstance(value, dict) and \"previous_wait\" in value]\n" ++
          "    if waits:\n" ++
          "        focus += (\"Compare successive waits for \" + \", \".join(waits) + \". Compare the pending operations with the orchestrator’s results. \"\n" ++
          "                  \"Commission external prerequisites. Leave checkout arbitration with the orchestrator. \")\n" ++
          "    focus += (\"Check each earlier delivery at its consumer, including assignments absent from the latest index. \"\n" ++
          "              \"Preserve active writers. Resolve order refusals at the planning owner independently of storage. \")\n" ++
          "focus += (\"Use specs/002-openmath-remediation/spec.md FR-009. Assess productive use of the 7-day allowance between actual resets. \"\n" ++
          "          \"Compare accepted work across projects with ready jobs left waiting, prerequisite delays and refill time. A point reading cannot measure the period. \"\n" ++
          "          \"Honor the 32-chat ceiling, task order and owner pauses. Keep scheduling with the sole driver. \")\n" ++
          "print(json.dumps({\"pending\": bool(open_work), \"cycle\": latest and latest[\"run_id\"], \"open\": open_work, \"previous\": previous, \"blocked\": blocked, \"focus\": focus}))\n" ++
          "PYTHON"
      },
      .shell "portfolio-cycle" {
        json := true,
        env := [
          ("RUN", "{{ context.run_id }}"),
          ("UNIT", "{{ inputs.work_unit }}")
        ],
        run := "python3 - <<'PYTHON'\n" ++
          "import json, os, subprocess\n" ++
          "unit = os.environ[\"UNIT\"]\n" ++
          "watch = json.loads(subprocess.check_output([\"sh\", \"-c\", 'if [ \"$(hostname)\" = racknerd-dd7c4e1 ]; then python3 \"$HOME/coordinator/scripts/commitment-watch\" gate; else ssh -o BatchMode=yes rack \\'python3 \"$HOME/coordinator/scripts/commitment-watch\" gate\\'; fi'], text=True))\n" ++
          "opened, history = watch[\"report\"].split(\"Open commitments:\\n\")\n" ++
          "current, records = history.split(\"Recorded drops:\\n\")\n" ++
          "drops, stalled = records.split(\"Driverless commissions now:\\n\")\n" ++
          "due = {line.strip().removeprefix(unit + \" due \") for line in current.splitlines()\n" ++
          "       if line.strip().startswith(unit + \" due \")}\n" ++
          "missed = sorted(stamp for stamp in due if \"  \" + unit + \" \" + stamp in drops.splitlines())\n" ++
          "idle = [line.split(\" of \", 1)[0].strip() for line in stalled.splitlines()\n" ++
          "        if line.partition(\" of \")[2].partition(\" idle since \")[0] == unit]\n" ++
          "watch[\"pending\"] = bool(missed or idle)\n" ++
          "if watch[\"pending\"]:\n" ++
          "    assignment = dict(coordinator=os.environ[\"RUN\"], workstream=unit, drops=missed, driverless=idle)\n" ++
          "    watch[\"recovery\"] = assignment\n" ++
          "    watch[\"report\"] += (\"Recovery assigned to this coordinator: \" + json.dumps(assignment) +\n" ++
          "        \"\\nReconcile each missed commitment and each named run through its designated driver. \"\n" ++
          "        \"Honor owner pauses and cancellations. Escalate a failed remedy at its owner. \"\n" ++
          "        \"Keep the original acceptance. Fulfilment requires a fresh clear watch for this assignment.\\n\")\n" ++
          "print(json.dumps(watch))\n" ++
          "PYTHON"
      },
      .gate "act" {
        verdict := "act_result",
        first := "acted",
        brief := .text ("{{ steps.portfolio-cycle.output.data.report }}{{ steps.check-capacity.output.data.focus }}{{ steps.check-fulfilled.output.data.reason }}Before dispatch, apply ~/coordinator/engines.md to the selected engine. Consult its owner, current allowance and dispatch policy. Use the GitHub activity cache for repository activity. Recover the original request, current work.md, actual workstream associations, native run/occurrence and execution state before acting. Organize, assign, direct, observe or reconcile only work within the user's authorization. Use the installed application CLI/API for its shared records and controls and the existing native tools for their own operations. Attach an existing execution rather than launching a duplicate; direct delegated work through its responsible supervisor. Do not prescribe a competing worker workflow, invent a stage result, decide the author's independent review, or repeat an unresolved mutation. Follow the actual owning workflow for substantive work. Record the actual action, native reference, outcome and evidence locator in work.md. Keep a blocked prerequisite at its owning run. Check what the current action requires. A missing delivery receipt prevents delivery. Continue authorized implementation and other independent work that does not require the receipt. A review belongs to the agent executing the owning review gate. An absent verdict file does not mean a reviewer is free to start. For another active author, inspect the current occurrence and the actual admitted executions. Leave reviewer dispatch to that author. On an authorized takeover, reconcile all prior admissions and returned reports for that run and review kind across workstreams immediately before dispatch. Count each completed independent report once, including adverse verdicts and reports on earlier revisions. An active or uncertain admission reserves its place until resolved. Replace a terminal attempt without a complete review at the same gate. After three reports assign open findings and continue under Review findings in the runbook. Preserve the actual verdicts and the delivery requirements.")
      },
      .branch "capacity-recovery" (condition! "{{ steps.check-capacity.output.data.pending == true }}") [
        .gate "recover-capacity" {
          verdict := "recover_capacity_result",
          first := "continue",
          brief := .text ("OpenMath still has outstanding work. Read check-capacity in this run's state.json. The open keys identify the driver, shared storage, refused repositories and affected runs. Each worker record names the cycle and the pending operation. Compare previous_wait and previous_delivery with this operation. Recover its original operation and last intervention from that cycle's check-returns. Check current evidence even for a run missing from the latest index. Preserve owner pauses.\n" ++
              "\n" ++
              "Work first on the prerequisite that releases the most eligible assignments. Keep independent work moving in parallel. Trace the existing repair through its own native occurrence and execution record. If it never started, secure uptake through its authorized engine. If it failed or returned unchanged, change the remedy or commission the missing prerequisite at its actual owner. For an oversized task use its planning route. Preserve the sole driver and all bindings. Do not direct workers.\n" ++
              "\n" ++
              "Compare blocked and previous in check-capacity. A prior block is evidence of an attempt only. Reopen the same repair when a new wake finds its prerequisite available. If a repair run has itself stopped, follow the failing prerequisite to its owner and obtain execution there. Reconcile service starts with the matching native cycle. An active driver reserves the driver key. Never restart it or infer recovery until that invocation finishes.\n" ++
              "\n" ++
              "Verify the intervention at the original operation. Record the affected keys, actual execution, changed input and consumer result in work.md. Continue to remeasure after an action. A new wake, a repeated diagnosis, a name, a send or progress elsewhere cannot discharge these keys. If all remaining operations depend on a running execution or unavailable prerequisite, use the native block here with its actual evidence and resumption condition. Do not poll or repeat the same action.\n" ++
              "\n" ++
              "Before continue, bind each changed remedy in the current work.md evidence with one line 'Recovery KEY PATH'. KEY is the affected check-capacity key. PATH is the absolute path in the responsible native run to the changed state.json, raw execution output (.log, .stdout, .stderr, .out) or repair diff (.patch, .diff). Use observed execution after this wake began. Inspect the result against that operation. Reusing a prior remedy or an unstarted admission fails check-uptake. If the check fails, preserve existing actions and resume it with corrected evidence. This establishes activity on a remedy only. The original consumer remains open until checked.\n" ++
              "\n" ++
              "When open.disk records an environment operation-fit failure without a dispatch, account for the shared repair independently. Use Recovery disk PATH for new execution at the bound environment owner. If that owner is running or still blocked while an independent remedy proceeds, include 'Dependency disk PATH' with the environment owner's state.json and identify the prerequisite and its resumption condition in work.md. A dependency cannot count as activity. If no owner is bound, locate or commission the shared environment assignment before claiming its work.\n" ++
              "\n" ++
              "For example, an editorial publication accounts for one author. A delivery to another author proves receipt. Check acceptance at that author's consumer. Distinguish a later build's space requirement from the next eligible step in each checkout. After exhausted maintenance, commission a different remedy through the storage owner and track resumption with the pinned dependencies.")
        },
        .shell "check-uptake" {
          json := true,
          env := [
            ("RUN", "{{ context.run_id }}")
          ],
          run := "python3 - <<'PYTHON'\n" ++
            "import hashlib, json, os\n" ++
            "from datetime import datetime\n" ++
            "from pathlib import Path\n" ++
            "run = Path(\".specify/workflows/runs\") / os.environ[\"RUN\"]\n" ++
            "current = json.loads((run / \"state.json\").read_text())\n" ++
            "pending = current[\"step_results\"][\"check-capacity\"][\"output\"][\"data\"][\"open\"]\n" ++
            "lines = (run / \"work.md\").read_text().splitlines()\n" ++
            "links = [line.split(maxsplit=2) for line in lines if line.startswith(\"Recovery \")]\n" ++
            "disk = pending.get(\"disk\", {})\n" ++
            "shared = disk.get(\"environment_failure\") and disk[\"dispatch\"] == \"none\"\n" ++
            "bound = disk.get(\"owner\", {}).get(\"path\")\n" ++
            "if shared and not any(key == \"disk\" for _, key, _ in links):\n" ++
            "    if not bound or \"Dependency disk \" + bound not in lines:\n" ++
            "        raise SystemExit(\"Account for the shared repair separately from progress elsewhere\")\n" ++
            "    state = json.loads(Path(bound).read_text())\n" ++
            "    if state[\"status\"] != \"running\" and not (state[\"status\"] == \"paused\" and state[\"inputs\"].get(\"block_reason\")):\n" ++
            "        raise SystemExit(\"The environment owner needs a new action. Inspect the original operation and resume recovery\")\n" ++
            "if not links:\n" ++
            "    raise SystemExit(\"Bind the affected key to observed owner execution in work.md, then resume this check\")\n" ++
            "results = {}\n" ++
            "for _, key, locator in links:\n" ++
            "    if key not in pending:\n" ++
            "        raise SystemExit(\"Use a current check-capacity key: \" + key)\n" ++
            "    evidence = Path(locator).expanduser().resolve(strict=True)\n" ++
            "    owner = next((p for p in evidence.parents if p.parent.parts[-3:] == (\".specify\", \"workflows\", \"runs\")), None)\n" ++
            "    if not owner or owner == run.resolve() or evidence.name in {\"request.md\", \"work.md\", \"workflow.yml\", \"inputs.json\", \"log.jsonl\"}:\n" ++
            "        raise SystemExit(\"Use the owning execution result for \" + key)\n" ++
            "    state = json.loads((owner / \"state.json\").read_text())\n" ++
            "    if key == \"disk\" and shared:\n" ++
            "        if state[\"inputs\"][\"work_unit\"] != \"openmath-worker-shared-environment\" or (bound and owner != Path(bound).parent):\n" ++
            "            raise SystemExit(\"Use execution from the bound shared environment owner\")\n" ++
            "    if state[\"run_id\"] != owner.name or state[\"workflow_id\"] == \"coordinate-workstream\":\n" ++
            "        raise SystemExit(\"Trace the actual repair execution for \" + key)\n" ++
            "    if state[\"workflow_id\"] == \"openmath-orchestrator\" and key not in {\"driver\", \"cycle\"}:\n" ++
            "        raise SystemExit(\"A scheduling pass cannot stand in for a repair of \" + key)\n" ++
            "    if evidence == owner / \"state.json\":\n" ++
            "        if state[\"current_step_index\"] == 0 and state[\"status\"] == \"paused\" and not state[\"inputs\"].get(\"block_reason\") and not any(step[\"status\"] == \"completed\" for step in state[\"step_results\"].values()):\n" ++
            "            raise SystemExit(\"Admission alone cannot establish uptake\")\n" ++
            "        value = [state[\"run_id\"], state[\"current_step_id\"], state[\"status\"], state[\"inputs\"].get(\"block_reason\")]\n" ++
            "        digest = hashlib.sha256(json.dumps(value).encode()).hexdigest()\n" ++
            "    else:\n" ++
            "        if evidence.suffix not in {\".log\", \".stdout\", \".stderr\", \".patch\", \".diff\", \".out\"}:\n" ++
            "            raise SystemExit(\"Supply native state, raw command output or the actual repair diff\")\n" ++
            "        with evidence.open(\"rb\") as stream:\n" ++
            "            digest = hashlib.file_digest(stream, \"sha256\").hexdigest()\n" ++
            "    if not evidence.stat().st_size or evidence.stat().st_mtime < datetime.fromisoformat(current[\"created_at\"]).timestamp():\n" ++
            "        raise SystemExit(\"No new owner execution observed for \" + key)\n" ++
            "    results[key] = {\"owner\": str(owner), \"evidence\": str(evidence), \"digest\": digest}\n" ++
            "for path in run.parent.glob(\"*/state.json\"):\n" ++
            "    prior = json.loads(path.read_text())[\"step_results\"].get(\"check-uptake\", {}).get(\"output\", {}).get(\"data\", {})\n" ++
            "    for key, record in results.items():\n" ++
            "        if record[\"digest\"] in prior.get(key, {}).get(\"seen\", []):\n" ++
            "            raise SystemExit(\"Unchanged repair for \" + key + \". Use the failed operation to obtain a different remedy.\")\n" ++
            "        record.setdefault(\"seen\", set()).update(prior.get(key, {}).get(\"seen\", []))\n" ++
            "for record in results.values():\n" ++
            "    record[\"seen\"] = sorted(record[\"seen\"] | {record[\"digest\"]})\n" ++
            "print(json.dumps(results))\n" ++
            "PYTHON"
        }
      ] [
        .gate "verify" {
          verdict := "verify_result",
          first := "fulfilled",
          alternatives := ["continue"],
          brief := .text ("Compare the result with the original assignment and latest corrections. Check native evidence and required independent verdicts at the actual owner. Honor an explicit set-aside. Fulfilled applies only to the requested scope.\n" ++
              "\n" ++
              "For design, verify the delivered decision and the recorded case. Assess future behaviour in ordinary work. For a diagnosis, cite the failed operation and the unmet prerequisite. For operational recovery, verify that operation under its assigned conditions. Check the affected declaration or consumer after a cognitive correction. A new worker, a receipt and an accepted result support different claims. Keep unrelated obligations at their owners.\n" ++
              "\n" ++
              "Continue with the next authorized action for unfinished work. Block only on an unavailable external prerequisite that prevents every remaining action. Record the affected operations, owners and resumption evidence in work.md. Resume the same run after a handoff.\n" ++
              "\n" ++
              "Answer the question asked. For design status use the delivery record. For live fleet status consult the current source. Give the outcome and material exceptions. A correction requires checking the affected decision and its consequences. Finish any existing obligation it exposes.\n" ++
              "\n" ++
              "Fulfilled counts only with authoritative state. Before fulfilled, add one line per result to work.md: 'Evidence commit CHECKOUT SHA' for a revision on the checkout's remote default branch, 'Evidence run PATH' for the state.json of a completed owner run, 'Evidence output PATH' for raw output (.log, .stdout, .stderr, .out, .exit) written by an owner run after this run began, or 'Evidence github API_PATH' for an issue or comment created after this run began. A worker's report, a delivery receipt, a session, a modified working tree or a stage transition is not a result. check-fulfilled reads these lines; if any fails, the run returns to act with the reason.")
        },
        .branch "fulfilled-evidence" (condition! "{{ steps.verify.output.choice == 'fulfilled' }}") [
          .shell "check-fulfilled" {
            json := true,
            env := [
              ("RUN", "{{ context.run_id }}")
            ],
            run := "python3 - <<'PYTHON'\n" ++
              "import json, os, subprocess\n" ++
              "from datetime import datetime\n" ++
              "from pathlib import Path\n" ++
              "run = Path(\".specify/workflows/runs\") / os.environ[\"RUN\"]\n" ++
              "began = datetime.fromisoformat(json.loads((run / \"state.json\").read_text())[\"created_at\"]).timestamp()\n" ++
              "lines = [line.split() for line in (run / \"work.md\").read_text().splitlines() if line.startswith(\"Evidence \")]\n" ++
              "OUTPUT = {\".log\", \".stdout\", \".stderr\", \".out\", \".exit\"}\n" ++
              "def owner_of(path):\n" ++
              "    return next((p for p in path.parents if p.parent.parts[-3:] == (\".specify\", \"workflows\", \"runs\")), None)\n" ++
              "def check(fields):\n" ++
              "    kind = fields[1] if len(fields) > 1 else \"\"\n" ++
              "    if kind == \"commit\" and len(fields) == 4:\n" ++
              "        checkout, sha = Path(fields[2]).expanduser(), fields[3]\n" ++
              "        git = [\"git\", \"-C\", str(checkout)]\n" ++
              "        if subprocess.run([*git, \"fetch\", \"-q\", \"origin\"], capture_output=True).returncode:\n" ++
              "            return \"cannot read the remote of \" + str(checkout)\n" ++
              "        head = subprocess.run([*git, \"symbolic-ref\", \"-q\", \"refs/remotes/origin/HEAD\"], capture_output=True, text=True).stdout.strip() or \"refs/remotes/origin/main\"\n" ++
              "        if subprocess.run([*git, \"merge-base\", \"--is-ancestor\", sha, head], capture_output=True).returncode:\n" ++
              "            return sha + \" is not on \" + head + \" of \" + str(checkout)\n" ++
              "        return None\n" ++
              "    if kind in {\"run\", \"output\"} and len(fields) == 3:\n" ++
              "        path = Path(fields[2]).expanduser().resolve()\n" ++
              "        if not path.is_file():\n" ++
              "            return str(path) + \" does not exist\"\n" ++
              "        owner = owner_of(path)\n" ++
              "        if owner is None or owner == run.resolve():\n" ++
              "            return str(path) + \" is not in another native run\"\n" ++
              "        state = json.loads((owner / \"state.json\").read_text())\n" ++
              "        if state.get(\"workflow_id\") == \"coordinate-workstream\":\n" ++
              "            return str(path) + \" belongs to a coordination run, not an owner\"\n" ++
              "        if kind == \"run\":\n" ++
              "            if path != owner / \"state.json\" or state.get(\"status\") != \"completed\":\n" ++
              "                return str(path) + \" is not the state of a completed run\"\n" ++
              "            return None\n" ++
              "        if path.suffix not in OUTPUT or not path.stat().st_size or path.stat().st_mtime < began:\n" ++
              "            return str(path) + \" is not raw output written after this run began\"\n" ++
              "        return None\n" ++
              "    if kind == \"github\" and len(fields) == 3:\n" ++
              "        found = subprocess.run([\"gh\", \"api\", fields[2]], capture_output=True, text=True)\n" ++
              "        if found.returncode:\n" ++
              "            return fields[2] + \" cannot be read from GitHub\"\n" ++
              "        created = json.loads(found.stdout).get(\"created_at\")\n" ++
              "        if not created or datetime.fromisoformat(created.replace(\"Z\", \"+00:00\")).timestamp() < began:\n" ++
              "            return fields[2] + \" was not created after this run began\"\n" ++
              "        return None\n" ++
              "    return \"unrecognized evidence line: \" + \" \".join(fields)\n" ++
              "failures = [reason for reason in map(check, lines) if reason]\n" ++
              "if not lines:\n" ++
              "    failures = [\"work.md has no Evidence line\"]\n" ++
              "reason = \"\" if not failures else \"Fulfilled was not established: \" + \"; \".join(failures) + \". Continue the work or record authoritative evidence, then verify again. \"\n" ++
              "print(json.dumps({\"established\": not failures, \"reason\": reason, \"evidence\": [\" \".join(fields[1:]) for fields in lines]}))\n" ++
              "PYTHON"
          },
          .shell "portfolio-exit" {
            json := true,
            env := [
              ("RUN", "{{ context.run_id }}"),
              ("UNIT", "{{ inputs.work_unit }}")
            ],
            run := "python3 - <<'PYTHON'\n" ++
              "import json, os, subprocess\n" ++
              "unit = os.environ[\"UNIT\"]\n" ++
              "watch = json.loads(subprocess.check_output([\"sh\", \"-c\", 'if [ \"$(hostname)\" = racknerd-dd7c4e1 ]; then python3 \"$HOME/coordinator/scripts/commitment-watch\" gate; else ssh -o BatchMode=yes rack \\'python3 \"$HOME/coordinator/scripts/commitment-watch\" gate\\'; fi'], text=True))\n" ++
              "opened, history = watch[\"report\"].split(\"Open commitments:\\n\")\n" ++
              "current, records = history.split(\"Recorded drops:\\n\")\n" ++
              "drops, stalled = records.split(\"Driverless commissions now:\\n\")\n" ++
              "due = {line.strip().removeprefix(unit + \" due \") for line in current.splitlines()\n" ++
              "       if line.strip().startswith(unit + \" due \")}\n" ++
              "missed = sorted(stamp for stamp in due if \"  \" + unit + \" \" + stamp in drops.splitlines())\n" ++
              "idle = [line.split(\" of \", 1)[0].strip() for line in stalled.splitlines()\n" ++
              "        if line.partition(\" of \")[2].partition(\" idle since \")[0] == unit]\n" ++
              "watch[\"pending\"] = bool(missed or idle)\n" ++
              "if watch[\"pending\"]:\n" ++
              "    assignment = dict(coordinator=os.environ[\"RUN\"], workstream=unit, drops=missed, driverless=idle)\n" ++
              "    watch[\"recovery\"] = assignment\n" ++
              "    watch[\"report\"] += (\"Recovery assigned to this coordinator: \" + json.dumps(assignment) +\n" ++
              "        \"\\nReconcile each missed commitment and each named run through its designated driver. \"\n" ++
              "        \"Honor owner pauses and cancellations. Escalate a failed remedy at its owner. \"\n" ++
              "        \"Keep the original acceptance. Fulfilment requires a fresh clear watch for this assignment.\\n\")\n" ++
              "print(json.dumps(watch))\n" ++
              "PYTHON"
          }
        ] []
      ]
    ],
    .branch "not-fulfilled" (condition! "{{ steps.check-capacity.output.data.pending == true or steps.verify.output.choice != 'fulfilled' or steps.check-fulfilled.output.data.established != true or steps.portfolio-exit.output.data.pending == true }}") [
      .halt "coordination-not-complete" "Original coordination obligation remains unresolved; preserve its native run and evidence" true false
    ] []
  ]
}

end OpenMath.Definitions.CoordinateWorkstream
