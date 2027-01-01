from __future__ import annotations

import hashlib
import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2] / "spec-kit/extensions/mathematical-research"
FLOW = ROOT.parents[2] / "spec-kit/workflows/formal/.lake/build/bin/flow"


class ContractError(ValueError):
    pass


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def value_digest(value: object) -> str:
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode()).hexdigest()


class ResearchPacketIO(unittest.TestCase):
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
        self.assertEqual(manifest["attack"], "Check the quantified boundary case.")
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

    def test_packets_made_at_the_same_time_share_one_bound(self) -> None:
        env = {**os.environ, **self.env, "MR_STAGE": "sources", "MR_SCOPE_ID": "exercise", "MR_INPUT_JSON": "{}"}
        running = [subprocess.Popen([str(FLOW), "research", "packet", str(ROOT)], env=env, stdout=subprocess.PIPE,
                                    stderr=subprocess.PIPE, text=True) for _ in range(8)]
        refused = [stderr for process in running for _, stderr in [process.communicate(timeout=120)] if process.returncode]
        self.assertEqual(len(refused), 6)
        self.assertTrue(all("exceeds its authorized bound" in stderr for stderr in refused), refused)
        self.assertEqual(len(list(self.campaign.glob("packets/exercise/sources-*/manifest.json"))), 2)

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
