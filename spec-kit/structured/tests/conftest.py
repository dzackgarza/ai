import pytest


@pytest.fixture
def empty_history(monkeypatch):
    """Isolate lease and review unit tests that use synthetic repository names."""
    from speckit_structured import history

    monkeypatch.setattr(history, "projection", lambda repo, plans, sha: {p.feature: {} for p in plans})
    receipts = {}

    def verify(repo, plan, unit, sha):
        rows = receipts.setdefault((repo, plan.feature), {})
        rows.update({tid: {"completed_sha": sha} for tid in unit.task_ids})
        return sha, rows

    monkeypatch.setattr(history, "require_ancestor", lambda *_: None)
    monkeypatch.setattr(history, "verify_unit", verify)
