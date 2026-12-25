from __future__ import annotations

import hashlib
import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FLOW = ROOT.parents[2] / "spec-kit/workflows/formal/.lake/build/bin/flow"


class ContractError(ValueError):
    pass


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def value_digest(value: object) -> str:
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode()).hexdigest()


class ArtifactContracts(unittest.TestCase):
    def setUp(self) -> None:
        self.temporary = tempfile.TemporaryDirectory()
        self.project = Path(self.temporary.name)
        self.campaign = self.project / "campaign"
        self.campaign.mkdir()
        self.target = self.project / "target.md"
        self.target.write_text("Deliver the requested mathematical explanation.\n")
        self.statement = self.project / "statement.md"
        self.statement.write_text("The fixed proposition and hypotheses.\n")
        self.proof = self.project / "argument.md"
        self.proof.write_text("PRIVATE ARGUMENT TO WITHHOLD\n")
        self.contract = {
            "format": 1, "campaign_id": "guard-exercise", "project_root": str(self.project),
            "target": {"path": str(self.target), "sha256": digest(self.target)},
            "goal": "report", "source_roots": [], "required_deliverables": ["explanation"],
            "required_examinations": ["fresh_read"],
            "bounds": {"campaign_rounds": 4, "branch_rounds": 2, "review_rounds": 3,
                       "repair_rounds": 2, "concept_rounds": 2, "section_rounds": 2,
                       "parallel_branches": 4, "parallel_reviews": 4,
                       "job_timeout_seconds": 14400, "process_retries": 1},
            "isolation": {"supplied_context": "fresh-process-packet", "enforcement": "prompt"},
        }
        (self.campaign / "contract.json").write_text(json.dumps(self.contract))
        self.env = {"MR_CAMPAIGN_DIR": str(self.campaign), "MR_SCOPE_ID": "exercise", "MR_NATIVE_RUN_ID": "local-guard-exercise"}

    def tearDown(self) -> None:
        self.temporary.cleanup()

    def call(self, operation: str) -> dict:
        done = subprocess.run([str(FLOW), "research", operation, str(ROOT)], env={**os.environ, **self.env}, capture_output=True, text=True, timeout=120)
        if done.returncode != 0:
            raise ContractError(done.stderr)
        return json.loads(done.stdout)

    def packet(self, stage: str, inputs: dict | None = None, scope: str = "exercise") -> dict:
        self.env.update(MR_STAGE=stage, MR_SCOPE_ID=scope, MR_INPUT_JSON=json.dumps(inputs or {}))
        return self.call("packet")

    def returned(self, packet: dict, decision: str, fields: dict | None = None) -> dict:
        directory = Path(packet["packet_path"])
        out = directory / "output"
        (out / "report.md").write_text("Substantive diagnostic fixture for the declared artifact contract.\n")
        result = json.loads((directory / "result-template.json").read_text())
        result.update(decision=decision, next_action="none", first_unjustified_step=None)
        result.update(fields or {})
        (out / "result.json").write_text(json.dumps(result))
        self.env.update(MR_STAGE=packet["stage"], MR_SCOPE_ID=packet["scope_id"], MR_PACKET_PATH=str(directory))
        return self.call("check")

    def test_blind_packet_withholds_proof_and_untyped_commentary(self) -> None:
        packet = self.packet("reconstruct", {"subject": {"statement": str(self.statement), "proof": str(self.proof), "private_outline": "PRIVATE ARGUMENT TO WITHHOLD"}, "constraints": {"claimant_view": "PRIVATE ARGUMENT TO WITHHOLD"}, "task": "PRIVATE ARGUMENT TO WITHHOLD", "attack": "Check the quantified boundary case."})
        directory = Path(packet["packet_path"])
        manifest = json.loads((directory / "manifest.json").read_text())
        self.assertNotIn("PRIVATE ARGUMENT TO WITHHOLD", json.dumps(manifest))
        self.assertNotIn("proof", manifest["subject"])
        self.assertIn("Check the quantified boundary case.", (directory / "prompt.md").read_text())
        self.assertEqual(manifest["constraints"], {})

    def test_prohibited_material_is_rejected(self) -> None:
        with self.assertRaises(ContractError):
            self.packet("reconstruct", {"materials": [{"kind": "candidate_proof", "path": str(self.proof)}]})
        copied = self.project / "background-notes.md"
        copied.write_bytes(self.proof.read_bytes())
        with self.assertRaises(ContractError) as refused:
            self.packet("reconstruct", {"subject": {"statement": str(self.statement), "proof": str(self.proof)},
                                        "materials": [{"kind": "background", "path": str(copied)}]})
        self.assertIn("may not read the proof of its subject", str(refused.exception))

    def test_nested_branch_artifacts_and_evidence_are_frozen(self) -> None:
        packet = self.packet("seeds")
        out = Path(packet["packet_path"]) / "output"
        (out / "lemma.md").write_text("Exact branch obligation.\n")
        (out / "argument.md").write_text("Candidate derivation.\n")
        checked = self.returned(packet, "ready", {"evidence": [{"kind": "proof", "path": "argument.md"}], "items": [{"scope_id": "route-a", "subject": {"statement": "lemma.md", "proof": "argument.md"}, "materials": [{"kind": "candidate_proof", "path": "argument.md"}]}]})
        result = checked["result"]
        paths = [result["evidence"][0]["path"], result["items"][0]["subject"]["statement"], result["items"][0]["materials"][0]["path"]]
        self.assertTrue(all(Path(path).is_file() and "/receipts/" in path for path in paths))

    def test_changed_original_input_invalidates_its_return(self) -> None:
        packet = self.packet("review", {"subject": {"statement": str(self.statement), "proof": str(self.proof)}})
        checked = self.returned(packet, "survives")
        self.proof.write_text("A revised argument.\n")
        self.env["MR_RESULT_JSON"] = json.dumps([checked["receipt_path"]])
        with self.assertRaises(ContractError) as refused:
            self.call("decision")
        self.assertIn("Stale input", str(refused.exception))

    def test_bound_cannot_be_reset_by_supplied_iteration(self) -> None:
        self.packet("sources", {"iteration": 1})
        self.packet("sources", {"iteration": 1})
        with self.assertRaises(ContractError):
            self.packet("sources", {"iteration": 1})

    def test_packets_made_at_the_same_time_share_one_bound(self) -> None:
        env = {**os.environ, **self.env, "MR_STAGE": "sources", "MR_SCOPE_ID": "exercise", "MR_INPUT_JSON": "{}"}
        running = [subprocess.Popen([str(FLOW), "research", "packet", str(ROOT)], env=env, stdout=subprocess.PIPE,
                                    stderr=subprocess.PIPE, text=True) for _ in range(8)]
        refused = [stderr for process in running for _, stderr in [process.communicate(timeout=120)] if process.returncode]
        self.assertEqual(len(refused), 6)
        self.assertTrue(all("exceeds its authorized bound" in stderr for stderr in refused), refused)
        self.assertEqual(len(list(self.campaign.glob("packets/exercise/sources-*/manifest.json"))), 2)

    def test_director_context_and_child_ancestry_survive_dispatch(self) -> None:
        packet = self.packet("seeds", {"subject": {"statement": str(self.statement)}})
        manifest = json.loads((Path(packet["packet_path"]) / "manifest.json").read_text())
        self.assertEqual(manifest["receipt_context"], "full-dependency-closure")
        checked = self.returned(packet, "ready", {"attack": "Audit the common parameter choice.", "next_action": "controls", "items": [{"scope_id": "route-a", "task": "Study the exact shared-parameter implication."}]})
        self.assertIn(checked["receipt_path"], checked["items"][0]["receipts"])
        dispatch = json.loads(checked["next_input_json"])
        self.assertEqual(dispatch["attack"], "Audit the common parameter choice.")
        self.assertEqual(dispatch["action"], "controls")
        self.assertIn(checked["report_material"], dispatch["materials"])

    def received(self, receiver: str, inputs: dict, refused: list[tuple[dict, str]], accepted: dict) -> dict:
        """Check that each refused return can be corrected in the same packet, and give the accepted one."""
        self.env["MR_RETURNS_TO"] = receiver
        packet = self.packet("seeds" if receiver == "lanes" else "integrate", inputs, receiver)
        del self.env["MR_RETURNS_TO"]
        decision = "ready" if receiver == "lanes" else "accepted"
        for fields, message in refused:
            with self.assertRaises(ContractError) as error:
                self.returned(packet, decision, fields)
            self.assertIn(message, str(error.exception))
        return self.returned(packet, decision, accepted)

    def context(self, operation: str, **env: object) -> object:
        variables = {name: value if isinstance(value, str) else json.dumps(value) for name, value in env.items()}
        done = subprocess.run([str(FLOW), "research", "context", operation], env={**os.environ, **variables}, capture_output=True, text=True, timeout=60)
        self.assertEqual(done.returncode, 0, done.stderr)
        return json.loads(done.stdout)

    def test_an_accepted_seed_return_starts_its_lanes(self) -> None:
        seed = {"scope_id": "a", "task": "Study the first implication."}
        checked = self.received("lanes", {}, [
            ({"items": [seed, seed]}, "same scope_id"),
            ({"items": [{"scope_id": "a"}]}, "needs the task"),
            ({"items": [{**seed, "scope_id": name} for name in "abcde"]}, "permits 4 initial items"),
        ], {"items": [seed]})
        lanes = self.context("controls", MR_BASE_JSON={}, MR_ITEMS_JSON=checked["items"], MR_SHARED_MATERIALS_JSON=[], MR_LANE_LIMIT="4", MR_SEED_RECEIPT=checked["receipt_path"])
        self.assertEqual([item["scope_id"] for item in lanes["items"]], ["a"])

    def test_an_accepted_lane_return_gives_its_successor(self) -> None:
        snapshot = self.campaign / "portfolios" / "wave" / "snapshots" / "one.json"
        snapshot.parent.mkdir(parents=True)
        snapshot.write_text("{}\n")
        item = {"scope_id": "a", "action": "explore", "task": "Study the next implication.", "subject": {}}
        checked = self.received("successor", {}, [
            ({"next_action": "explore", "items": [item, {**item, "scope_id": "b"}]}, "at most one immediate successor"),
            ({"next_action": "continue", "items": [item]}, "commission one explore item or stop with none"),
            ({"next_action": "explore", "items": [{"scope_id": "a", "action": "explore", "subject": {}}]}, "concrete exploratory question"),
            ({"next_action": "explore", "items": [{**item, "materials": [{"kind": "construction", "path": str(snapshot)}]}]}, "not worker background"),
        ], {"next_action": "explore", "items": [item]})
        chosen = self.context("successor", MR_DIRECTOR_RETURN_JSON=checked, MR_DIRECTOR_INPUT_JSON={}, MR_CONTROLS_JSON=[], MR_LANE_SCOPE="lane", MR_ROUND="1", MR_LIMIT="2")
        self.assertTrue(chosen["continue"])

    def test_an_accepted_examination_design_starts_its_examinations(self) -> None:
        subject = {"statement": str(self.statement), "proof": str(self.proof), "dependencies": []}
        questions = ["mathematical_hinge", "relevant_hypotheses", "discriminating_construction", "outcome_interpretation"]
        review = {"scope_id": "a", "action": "review", "constraints": dict.fromkeys(questions, "A stated question.")}
        proof = {"kind": "candidate_proof", "path": str(self.proof)}
        self.env["MR_RETURNS_TO"] = "examinations"
        with self.assertRaises(ContractError):
            self.packet("integrate", {"subject": {"statement": str(self.statement), "proof": str(self.proof)}}, "unbound")
        checked = self.received("examinations", {"subject": subject}, [
            ({}, "must supply substantive work items"),
            ({"items": [{**review, "constraints": {}}]}, "needs a mathematical hinge"),
            ({"items": [{"scope_id": "b", "action": "reconstruct"}]}, "at least one candidate-specific proof examination"),
            ({"items": [review, {"scope_id": "b", "action": "reconstruct", "materials": [proof]}]}, "outside its information boundary"),
        ], {"items": [review, {"scope_id": "b", "action": "reconstruct"}]})
        prepared = self.context("examinations", MR_BASE_JSON={"subject": subject}, MR_ITEMS_JSON=checked["items"])
        self.assertEqual([item["action"] for item in prepared], ["reconstruct", "review"])

    def test_a_return_with_a_proof_can_be_examined(self) -> None:
        packet = self.packet("explore", {})
        subject = {"statement": str(self.statement), "proof": str(self.proof)}
        with self.assertRaises(ContractError) as error:
            self.returned(packet, "candidate", {"subject": subject})
        self.assertIn("dependency binding", str(error.exception))
        self.returned(packet, "candidate", {"subject": {**subject, "dependencies": []}})

    def test_an_accepted_assessment_continues_with_an_action(self) -> None:
        packet = self.packet("saturation", {})
        with self.assertRaises(ContractError) as error:
            self.returned(packet, "continue", {"next_action": "none"})
        self.assertIn("concrete permitted research action", str(error.exception))
        checked = self.returned(packet, "continue", {"next_action": "sources"})
        self.assertEqual(self.context("route", MR_DIRECTED_JSON={"action": "stop"}, MR_ASSESSMENT_JSON=checked)["action"], "sources")

    def test_a_long_composed_scope_names_one_place(self) -> None:
        scope = "campaign-action-3-" + "a" * 150 + "-review-reviewer"
        packet = self.packet("explore", {}, scope)
        self.assertLessEqual(len(packet["scope_id"]), 160)
        self.env["MR_SCOPE_ID"] = scope
        self.assertEqual(self.call("decision")["scope_id"], packet["scope_id"])
        self.assertNotEqual(self.packet("explore", {}, scope + "-b")["scope_id"], packet["scope_id"])
        self.returned(packet, "continue")

    def test_recovery_budget_is_inspected_without_consumption(self) -> None:
        self.packet("recover", scope="recovery")
        self.env["MR_RESULT_JSON"] = "[]"
        available = self.call("decision")
        self.assertTrue(available["available"])
        self.assertEqual(available["remaining"], 1)
        self.packet("recover", scope="recovery")
        exhausted = self.call("decision")
        self.assertFalse(exhausted["available"])
        self.assertEqual(exhausted["remaining"], 0)

    def test_result_representation_recovery_does_not_freeze_evidence(self) -> None:
        packet = self.packet("sources")
        directory = Path(packet["packet_path"])
        self.env["MR_PACKET_PATH"] = str(directory)
        (directory / "output" / "checkpoint.md").write_text("A completed exact source comparison.\n")
        (directory / "output" / "result.json").write_text("{")
        inspected = self.call("inspect")
        self.assertFalse(inspected["valid"])
        self.assertTrue(Path(inspected["diagnostic_path"]).is_file())
        self.assertFalse((self.campaign / "receipts").exists())
        result = json.loads((directory / "result-template.json").read_text())
        result.update(decision="ready", next_action="none", report="checkpoint.md")
        (directory / "output" / "result.json").write_text(json.dumps(result))
        self.assertTrue(self.call("inspect")["valid"])
        self.assertFalse((self.campaign / "receipts").exists())
        frozen = self.call("check")
        self.assertTrue(Path(frozen["receipt_path"]).is_file())

    def test_interrupted_freeze_is_repeated(self) -> None:
        packet = self.packet("seeds")
        manifest = json.loads((Path(packet["packet_path"]) / "manifest.json").read_text())
        receipts = self.campaign / "receipts" / manifest["packet_id"]
        (receipts / "artifacts").mkdir(parents=True)
        first = self.returned(packet, "ready")
        self.assertEqual(first["receipt_path"], str(receipts / "receipt.json"))
        self.assertEqual(self.returned(packet, "ready"), first)
        with self.assertRaises(ContractError) as refused:
            self.returned(packet, "ready", {"attack": "Another return for the same packet."})
        self.assertIn("already has a frozen return", str(refused.exception))
        self.assertEqual(list(self.campaign.rglob("*.pending")), [])

    def test_changed_contract_has_a_verdict_that_asks_for_no_new_return(self) -> None:
        packet = self.packet("seeds")
        self.returned(packet, "ready")
        self.assertTrue(self.call("inspect")["valid"])
        self.contract["bounds"]["campaign_rounds"] = 3
        (self.campaign / "contract.json").write_text(json.dumps(self.contract))
        inspected = self.call("inspect")
        self.assertEqual((inspected["valid"], inspected["retryable"]), (False, False))
        self.assertTrue(Path(inspected["diagnostic_path"]).is_file())

    def test_each_receipt_of_a_shared_history_is_checked_once(self) -> None:
        # With one check for each path instead, this history of 12 receipts has 2^11 checks.
        receipts: list[str] = []
        for index in range(12):
            packet = self.packet("explore", {"task": "Continue.", "receipts": list(receipts)}, f"round-{index}")
            receipts.append(self.returned(packet, "continue")["receipt_path"])

    def test_blind_dependency_binding_does_not_expose_private_content(self) -> None:
        dependency = self.project / "background-lemma.md"
        dependency.write_text("The exact imported lemma and its available hypotheses.\n")
        subject = {"statement": str(self.statement), "proof": str(self.proof), "dependencies": [str(dependency), str(self.proof)]}
        packet = self.packet("reconstruct", {"subject": subject, "materials": [{"path": str(dependency), "kind": "background"}]})
        manifest = json.loads((Path(packet["packet_path"]) / "manifest.json").read_text())
        self.assertNotIn("proof", manifest["subject"])
        self.assertIn(str(dependency), [item["source"] for item in manifest["materials"]])
        self.assertNotIn(str(self.proof), [item["source"] for item in manifest["materials"]])
        expected = {"statement": digest(self.statement), "proof": digest(self.proof), "dependencies": value_digest(sorted([digest(dependency), digest(self.proof)]))}
        self.assertEqual(manifest["subject_hashes"], expected)
        self.assertEqual(manifest["receipt_context"], "integrity-only")

    def report_chain(self, changed_manuscript: bool = False) -> dict:
        packet = self.packet("write", {"subject": {"statement": str(self.statement)}}, "author")
        manuscript = Path(packet["packet_path"]) / "output" / "manuscript.md"
        manuscript.write_text("The complete requested explanation.\n")
        author = self.returned(packet, "candidate", {"subject": {"manuscript": str(manuscript)}})
        packet = self.packet("fresh_read", {"subject": author["subject"], "receipts": [author["receipt_path"]]}, "reader")
        reader = self.returned(packet, "clear")
        subject = reader["subject"].copy()
        if changed_manuscript:
            changed = self.project / "unread-version.md"
            changed.write_text("A different, unexamined explanation.\n")
            subject["manuscript"] = str(changed)
        packet = self.packet("close", {"subject": subject, "receipts": [reader["receipt_path"]]}, "closer")
        closed = self.returned(packet, "delivered", {"deliverables": {"explanation": subject["manuscript"]}, "open_obligations": [], "dispositions": {}})
        self.env["MR_RESULT_JSON"] = json.dumps([closed["receipt_path"]])
        return self.call("finish")

    def test_report_completion_uses_transitive_current_reader(self) -> None:
        result = self.report_chain()
        self.assertIs(result["resolved"], True)
        self.assertTrue(Path(result["completion_path"]).is_file())

    def test_old_reader_cannot_approve_changed_manuscript(self) -> None:
        with self.assertRaises(ContractError):
            self.report_chain(changed_manuscript=True)

    def test_unresolved_is_not_completion(self) -> None:
        packet = self.packet("close")
        closed = self.returned(packet, "unresolved", {"open_obligations": ["The assigned proposition is still open."]})
        self.env["MR_RESULT_JSON"] = json.dumps([closed["receipt_path"]])
        result = self.call("finish")
        self.assertIs(result["resolved"], False)
        self.assertEqual(result["completion_path"], "")
        self.assertFalse((self.campaign / "completion").exists())

    def test_a_completion_names_the_versions_that_it_judged(self) -> None:
        result = self.report_chain()
        kept = json.loads(Path(result["completion_path"]).read_text())
        self.assertEqual(kept["contract_digest"], digest(self.campaign / "contract.json"))
        self.assertEqual(set(kept["deliverables"].values()), {kept["subject_hashes"]["manuscript"]})

    def test_proof_claim_without_native_semantic_evidence_is_rejected(self) -> None:
        self.contract.update(goal="prove", required_examinations=[])
        (self.campaign / "contract.json").write_text(json.dumps(self.contract))
        packet = self.packet("close", {"subject": {"statement": str(self.statement), "proof": str(self.proof)}})
        closed = self.returned(packet, "proved", {"deliverables": {"explanation": str(self.proof)}, "open_obligations": [], "dispositions": {}})
        self.env["MR_RESULT_JSON"] = json.dumps([closed["receipt_path"]])
        with self.assertRaises(ContractError):
            self.call("finish")


if __name__ == "__main__":
    unittest.main(verbosity=2)
