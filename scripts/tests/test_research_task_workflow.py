import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

import yaml


def fixture_commission(
    *,
    investigation_run,
    issue,
    workflow,
    checkout,
    route,
    feature=None,
    tasks=(),
    delivery,
):
    slug = issue.split("#", 1)[0]
    review_run = "deadbeef" if investigation_run != "deadbeef" else "beefdead"
    evidence = [f"{feature or issue} fixture causal evidence"]
    conclusion = {
        "kind": "narrative",
        "premise": f"The {workflow} repair for {issue} is owned by its declared workflow",
        "conclusion": f"Commission {workflow} for {issue}",
    }
    owner = {"kind": "workflow", "locator": f"{feature}/tasks.md" if feature else issue}
    commission = {
        "issue": issue,
        "assignment": {"issue": issue, "feature": feature, "tasks": list(tasks)},
        "admission": {
            "kind": "accepted-independent-assessment",
            "investigation_run": investigation_run,
            "review_run": review_run,
            "review_workflow": "review",
            "review_status": "completed",
            "request_sha256": "0" * 64,
            "conclusion": conclusion,
            "owner": owner,
            "evidence": evidence,
        },
        "conclusion": conclusion,
        "owner": owner,
        "evidence": evidence,
        "repository": slug,
        "checkout": str(checkout),
        "repair_workflow": workflow,
        "route": route,
        "delivery": delivery,
        "original_operation": {
            "operation": ["speckit-flow", "assign", slug],
            "expected_evidence": [f"{issue} assignment"],
        },
        "red_regression": None,
        "enforcement": "pending",
    }
    sha256 = hashlib.sha256(
        json.dumps(commission, sort_keys=True, separators=(",", ":")).encode()
    ).hexdigest()
    return {"commission": commission, "sha256": sha256}


class ResearchTaskWorkflowTest(unittest.TestCase):
    def test_mathematical_proof_requires_completed_statement_workflow(self):
        self.exercise("missing-statement")

    def test_fixed_task_review_recovery_and_publication(self):
        self.exercise("git")

    def test_frozen_result_consumer_recovers_completed_native_review(self):
        self.exercise("legacy-result")

    def test_external_delivery_requires_independent_acceptance(self):
        self.exercise("independent")

    def test_changed_bound_feature_artifact_returns_to_planning(self):
        self.exercise("feature-change")

    def test_debt_and_owned_files_keep_the_approved_plan(self):
        self.exercise("owned-change")

    def test_plan_changed_during_the_result_review_returns_to_planning(self):
        self.exercise("change-in-review")

    def test_plan_changed_at_delivery_returns_to_planning(self):
        self.exercise("change-at-delivery")

    def test_planner_reviews_and_publication(self):
        self.exercise("planning")

    def test_planning_rejections_require_the_affected_independent_review(self):
        self.exercise("planning-repair")

    def test_obstruction_returns_to_scouting_without_using_an_attempt(self):
        workflow = yaml.safe_load(
            (
                Path(__file__).resolve().parents[2]
                / "spec-kit/workflows/research-task.yml"
            ).read_text()
        )

        def walk(steps):
            for step in steps:
                yield step
                for key in ("steps", "then", "else"):
                    yield from walk(step.get(key, []))

        attempts = next(
            step for step in walk(workflow["steps"]) if step["id"] == "proof-attempts"
        )
        diagnosis = next(
            step for step in walk(attempts["steps"]) if step["id"] == "diagnose-attempt"
        )
        self.assertIn("new_obstruction", diagnosis["options"])
        self.assertIn("scout.md", diagnosis["message"])
        counters = [
            step["id"]
            for step in walk(attempts["steps"])
            if step["type"] == "shell"
            and step["run"].rstrip().endswith('attempt "$NATIVE_RUN_ID"')
        ]
        self.assertEqual(counters, ["count-attempt"])
        ids = [step["id"] for step in attempts["steps"]]
        self.assertEqual(ids[ids.index("solve-mathematical-task") + 1], "count-attempt")
        branch = next(
            step for step in attempts["steps"] if step["id"] == "rejected-attempt"
        )
        self.assertNotIn("count-attempt", [step["id"] for step in walk(branch["then"])])

    def exercise(self, publication_kind):
        with tempfile.TemporaryDirectory(prefix="research-task-test-") as temp:
            home = Path(temp)
            shared = home / "ai"
            source = Path(__file__).resolve().parents[2]
            workspace = home / "project"
            shared.mkdir()
            workspace.mkdir()
            env = {
                **os.environ,
                "HOME": str(home),
                "GIT_CONFIG_GLOBAL": "/dev/null",
                "GIT_CONFIG_SYSTEM": "/dev/null",
                "GIT_AUTHOR_NAME": "Workflow fixture",
                "GIT_AUTHOR_EMAIL": "fixture@example.invalid",
                "GIT_COMMITTER_NAME": "Workflow fixture",
                "GIT_COMMITTER_EMAIL": "fixture@example.invalid",
                "SPECIFY_INIT_DIR": str(workspace),
                "UV_CACHE_DIR": subprocess.check_output(
                    ["uv", "cache", "dir"], text=True
                ).strip(),
                "UV_PYTHON_INSTALL_DIR": os.environ.get(
                    "UV_PYTHON_INSTALL_DIR", str(Path.home() / ".local/share/uv/python")
                ),
            }
            env.pop("GIT_INDEX_FILE", None)
            env.pop("SPECKIT_GIT_RUN", None)
            env.pop("SPECKIT_GIT_STEP", None)
            env.pop("SPECKIT_COMMIT_MESSAGE_FILE", None)

            def command(*args, cwd=workspace, data=None, ok=True, extra_env=None):
                result = subprocess.run(
                    list(map(str, args)),
                    cwd=cwd,
                    env={**env, **(extra_env or {})},
                    input=data,
                    capture_output=True,
                    text=True,
                    timeout=60,
                )
                if ok:
                    detail = result.stdout + result.stderr
                    if result.returncode:
                        for state_path in (workspace / ".specify/workflows/runs").glob(
                            "*/state.json"
                        ):
                            failed = json.loads(state_path.read_text())
                            if failed["status"] == "failed":
                                detail += json.dumps(
                                    failed["step_results"].get(
                                        failed["current_step_id"]
                                    ),
                                    indent=2,
                                )
                    self.assertEqual(result.returncode, 0, detail)
                return result

            key = home / ".local/state/speckit-review/authority"
            key.parent.mkdir(parents=True)
            command("ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", key)
            signer = "speckit-research-review " + " ".join(
                key.with_suffix(".pub").read_text().split()[:2]
            )
            (shared / "scripts").mkdir()
            (shared / "spec-kit/workflows").mkdir(parents=True)
            runner = shared / "scripts/speckit-flow"
            shutil.copy2(source / "scripts/speckit-flow", runner)
            for name in (
                "lean_statement.py",
                "lean_actions.py",
            ):
                shutil.copy2(source / "scripts" / name, shared / "scripts" / name)
            shutil.copy2(
                source / "spec-kit/workflows/git-stage.py",
                shared / "spec-kit/workflows/git-stage.py",
            )
            workflows = shared / "spec-kit/workflows"

            def admit(definition):
                manifest = workflows / "formal/manifest.json"
                record = json.loads(manifest.read_text())
                record["native"][definition.name] = hashlib.sha256(definition.read_bytes()).hexdigest()
                manifest.write_text(json.dumps(record))

            binary = shared / "spec-kit/workflows/formal/.lake/build/bin/flow"
            binary.parent.mkdir(parents=True)
            binary.symlink_to(source / "spec-kit/workflows/formal/.lake/build/bin/flow")
            shutil.copy2(source / "spec-kit/workflows/formal/manifest.json", shared / "spec-kit/workflows/formal")
            (workflows / "research-review.allowed-signers").write_text(
                signer + "\n"
            )
            old_signer = (
                (source / "spec-kit/workflows/research-review.allowed-signers")
                .read_text()
                .strip()
            )
            helper_blobs = set()
            shutil.copytree(
                source / "spec-kit/workflows/review-policies",
                workflows / "review-policies",
            )
            for name in (
                "research-task.yml",
                "research-plan.yml",
                "review.yml",
                "systemic-investigation.yml",
            ):
                workflow = (source / "spec-kit/workflows" / name).read_text()
                helper_blobs.update(
                    re.findall(r"cat-file blob ([0-9a-f]{40})", workflow)
                )
                (workflows / name).write_text(workflow.replace(old_signer, signer))
                admit(workflows / name)
            if publication_kind == "legacy-result":
                legacy = command(
                    "git",
                    "show",
                    "ea9b0915de8ac71cb55e47e9baaaab1359c0edc0:spec-kit/workflows/research-task.yml",
                    cwd=source,
                ).stdout
                helper_blobs.update(re.findall(r"cat-file blob ([0-9a-f]{40})", legacy))
            command("git", "init", "-q", cwd=shared)
            for revision in helper_blobs:
                content = command(
                    "git", "cat-file", "blob", revision, cwd=source
                ).stdout
                stored = command(
                    "git", "hash-object", "-w", "--stdin", cwd=shared, data=content
                ).stdout.strip()
                self.assertEqual(stored, revision)
            command("git", "add", ".", cwd=shared)
            command("git", "commit", "-qm", "Native fixture", cwd=shared)

            command("git", "init", "-q", "-b", "main")
            feature = "specs/001-fixture"
            feature_dir = workspace / feature
            feature_dir.mkdir(parents=True)
            spec = workspace / ".specify"
            (spec / "memory").mkdir(parents=True)
            (spec / "memory/constitution.md").write_text(
                "Follow the approved task order.\n"
            )
            (spec / "integration.json").write_text(
                json.dumps(
                    {
                        "version": "1.4.4",
                        "integration_state_schema": 1,
                        "installed_integrations": ["claude"],
                        "integration_settings": {
                            "claude": {"script": "sh", "invoke_separator": "-"}
                        },
                        "integration": "claude",
                        "default_integration": "claude",
                    }
                )
            )
            (workspace / ".gitignore").write_text(".specify/workflows/\n")
            (feature_dir / "spec.md").write_text(
                "Change the assigned source, preserving other work.\n"
            )
            (feature_dir / "plan.md").write_text(
                "Implement in the order in tasks.md.\n"
            )
            roadmap = feature_dir / "category-versions.md"
            roadmap.write_text("Approved category order.\n")
            tasks = feature_dir / "tasks.md"
            original = "# Tasks\n\n## Order\nT001 before T002. T003 is independent.\n\n- [ ] T001 Change a.txt.\n- [ ] T002 Change b.txt.\n- [ ] T003 [P] Change c.txt.\n"
            if publication_kind == "owned-change":
                original = (
                    "# Tasks\n\n## Order\nT001 before T002. T003 is independent.\n\n"
                    f"### Unit 1: T001\nPaths: a.txt, {feature}/contracts/**, {feature}/plan.md\n"
                    "- [ ] T001 Change a.txt.\n"
                    "### Unit 2: T002\nPaths: b.txt\n- [ ] T002 Change b.txt.\n"
                    "### Unit 3: T003\nPaths: c.txt\n- [ ] T003 [P] Change c.txt.\n"
                )
            tasks.write_text(original)
            (workspace / "a.txt").write_text("old\n")
            (workspace / "b.txt").write_text("old\n")
            (workspace / "c.txt").write_text("old\n")
            command("git", "add", ".")
            command("git", "commit", "-qm", "Approved fixture")
            plan = command("git", "rev-parse", "HEAD").stdout.strip()
            command(
                "git", "remote", "add", "origin", "https://github.com/fixture/project"
            )
            bare = home / "remote.git"
            command("git", "init", "-q", "--bare", bare)
            command(
                "git",
                "config",
                f"url.{bare}.insteadOf",
                "https://github.com/fixture/project",
            )
            command("git", "push", "-q", "origin", "main")
            authority = "Local structural test fixture; not a real task approval or reviewer verdict."
            identity = feature + ":T001"
            domain = (
                "mathematical-research"
                if publication_kind == "missing-statement"
                else "software"
            )

            def allocation(revision=plan):
                return command(
                    binary,
                    "review",
                    "authorize",
                    "fixture/project",
                    "task",
                    identity,
                    feature,
                    domain,
                    authority,
                    "T001",
                    revision,
                ).stdout.strip()

            def establish_commission(
                task_ids=("T001",), work_unit=None, cwd=workspace, extra_env=None
            ):
                investigation = json.loads(
                    command(
                        runner,
                        "start",
                        "--workflow",
                        "systemic-investigation",
                        "fixture/project#1",
                        cwd=cwd,
                        extra_env=extra_env,
                    ).stdout
                )
                sealed = fixture_commission(
                    investigation_run=investigation["run_id"],
                    issue="fixture/project#1",
                    workflow="research-task",
                    checkout=Path(cwd).resolve(),
                    route={
                        "kind": "start",
                        "workflow": "research-task",
                        "work_unit": work_unit or identity,
                        "feature": feature,
                        "tasks": list(task_ids),
                    },
                    feature=feature,
                    tasks=tuple(task_ids),
                    delivery={
                        "kind": "existing-workflow-delivery",
                        "workflow": "research-task",
                    },
                )
                directory = (
                    Path(cwd) / ".specify/workflows/runs" / investigation["run_id"]
                )
                (directory / "commission.json").write_text(
                    json.dumps(sealed, sort_keys=True) + "\n"
                )
                (directory / "invalidation.json").unlink(missing_ok=True)
                return investigation["run_id"]

            def start(revision=plan):
                establish_commission()
                return json.loads(
                    command(
                        runner,
                        "start",
                        "--workflow",
                        "research-task",
                        "--feature",
                        feature,
                        "--tasks",
                        "T001",
                        "--plan-revision",
                        revision,
                        "--domain",
                        domain,
                        "--authority",
                        authority,
                        "--allocation",
                        allocation(revision),
                        identity,
                    ).stdout
                )

            def advance(state, result, *extra):
                return json.loads(
                    command(
                        runner,
                        "advance",
                        state["run_id"],
                        state["occurrence_id"],
                        result,
                        *extra,
                    ).stdout
                )

            def fixture_review(directory, disposition, publication=None):
                request = (
                    directory.relative_to(workspace)
                    if directory.is_absolute()
                    else directory
                )

                def lanes():
                    return json.loads(
                        (workspace / ".specify/workflows/lanes.json").read_text()
                    )["."]

                def author_lane():
                    return next(
                        entry
                        for entry in lanes()
                        if entry["run_id"] == request.parts[-3]
                    )

                refused_early = author_lane()["status"] == "failed"
                self.assertEqual(author_lane()["state"], "review_pending")
                review = json.loads(
                    command(
                        runner,
                        "start",
                        "--workflow",
                        "review",
                        "--holder",
                        "chat-reviewer",
                        "--request",
                        request,
                        f"review:{request}",
                    ).stdout
                )
                self.assertEqual(review["current_step_id"], "reconstruct", review)
                self.assertEqual(author_lane()["state"], "review_running")
                self.assertEqual(
                    [
                        (entry["holder"], entry["request"])
                        for entry in lanes()
                        if entry["run_id"] == review["run_id"]
                    ],
                    [("chat-reviewer", str(request))],
                )
                policies = json.loads(
                    (workspace / request / "policies.json").read_text()
                )
                (workspace / request / "reconstruction.md").write_text(
                    "Fixture reconstruction; not a real reading.\n"
                )
                review = advance(review, "written")
                self.assertEqual(review["current_step_id"], "judge", review)
                failed = (
                    None
                    if disposition == "accepted"
                    else next(
                        policy["id"]
                        for policy in policies
                        if policy["on_fail"] == disposition
                    )
                )
                judged = {
                    "policies": [
                        {
                            "policy": policy["id"],
                            "result": "fail",
                            "evidence": ["Local fixture source"],
                            "finding": "Fixture correction",
                        }
                        if policy["id"] == failed
                        else {
                            "policy": policy["id"],
                            "result": "pass",
                            "evidence": ["Local fixture source"],
                        }
                        for policy in policies
                    ]
                }
                if publication:
                    judged["publication"] = publication
                (workspace / request / "findings.json").write_text(json.dumps(judged))
                review = advance(review, "judged")
                self.assertEqual(review["status"], "completed", review)
                self.assertEqual(
                    author_lane()["state"],
                    "failed" if refused_early else "review_issued",
                )
                self.assertNotIn(
                    review["run_id"], [entry["run_id"] for entry in lanes()]
                )
                verdict = json.loads((workspace / request / "verdict.json").read_text())
                self.assertEqual(verdict["verdict"], disposition, verdict)
                if failed:
                    self.assertEqual(
                        verdict["findings"], [failed + ": Fixture correction"], verdict
                    )

            if publication_kind == "missing-statement":
                result = command(
                    runner,
                    "start",
                    "--workflow",
                    "research-task",
                    "--feature",
                    feature,
                    "--tasks",
                    "T001",
                    "--plan-revision",
                    plan,
                    "--domain",
                    domain,
                    "--authority",
                    authority,
                    "--allocation",
                    allocation(),
                    identity,
                    ok=False,
                )
                self.assertNotEqual(result.returncode, 0, result.stdout + result.stderr)
                self.assertIn("--statement-run", result.stderr)
                self.assertIn("completed statement workflow", result.stderr)
                return

            if publication_kind == "feature-change":
                roadmap.write_text("Changed governing category order.\n")
                state = start()
                self.assertEqual(state["current_step_id"], "await-plan", state)
                return

            if publication_kind == "owned-change":
                debt = feature_dir / "debt.md"
                debt.write_text("| D1 | Fixture debt row of a later review |\n")
                contract = feature_dir / "contracts/a.md"
                contract.parent.mkdir()
                contract.write_text("Fixture contract that T001 owns.\n")
                command("git", "add", "--", feature)
                command("git", "commit", "-qm", "Debt row and owned contract")
                state = start()
                self.assertEqual(state["current_step_id"], "execute-task", state)
                handed = command(runner, "next", state["run_id"], "--holder", "chat-author")
                self.assertIn("chat-author", json.loads(handed.stdout)["assignment"])
                debt.write_text("| D2 | Second fixture debt row |\n")
                (feature_dir / "plan.md").write_text("Implement in another order.\n")
                roadmap.write_text("Changed governing category order.\n")
                command("git", "add", "--", feature)
                command("git", "commit", "-qm", "Changed plan beside a debt row")
                refused = command(
                    runner,
                    "advance",
                    state["run_id"],
                    state["occurrence_id"],
                    "submitted",
                    ok=False,
                )
                self.assertNotEqual(refused.returncode, 0, refused.stdout)
                self.assertIn(
                    f"Governing feature artifacts changed: {feature}/category-versions.md, {feature}/plan.md.",
                    refused.stderr,
                )
                self.assertNotIn("debt.md", refused.stderr)
                self.assertNotIn("contracts/a.md", refused.stderr)
                for part in ("await-plan", "revised", "--plan-revision", "--authority", "--allocation"):
                    self.assertIn(part, refused.stderr)
                state = advance(state, "plan_defect")
                self.assertEqual(state["current_step_id"], "await-plan", state)
                return

            if publication_kind in {"change-in-review", "change-at-delivery"}:
                state = start()
                self.assertEqual(state["current_step_id"], "execute-task", state)
                run = spec / "workflows/runs" / state["run_id"]
                (workspace / "a.txt").write_text("Reviewed candidate\n")
                command("git", "commit", "-qm", "Candidate", "--", "a.txt")
                (run / "commits.txt").write_text(command("git", "rev-parse", "HEAD").stdout)
                (run / "work.md").write_text("Fixture only: one candidate commit.\n")
                state = advance(state, "submitted")
                self.assertEqual(state["current_step_id"], "await-result-review", state)
                record = json.loads((run / "state.json").read_text())["step_results"][
                    "prepare-result-review"
                ]["output"]["data"]
                fixture_review(
                    workspace / record["directory"],
                    "accepted",
                    {"kind": "git", "ref": "refs/heads/main"},
                )
                if publication_kind == "change-at-delivery":
                    state = advance(state, "received")
                    self.assertEqual(state["current_step_id"], "deliver-task", state)
                (feature_dir / "plan.md").write_text("Implement in another order.\n")
                command("git", "commit", "-qm", "Changed plan", "--", feature + "/plan.md")
                if publication_kind == "change-at-delivery":
                    state = advance(state, "submitted")
                else:
                    state = json.loads(command(runner, "receive", state["run_id"]).stdout)
                self.assertEqual(state["current_step_id"], "await-plan", state)
                return

            if publication_kind == "legacy-result":
                definition = workflows / "research-task.yml"
                current_definition = definition.read_bytes()
                installed = '"$HOME/ai/spec-kit/workflows/formal/.lake/build/bin/flow" review '
                definition.write_text(
                    legacy.replace(old_signer, signer).replace('python3 -c "$helper" ', installed)
                )
                admit(definition)
                command("git", "switch", "-qc", "wt248-t364")
                author = start()
                definition.write_bytes(current_definition)
                admit(definition)
                self.assertEqual(author["current_step_id"], "execute-task", author)
                run = spec / "workflows/runs" / author["run_id"]
                commits = []
                for n in range(4):
                    (workspace / "a.txt").write_text(f"Reviewed candidate {n}\n")
                    command("git", "commit", "-qm", f"Candidate {n}", "--", "a.txt")
                    commits.append(command("git", "rev-parse", "HEAD").stdout.strip())
                (run / "commits.txt").write_text("\n".join(commits) + "\n")
                (run / "work.md").write_text("Fixture only: four candidate commits.\n")
                author = advance(author, "submitted")
                self.assertEqual(
                    author["current_step_id"], "await-result-review", author
                )
                state_file = run / "state.json"
                record = json.loads(state_file.read_text())["step_results"][
                    "prepare-result-review"
                ]["output"]["data"]
                directory = workspace / record["directory"]
                fixture_review(
                    directory,
                    "accepted",
                    {"kind": "git", "ref": "refs/heads/wt248-t364"},
                )
                request = json.loads((directory / "request.json").read_text())
                self.assertEqual(request["candidate"]["commits"], commits)
                receipt = directory / "receipt.json"
                self.assertEqual(
                    set(json.loads(receipt.read_text())), {"payload", "review_run"}
                )
                frozen = {
                    path: path.read_bytes()
                    for path in directory.iterdir()
                    if path.is_file()
                }
                command("git", "push", "-q", "origin", "wt248-t364")
                author = advance(author, "received")
                self.assertEqual(author["current_step_id"], "deliver-task", author)
                self.assertEqual(author["binding"]["task_ids"], "T001")
                author = advance(author, "submitted")
                self.assertEqual(author["current_step_id"], "complete-task", author)
                tasks.write_text(original.replace("- [ ] T001", "- [x] T001"))
                command(
                    "git",
                    "commit",
                    "-qm",
                    "Complete only the assigned task",
                    "--",
                    tasks,
                )
                continuation = spec / "workflows/runs" / author["run_id"]
                (continuation / "completion.txt").write_text(
                    command("git", "rev-parse", "HEAD").stdout
                )
                command("git", "push", "-q", "origin", "wt248-t364")
                author = advance(author, "submitted")
                self.assertEqual(author["status"], "completed", author)
                self.assertEqual({path: path.read_bytes() for path in frozen}, frozen)
                self.assertIn("- [ ] T002", tasks.read_text())
                return

            if publication_kind in {"planning", "planning-repair"}:
                identity = feature + ":planning"
                signed = command(
                    binary,
                    "review",
                    "authorize",
                    "fixture/project",
                    "planner",
                    identity,
                    feature,
                    "software",
                    authority,
                ).stdout.strip()
                state = json.loads(
                    command(
                        runner,
                        "start",
                        "--workflow",
                        "research-plan",
                        "--feature",
                        feature,
                        "--domain",
                        "software",
                        "--authority",
                        authority,
                        "--allocation",
                        signed,
                        identity,
                    ).stdout
                )
                self.assertEqual(state["current_step_id"], "intake", state)
                run = spec / "workflows/runs" / state["run_id"]
                state = advance(state, "grounded")
                revisions = []

                def submit_phase(state, phase, verdict="accepted", choice="submitted"):
                    step, filename = {
                        "design": ("design", "research.md"),
                        "spec": ("specify", "spec.md"),
                        "plan": ("prepare-tasks", "tasks.md"),
                    }[phase]
                    self.assertEqual(state["current_step_id"], step, state)
                    if choice == "submitted":
                        path = feature_dir / filename
                        original_content = path.read_text() if path.exists() else ""
                        path.write_text(
                            original_content + "\nReviewed fixture planning artifact.\n"
                        )
                        command("git", "add", path)
                        command("git", "commit", "-qm", "Fixture " + phase, "--", path)
                        revisions.append(
                            command("git", "rev-parse", "HEAD").stdout.strip()
                        )
                    (run / "commits.txt").write_text("\n".join(revisions) + "\n")
                    (run / "work.md").write_text(
                        "Fixture only: " + phase + " candidate.\n"
                    )
                    state = advance(state, choice)
                    self.assertEqual(
                        state["current_step_id"], "await-" + phase + "-review", state
                    )
                    review = (
                        workspace
                        / json.loads((run / "state.json").read_text())["step_results"][
                            "prepare-" + phase + "-review"
                        ]["output"]["data"]["directory"]
                    )
                    unissued = command(runner, "receive", state["run_id"], ok=False)
                    self.assertNotEqual(unissued.returncode, 0, unissued.stdout)
                    self.assertIn("receipt.json does not exist", unissued.stderr)
                    fixture_review(
                        review,
                        verdict,
                        {"kind": "git", "ref": "refs/heads/main"}
                        if phase == "plan" and verdict == "accepted"
                        else None,
                    )
                    duplicate = (
                        workspace
                        / ".scratch/duplicate/.specify/workflows/runs"
                        / state["run_id"]
                    )
                    duplicate.mkdir(parents=True)
                    (duplicate / "state.json").write_text(
                        json.dumps({**state, "status": "completed"})
                    )
                    index = workspace / ".specify/workflows/lanes.json"
                    published = (
                        json.loads(index.read_text()) if index.is_file() else {}
                    )
                    index.write_text(
                        json.dumps({**published, ".scratch/duplicate": []})
                    )
                    copied = command(runner, "receive", state["run_id"], ok=False)
                    self.assertNotEqual(copied.returncode, 0, copied.stdout)
                    self.assertIn(
                        ".scratch/duplicate (completed)", copied.stderr
                    )
                    shutil.rmtree(workspace / ".scratch/duplicate")
                    received = json.loads(
                        command(runner, "receive", state["run_id"]).stdout
                    )
                    self.assertNotEqual(
                        received["current_step_id"], "await-" + phase + "-review"
                    )
                    return received

                state = submit_phase(state, "design")
                if publication_kind == "planning-repair":
                    state = submit_phase(state, "spec", "redesign")
                    state = submit_phase(state, "design", choice="retained")
                    state = submit_phase(state, "spec", choice="retained")
                    state = submit_phase(state, "plan", "repair_spec")
                    self.assertEqual(state["current_step_id"], "design", state)
                    state = advance(state, "retained")
                    state = submit_phase(state, "spec", choice="retained")
                    state = submit_phase(state, "plan", "repair_design")
                    state = submit_phase(state, "design", choice="retained")
                    state = submit_phase(state, "spec", choice="retained")
                else:
                    state = submit_phase(state, "spec")
                state = submit_phase(state, "plan")
                self.assertEqual(state["current_step_id"], "publish-plan", state)
                command("git", "push", "-q", "origin", "main")
                state = advance(state, "submitted")
                self.assertEqual(state["status"], "completed", state)
                self.assertIn("- [ ] T001", tasks.read_text())
                self.assertEqual((workspace / "a.txt").read_text(), "old\n")
                return

            tasks.write_text(original.replace("T001 before T002.", "T002 before T001."))
            state = start()
            self.assertEqual(state["current_step_id"], "await-plan", state)
            tasks.write_text(original)
            state = advance(
                state,
                "revised",
                "--plan-revision",
                plan,
                "--authority",
                authority,
                "--allocation",
                allocation(),
            )
            self.assertEqual(state["current_step_id"], "execute-task", state)
            run = spec / "workflows/runs" / state["run_id"]

            def held():
                index = json.loads(
                    (workspace / ".specify/workflows/lanes.json").read_text()
                )["."]
                return next(
                    entry for entry in index if entry["run_id"] == state["run_id"]
                )

            handed = json.loads(
                command(
                    runner, "next", state["run_id"], "--holder", "chat-author"
                ).stdout
            )
            self.assertIn("chat-author", handed["assignment"])
            self.assertEqual((held()["state"], held()["handed"]), ("paused", 1))
            command(runner, "next", state["run_id"], "--holder", "chat-author")
            self.assertEqual((held()["state"], held()["handed"]), ("stalled", 2))

            other = home / "parallel"
            command("git", "worktree", "add", "-q", "--detach", other, plan)
            duplicate = command(
                runner,
                "start",
                "--workflow",
                "research-task",
                "--feature",
                feature,
                "--tasks",
                "T001",
                "--plan-revision",
                plan,
                "--domain",
                "software",
                "--authority",
                authority,
                "--allocation",
                allocation(),
                identity,
                cwd=other,
                extra_env={"SPECIFY_INIT_DIR": str(other)},
                ok=False,
            )
            self.assertNotEqual(duplicate.returncode, 0, duplicate.stdout)
            self.assertIn("overlapping assigned task", duplicate.stderr.lower())
            parallel_identity = feature + ":T003"
            parallel_allocation = command(
                binary,
                "review",
                "authorize",
                "fixture/project",
                "task",
                parallel_identity,
                feature,
                "software",
                authority,
                "T003",
                plan,
            ).stdout.strip()
            establish_commission(
                task_ids=("T003",),
                work_unit=parallel_identity,
                cwd=other,
                extra_env={"SPECIFY_INIT_DIR": str(other)},
            )
            parallel = command(
                runner,
                "start",
                "--workflow",
                "research-task",
                "--feature",
                feature,
                "--tasks",
                "T003",
                "--plan-revision",
                plan,
                "--domain",
                "software",
                "--authority",
                authority,
                "--allocation",
                parallel_allocation,
                parallel_identity,
                cwd=other,
                extra_env={"SPECIFY_INIT_DIR": str(other)},
                ok=False,
            )
            self.assertNotEqual(parallel.returncode, 0)
            self.assertIn("first unfinished assignment", parallel.stderr)

            (workspace / "b.txt").write_text("other worker's uncommitted work\n")
            (workspace / "a.txt").write_text("new\n")
            command("git", "commit", "-qm", "Assigned change", "--", "a.txt")
            candidate = command("git", "rev-parse", "HEAD").stdout.strip()
            (run / "commits.txt").write_text(candidate + "\n")
            (run / "work.md").write_text(
                "Fixture: a.txt changed to new. b.txt belongs to a different task.\n"
            )
            state = advance(state, "submitted")
            self.assertEqual(state["current_step_id"], "await-result-review", state)
            self.assertEqual((held()["state"], held()["handed"]), ("review_pending", 0))
            review = Path(
                json.loads((run / "state.json").read_text())["step_results"][
                    "prepare-result-review"
                ]["output"]["data"]["directory"]
            )
            if not review.is_absolute():
                review = workspace / review
            request = json.loads((review / "request.json").read_text())
            self.assertEqual(set(request["candidate"]["paths"]), {"a.txt"})

            refused = command(
                runner,
                "advance",
                state["run_id"],
                state["occurrence_id"],
                "received",
                ok=False,
            )
            self.assertNotEqual(refused.returncode, 0, refused.stdout)
            failed_step = json.loads((run / "state.json").read_text())[
                "current_step_id"
            ]
            command(runner, "block", state["run_id"], failed_step, "fixture cause")
            index = json.loads(
                (workspace / ".specify/workflows/lanes.json").read_text()
            )["."]
            blocked = next(
                entry for entry in index if entry["run_id"] == state["run_id"]
            )
            self.assertEqual(
                (blocked["state"], blocked["block"]),
                ("review_pending", "fixture cause"),
            )
            held = command(runner, "resume", state["run_id"], ok=False)
            self.assertIn("speckit-flow unblock", held.stderr + held.stdout)
            command(
                runner, "unblock", state["run_id"], failed_step, "fixture resolution"
            )
            fixture_review(
                review, "accepted", {"kind": publication_kind, "ref": "refs/heads/main"}
            )
            state = json.loads(command(runner, "resume", state["run_id"]).stdout)
            self.assertEqual(state["current_step_id"], "deliver-task", state)
            command("git", "push", "-q", "origin", "main")
            state = advance(state, "submitted")
            if publication_kind == "independent":
                self.assertEqual(
                    state["current_step_id"], "await-delivery-review", state
                )
                delivery = (
                    workspace
                    / json.loads((run / "state.json").read_text())["step_results"][
                        "prepare-delivery-review"
                    ]["output"]["data"]["directory"]
                )
                self.assertEqual(
                    json.loads((delivery / "request.json").read_text())["candidate"],
                    request["candidate"],
                )
                fixture_review(delivery, "accepted")
                state = advance(state, "received")
            self.assertEqual(state["current_step_id"], "complete-task", state)
            tasks.write_text(original.replace("- [ ] T001", "- [x] T001"))
            command(
                "git", "commit", "-qm", "Complete assigned fixture task", "--", tasks
            )
            (run / "completion.txt").write_text(
                command("git", "rev-parse", "HEAD").stdout
            )
            command("git", "push", "-q", "origin", "main")
            state = advance(state, "submitted")
            self.assertEqual(state["status"], "completed", state)
            self.assertEqual(
                (workspace / "b.txt").read_text(), "other worker's uncommitted work\n"
            )
            self.assertIn("- [ ] T002", tasks.read_text())


if __name__ == "__main__":
    unittest.main()
