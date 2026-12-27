import Socratic

namespace Policy.Socratic.Checks

open Lean OpenMath

private def ask (history : List Json) (q : Question) (phrases : List String := []) : Bool :=
  match route (toJson history) with
  | .error _ => false
  | .ok reply =>
    let prompt := Wire.text (Wire.get reply "prompt")
    Wire.get reply "question" == toJson q && phrases.all (prompt.contains ·) &&
      (Wire.rows (Wire.get reply "forms")).isEmpty == (q.accepts.all (·.external)) &&
      (Wire.rows (Wire.get reply "records")).isEmpty == (q.accepts.all (!·.external))

private def rejected (history : List Json) : Bool :=
  (route (toJson history)).toOption.isNone

private def reviewChats := json% {"scope": {"outcomes": [
  {"outcome": "Review every conversation", "criterion": "Each decision uses the conversation content"}]}}
private def inventory := json% {"observation": {"observed": "Every ID has a row", "source": "inventory"}}
private def defaults := json% {"exampleCase": {"example": "A default can fill an unread row"}}
private def inspectRows := json% {"actions": {"steps": ["Inspect default reasons"]}}
private def checkedRows := json% {"result": {"after": 4, "observed": "557 defaults", "source": "query 1"}}
private def comparison := [reviewChats, inventory, defaults]
private def tested := comparison ++ [inspectRows, checkedRows]
private def repair := json% {"actions": {"steps": ["Read the 557 conversations", "Record each judgment"]}}
private def readRows := json% {"result": {"after": 6, "observed": "Read 557", "source": "audit log"}}
private def decided := json% {"result": {"after": 7, "observed": "Every decision cites text", "source": "audit table"}}
private def proofRows := json% {"evidence": {"distinction": "All rows have individual reasons", "source": "audit table"}}
private def noMore := json% {"followups": {"outcomes": []}}
private def assessed := tested ++ [repair, readRows, decided, proofRows]

#guard ask [] .scope
#guard ask [reviewChats] .account ["Review every conversation"]
#guard ask [reviewChats, inventory] .contrast ["Each decision uses", "Every ID has a row"]
#guard ask comparison .distinguish ["Each decision uses", "Every ID has a row", "A default can fill"]
#guard ask (comparison ++ [inspectRows]) .execute ["Inspect default reasons"]
#guard ask tested .distinguish ["557 defaults", "Each decision uses", "Inspect default reasons"]
#guard ask (tested ++ [repair]) .execute ["Read the 557 conversations", "Record each judgment"]
#guard ask (tested ++ [repair, readRows]) .execute ["Start with \"Record each judgment\""]
#guard ask assessed .followups ["audit table", "All rows have individual reasons"]
#guard ask (assessed ++ [noMore]) .review
#guard ask (assessed ++ [json% {"followups": {"outcomes": [
  {"outcome": "Publish", "criterion": "Revision is visible"}]}}]) .account ["Outcome 2", "Publish"]

#guard rejected [json% {"scope": {"outcomes": []}}]
#guard rejected [json% {"scope": {"outcomes": [{"outcome": "X", "criterion": "  "}]}}]
#guard rejected [reviewChats, json% {"actions": {"steps": []}}]
#guard rejected [reviewChats, json% {"actions": {"steps": ["Publish"], "done": true}}]
#guard rejected [reviewChats, inventory, proofRows]
#guard rejected (comparison ++ [inspectRows, proofRows])
#guard rejected (tested ++ [repair, readRows, readRows])
#guard rejected (tested ++ [repair, noMore])
#guard rejected (assessed ++ [noMore, reviewChats])

private def delivery := json% {"scope": {"outcomes": [
  {"outcome": "Deliver the revision", "criterion": "Remote shows the new revision"},
  {"outcome": "Check local links", "criterion": "All targets resolve"}]}}
private def send := json% {"actions": {"steps": ["Push the branch", "Check the remote"]}}
private def refused := json% {"failure": {"after": 2, "observed": "Access refused", "source": "push log"}}
private def blocked := [delivery, send, refused]
private def restoreAccess := json% {"actions": {"steps": ["Check the configured account"]}}
private def account := json% {"result": {"after": 4, "observed": "Account corrected", "source": "config"}}
private def needsOwner := json% {"dependency": {"missing": "Repository grant", "checked": "account permissions"}}
private def links := json% {"observation": {"observed": "All links pass", "source": "link report"}}
private def excluded := json% {"exampleCase": {"example": "The checker skipped a page"}}
private def complete := json% {"evidence": {"distinction": "Report covers every page", "source": "manifest"}}
private def waiting := blocked ++ [needsOwner, links, excluded, complete, noMore]

#guard ask blocked .obstacle ["Push the branch", "Access refused"]
#guard ask (blocked ++ [restoreAccess]) .execute ["Check the configured account", "Push the branch", "Check the remote"]
#guard ask (blocked ++ [restoreAccess, account]) .execute ["Start with \"Push the branch\""]
#guard ask (blocked ++ [needsOwner]) .account ["Check local links"]
#guard ask waiting .owner ["Repository grant", "account permissions", "Push the branch"]
#guard rejected (waiting ++ [json% {"supplied": {"after": 8, "item": 2, "provided": "Access granted"}}])
#guard ask (waiting ++ [json% {"supplied": {"after": 8, "item": 1, "provided": "Access granted"}}])
  .execute ["Access granted", "Push the branch", "Check the remote"]

end Policy.Socratic.Checks
