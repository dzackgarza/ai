import Std

namespace OpenMath.Cycle

inductive Action where
  | send | start | new | recover | work | wait
  deriving Repr, DecidableEq

inductive Outcome where
  | delivered | unresolved | performed | obstacle | paused
  deriving Repr, DecidableEq

def Action.outcomes : Action → List Outcome
  | .send | .start | .new => [.delivered, .unresolved]
  | .recover => [.delivered, .paused]
  | .work => [.performed, .obstacle]
  | .wait => [.paused]

structure Decision where
  key : String
  repository : String
  unit : String
  action : Action
  deriving DecidableEq

structure Return where
  subject : Decision
  outcome : Outcome
  evidence : String
  owner : String
  deriving DecidableEq

def covers (d : Decision) (r : Return) : Bool :=
  decide (r.subject = d ∧ r.outcome ∈ d.action.outcomes) &&
    !r.evidence.trimAscii.isEmpty && !r.owner.trimAscii.isEmpty

def accounted (ds : List Decision) (rs : List Return) : Bool :=
  decide (ds.map Decision.key).Nodup && decide ((rs.map Return.subject).Perm ds) &&
  ds.all (fun d => rs.any (covers d))

theorem all_accounted {ds : List Decision} {rs : List Return} (ok : accounted ds rs) :
    (ds.map Decision.key).Nodup ∧ (rs.map Return.subject).Perm ds ∧
    ∀ d ∈ ds, ∃ r ∈ rs, r.subject = d ∧ r.outcome ∈ d.action.outcomes ∧
      r.evidence.trimAscii.isEmpty = false ∧ r.owner.trimAscii.isEmpty = false := by
  simpa [accounted,covers,and_assoc] using ok

theorem no_substitution {ds : List Decision} {rs : List Return} {d : Decision}
    (due : d ∈ ds) (absent : ∀ r ∈ rs, r.subject ≠ d) : accounted ds rs = false := by
  cases eq : accounted ds rs with
  | false => rfl
  | true =>
    obtain ⟨r,m,h,_⟩ := (all_accounted eq).2.2 d due
    exact False.elim (absent r m h)

theorem no_wait_delivery {d : Decision} {r : Return}
    (w : d.action = .wait) (ok : covers d r) : r.outcome = .paused := by
  simp [covers,w,Action.outcomes] at ok
  exact ok.1.1.2

private def Action.name : Action → String
  | .send => "send" | .start => "start" | .new => "new"
  | .work => "work" | .recover => "recover" | .wait => "wait"

private def Outcome.name : Outcome → String
  | .delivered => "delivered" | .unresolved => "unresolved"
  | .performed => "performed" | .obstacle => "obstacle" | .paused => "paused"

/-- Generate the terminal gate's admissible results from the same constructors. -/
def python : String :=
  let acts : List Action := [.send,.start,.new,.recover,.work,.wait]
  let rows := acts.map fun a =>
    "    " ++ reprStr a.name ++ ": " ++ reprStr (a.outcomes.map Outcome.name) ++ ","
  String.intercalate "\n" (["allowed = {"] ++ rows ++ ["}",""]) ++ r#"def account_cycle(plan, facts, checked, work, returns):
    def require(ok, detail):
        if not ok:
            raise SystemExit(detail)
    decisions = plan["decisions"]
    lanes = {lane["key"]: lane for lane in facts["lanes"]}
    require(len(lanes) == len(facts["lanes"]), "Ambiguous obligation")
    assigned = {d["repository"] for d in decisions.values()}
    for name, repo in facts["repositories"].items():
        if repo.get("issue") or repo.get("repair") or repo.get("head") or repo["allocation"] != "not_ready":
            require(name in assigned, "Unaccounted repository " + name)
    active = [d["repository"] for d in decisions.values() if d["kind"] != "wait"]
    require(len(active) == len(set(active)), "Multiple active decisions for one repository")
    require(lanes.keys() <= decisions.keys(), "A run has no current disposition")
    require(bool(decisions), "No governed work or evidenced pause")
    actions = checked.get("executed", []) + checked.get("failed", [])
    results = {row["id"]: row for row in actions}
    require(len(results) == len(actions), "Conflicting command outcomes")
    require(results.keys() == {k for k,d in decisions.items() if d["kind"] in {"new", "send", "start"}}, "Command coverage")
    require(work.keys() == {k for k,d in decisions.items() if d["kind"] == "work"}, "Host operation coverage")
    recoveries = [lanes[k]["run_id"] for k,d in decisions.items() if d["kind"] == "recover"]
    require(len(returns) == len(recoveries) and returns.keys() == set(recoveries), "Recovery coverage")
    messages = set()
    account = {}
    for key, decision in decisions.items():
        repo, kind = decision["repository"], decision["kind"]
        lane = lanes.get(key, decision)
        owner = decision.get("chat") or lane.get("holder") or "openmath-cycle.timer"
        unit = lane.get("work_unit") or key
        require(repo in facts["repositories"] and key == decision["key"] and repo == lane["repository"], "Changed decision " + key)
        if kind == "wait":
            outcome, proof = "paused", decision["wait"]
            require(proof.get("kind") and proof.get("evidence"), "Unexplained wait " + key)
        elif kind == "work":
            proof = work[key]
            require(proof["outcome"] in {"done", "obstacle"} and proof["evidence"].strip(), "Invalid host result " + key)
            outcome = "performed" if proof["outcome"] == "done" else "obstacle"
        elif kind == "recover":
            proof = returns[lane["run_id"]]
            require(all(proof[k] == lane[k] for k in ("repository","checkout","work_unit","step","updated"))
                    and proof["holder"] == owner, "Stale recovery " + key)
            require(bool(proof.get("delivery")) != bool(proof.get("wait")), "Ambiguous recovery " + key)
            if proof.get("wait"):
                require(all(proof["wait"].get(k, "").strip() for k in ("operation","evidence")), "Missing recovery evidence " + key)
            outcome = "delivered" if proof.get("delivery") else "paused"
        else:
            proof = results[key]
            outcome = "delivered" if proof.get("message_id") else "unresolved"
            require((outcome == "delivered" and proof["exit"] == 0 and not proof.get("outcome"))
                    or (outcome == "unresolved" and proof.get("outcome") in {"skipped","unconfirmed"}), "Invalid command return " + key)
        require(outcome in allowed[kind] and owner.strip() and unit.strip(), "Unbound return " + key)
        if outcome == "delivered":
            message = proof.get("message_id") or proof.get("delivery")
            require(message.strip() and message not in messages, "Reused delivery " + key)
            messages.add(message)
        account[key] = dict(step=lane.get("step"), updated=lane.get("updated"), repository=repo, work_unit=unit, run_id=lane.get("run_id"), owner=owner,
                            action=kind, outcome=outcome, evidence=proof,
                            resume="openmath-cycle.timer", check="reconcile original native work and consumer")
    return account
"#

end OpenMath.Cycle
