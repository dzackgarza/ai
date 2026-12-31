import OperatingPolicy

/-! The cases of the policy router: each query, and what its reply must hold. The replies are
    evaluated when this module is built. A reply is JSON text, which the kernel does not reduce,
    so these are evaluated checks and not kernel proofs. The decisions under them have theorems in
    `OperatingPolicy.lean`. -/

open Lean

namespace Policy.Cases

def sub (j : Json) (path : List String) : Json :=
  path.foldl (fun j k => (j.getObjVal? k).toOption.getD .null) j

def keys (j : Json) : List String := (j.getObj?.toOption.map (·.toList.map (·.1))).getD []

def items (j : Json) : List Json := (j.getArr?.toOption.map (·.toList)).getD []

def strings (j : Json) : List String := (items j).filterMap (·.getStr?.toOption)

/-- The members of a list of strings, or the keys of an object. -/
def members (j : Json) : Option (List String) :=
  match j with
  | .arr _ => some (strings j)
  | .obj _ => some (keys j)
  | _ => none

def holds (j : Json) (x : String) : Bool := (members j).any (·.contains x)

/-- The container is present and does not hold the name. -/
def lacks (j : Json) (x : String) : Bool := (members j).any (!·.contains x)

def mentions (j : Json) (x : String) : Bool := (j.compress.splitOn x).length > 1

def filled (j : Json) : Bool :=
  match j with
  | .str s => s != ""
  | .arr a => !a.isEmpty
  | .obj _ => !(keys j).isEmpty
  | _ => false

def guide (q : Json) : Json := (Guide.route q).toOption.getD .null

def ready (r : Json) : Json := sub r ["ready"]

def first (r : Json) : Json := (items (sub r ["ready", "destinations"])).headD .null

def act (r : Json) (path : List String) : Json := sub r (path ++ ["action"])

def assigned (q : Json) : Json :=
  ((fromJson? q : Except String Assignment).map (·.result)).toOption.getD .null

def topics : Json := guide (json% {})

def systems : Json := guide (json% {"family":"systems"})

def scope : Json := guide (json% {"assignment":{"first":{"bucket":"mountAndSyncStorage","operation":"operate"}}})

def mount : Json := guide (json% {"assignment":{"first":{"bucket":"mountAndSyncStorage","operation":"operate"}},"yes":["namedByRequest","ownerDecided"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","exampleMarker","continuationMarker","planConflictsWithHigherRule"]})

def question : Json := guide (json% {"assignment":{"first":{"bucket":"integrateComponents","operation":"explain"}},"yes":["namedByRequest","ownerDecided"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","exampleMarker","continuationMarker","planConflictsWithHigherRule"]})

def estimate : Json := guide (json% {"assignment":{"first":{"bucket":"integrateComponents","operation":"implement"}},"yes":["namedByRequest","ownerDecided"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","exampleMarker","continuationMarker","planConflictsWithHigherRule"]})

def focused_edit : Json := guide (json% {"assignment":{"first":{"bucket":"integrateComponents","operation":"implement"}},"yes":["namedByRequest","ownerDecided"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","exampleMarker","continuationMarker","planConflictsWithHigherRule"],"scope":"focusedEdit"})

def wide : Json := guide (json% {"assignment":{"first":{"bucket":"integrateComponents","operation":"implement"}},"yes":["namedByRequest","ownerDecided"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","exampleMarker","continuationMarker","planConflictsWithHigherRule"],"scope":"multipleSubsystems"})

def growth : Json := guide (json% {"assignment":{"first":{"bucket":"integrateComponents","operation":"implement"}},"yes":["namedByRequest","ownerDecided"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","exampleMarker","continuationMarker","planConflictsWithHigherRule"],"scope":"focusedEdit","observed":{"source":"integration test","finding":"A service and its CLI share this interface.","discovery":"interaction"}})

def small : Json := guide (json% {"assignment":{"first":{"bucket":"integrateComponents","operation":"implement"},"size":"xs"},"yes":["namedByRequest","ownerDecided"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","exampleMarker","continuationMarker","planConflictsWithHigherRule"]})

def spec : Json := guide (json% {"assignment":{"first":{"bucket":"integrateComponents","operation":"implement"},"size":"l"},"yes":["namedByRequest","ownerDecided"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","exampleMarker","continuationMarker","planConflictsWithHigherRule"]})

def plan : Json := guide (json% {"assignment":{"first":{"bucket":"integrateComponents","operation":"implement"},"size":"l","specification":"detailed"},"yes":["namedByRequest","ownerDecided"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","exampleMarker","continuationMarker","planConflictsWithHigherRule"]})

def stale : Json := guide (json% {"assignment":{"first":{"bucket":"integrateComponents","operation":"implement"},"size":"l","specification":"detailed","plan":"stale"},"yes":["namedByRequest","ownerDecided"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","exampleMarker","continuationMarker","planConflictsWithHigherRule"]})

def mixed : Json := guide (json% {"assignment":{"first":{"bucket":"mountAndSyncStorage","operation":"operate"},"size":"l","rest":[{"bucket":"integrateComponents","operation":"implement"}],"specification":"absent"},"yes":["namedByRequest","ownerDecided"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","exampleMarker","continuationMarker","planConflictsWithHigherRule"]})

def checkpoint : Json := guide (json% {"assignment":{"first":{"bucket":"mountAndSyncStorage","operation":"operate"},"size":"l","rest":[{"bucket":"integrateComponents","operation":"implement"}],"specification":"absent"},"yes":["namedByRequest"],"no":["privateMessage","includedScriptedRoute","separatelyBilled"],"at":["commit"]})

def partial_checkpoint : Json := guide (json% {"assignment":{"first":{"bucket":"mountAndSyncStorage","operation":"operate"},"size":"l","rest":[{"bucket":"integrateComponents","operation":"implement"}],"specification":"absent"},"yes":["namedByRequest"],"no":["privateMessage","includedScriptedRoute","separatelyBilled"],"at":["commit"],"part":1})

def direct_commit : Json := guide (json% {"assignment":{"first":{"bucket":"mountAndSyncStorage","operation":"operate"},"changes":[{"kind":"documentation","additions":4,"deletions":1}]},"yes":["namedByRequest","nonobviousRule"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","destructiveGit","editBlocksUpdate","hookRewrote","policyIdsMissing"],"at":["commit"]})

def run : Json := guide (json% {"assignment":{"first":{"bucket":"resumeAndFinishWork","operation":"recover","run":"1234abcd"}},"yes":["namedByRequest","ownerDecided"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","exampleMarker","continuationMarker","planConflictsWithHigherRule"]})

def stale_review : Json := guide (json% {"assignment":{"first":{"bucket":"resumeAndFinishWork","operation":"recover","run":"1234abcd"}},"yes":["namedByRequest","inputsChanged"],"no":["privateMessage","includedScriptedRoute","separatelyBilled"],"at":["review"],"review":{"kind":"contribution","evidence":"current","rounds":0,"findings":[],"rackAvailable":false}})

def statement : Json := guide (json% {"assignment":{"first":{"bucket":"stateAndProveResult","operation":"implement"}},"yes":["namedByRequest","ownerDecided"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","exampleMarker","continuationMarker","planConflictsWithHigherRule"]})

def prove : Json := guide (json% {"assignment":{"first":{"bucket":"stateAndProveResult","operation":"implement"},"approvedStatement":true},"yes":["namedByRequest","ownerDecided"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","exampleMarker","continuationMarker","planConflictsWithHigherRule"]})

def workflow : Json := guide (json% {"assignment":{"first":{"bucket":"turnFindingsIntoRules","operation":"implement","target":"editWorkflow"}},"yes":["namedByRequest","ownerDecided"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","exampleMarker","continuationMarker","planConflictsWithHigherRule"],"activities":["agentText","workflow","transcript"]})

def audio : Json := guide (json% {"assignment":{"first":{"bucket":"evaluateSoundQuality","operation":"verify"}},"yes":["namedByRequest"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","nativeListeningSucceeded","shortClipTried"],"at":["recording"]})

def unheard : Json := guide (json% {"assignment":{"first":{"bucket":"evaluateSoundQuality","operation":"verify"}},"yes":["namedByRequest","shortClipTried"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","nativeListeningSucceeded"],"at":["recording"]})

def edit : Json := guide (json% {"assignment":{"first":{"bucket":"mountAndSyncStorage","operation":"operate"}},"yes":["namedByRequest","jsonOrYaml"],"no":["privateMessage","includedScriptedRoute","separatelyBilled"],"at":["edit"]})

def command : Json := guide (json% {"assignment":{"first":{"bucket":"mountAndSyncStorage","operation":"operate"}},"yes":["namedByRequest"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","privilegeRequired"],"at":["command"]})

def dependency : Json := guide (json% {"assignment":{"first":{"bucket":"mountAndSyncStorage","operation":"operate"}},"yes":["namedByRequest","repoDependency"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","privilegeRequired"],"at":["install"]})

def system_tool : Json := guide (json% {"assignment":{"first":{"bucket":"mountAndSyncStorage","operation":"operate"}},"yes":["namedByRequest","systemPackageAvailable","privilegeRequired","passwordless"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","repoDependency","temporaryRunnerAvailable"],"at":["install"]})

def unbound : Json := guide (json% {"assignment":{"first":{"bucket":"integrateComponents","operation":"implement"},"size":"l","specification":"detailed","plan":"stale"},"yes":["namedByRequest","jsonOrYaml"],"no":["privateMessage","includedScriptedRoute","separatelyBilled"],"at":["edit"]})

def direct_part : Json := guide (json% {"assignment":{"first":{"bucket":"mountAndSyncStorage","operation":"operate"},"size":"l","rest":[{"bucket":"integrateComponents","operation":"implement"}],"specification":"absent"},"yes":["namedByRequest","jsonOrYaml"],"no":["privateMessage","includedScriptedRoute","separatelyBilled"],"at":["edit"],"part":1})

def workflow_part : Json := guide (json% {"assignment":{"first":{"bucket":"mountAndSyncStorage","operation":"operate"},"size":"l","rest":[{"bucket":"integrateComponents","operation":"implement"}],"specification":"absent"},"yes":["namedByRequest","jsonOrYaml"],"no":["privateMessage","includedScriptedRoute","separatelyBilled"],"at":["edit"],"part":2})

def bound : Json := guide (json% {"assignment":{"first":{"bucket":"resumeAndFinishWork","operation":"recover","run":"1234abcd"}},"yes":["namedByRequest","jsonOrYaml"],"no":["privateMessage","includedScriptedRoute","separatelyBilled"],"at":["edit"]})

def unfinished_plan : Json := guide (json% {"assignment":{"first":{"bucket":"executePlan","operation":"recover"},"size":"l","rest":[{"bucket":"integrateComponents","operation":"implement"}],"specification":"absent"},"yes":["namedByRequest","jsonOrYaml"],"no":["privateMessage","includedScriptedRoute","separatelyBilled"],"at":["edit"],"part":1})

def gather : Json := guide (json% {"assignment":{"first":{"bucket":"integrateComponents","operation":"implement"}},"yes":["namedByRequest"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","layoutInspected"],"at":["repository"]})

def gather_and_edit : Json := guide (json% {"assignment":{"first":{"bucket":"integrateComponents","operation":"implement"}},"yes":["namedByRequest","jsonOrYaml"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","layoutInspected"],"at":["repository","edit"]})

def load : Json := guide (json% {"assignment":{"first":{"bucket":"integrateComponents","operation":"implement"}},"yes":["namedByRequest","cliAvailable"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","alreadyLoaded"],"at":["skill"]})

def project_cli : Json := guide (json% {"assignment":{"first":{"bucket":"integrateComponents","operation":"implement"}},"yes":["namedByRequest"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","cliAvailable","alreadyLoaded"],"at":["skill"]})

def question_draft : Json := guide (json% {"assignment":{"first":{"bucket":"integrateComponents","operation":"explain"}},"yes":["namedByRequest","factObserved","completeLiteralAnswer","workOnRemote"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","substantiveMath"],"at":["reply"]})

def literal : Json := guide (json% {"assignment":{"first":{"bucket":"integrateComponents","operation":"explain"}},"yes":["namedByRequest","factObserved","completeLiteralAnswer","workOnRemote"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","substantiveMath"],"at":["reply"],"question":{"asksWhyAgentActed":false,"complaintAfterFailure":false,"assignedByOwner":true,"presentedAsComplete":true,"answer":"literal"}})

def incomplete : Json := guide (json% {"assignment":{"first":{"bucket":"integrateComponents","operation":"explain"}},"yes":["namedByRequest","factObserved","workOnRemote"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","completeLiteralAnswer","substantiveMath"],"at":["reply"],"question":{"asksWhyAgentActed":false,"complaintAfterFailure":false,"assignedByOwner":true,"presentedAsComplete":true,"answer":"missing"}})

def cause : Json := guide (json% {"assignment":{"first":{"bucket":"integrateComponents","operation":"explain"}},"yes":["namedByRequest","factObserved","workOnRemote"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","completeLiteralAnswer","substantiveMath"],"at":["reply"],"question":{"asksWhyAgentActed":true,"complaintAfterFailure":false,"assignedByOwner":true,"presentedAsComplete":true,"answer":"literal"}})

def corrected : Json := guide (json% {"assignment":{"first":{"bucket":"integrateComponents","operation":"explain"}},"yes":["namedByRequest","factObserved","workOnRemote"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","completeLiteralAnswer","substantiveMath"],"at":["reply"],"question":{"asksWhyAgentActed":true,"complaintAfterFailure":false,"assignedByOwner":true,"presentedAsComplete":true,"answer":"literal"},"continuation":["verified","allLanded","untrackedResolved"]})

def open_work : Json := guide (json% {"assignment":{"first":{"bucket":"mountAndSyncStorage","operation":"operate"}},"yes":["namedByRequest","factObserved","workOnRemote"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","completeLiteralAnswer","substantiveMath"],"at":["reply"],"continuation":["authorizedStep"]})

def done : Json := guide (json% {"assignment":{"first":{"bucket":"mountAndSyncStorage","operation":"operate"}},"yes":["namedByRequest","factObserved","workOnRemote"],"no":["privateMessage","includedScriptedRoute","separatelyBilled","completeLiteralAnswer","substantiveMath"],"at":["reply"],"continuation":["verified","allLanded","untrackedResolved"]})

def diagnosis : Json := guide (json% {"assignment":{"first":{"bucket":"mountAndSyncStorage","operation":"operate"}},"yes":["namedByRequest"],"no":["privateMessage","includedScriptedRoute","separatelyBilled"],"at":["codeDefect"],"failure":{"evidence":"code","diagnosisOnly":true}})

def no_update : Json := guide (json% {"assignment":{"first":{"bucket":"mountAndSyncStorage","operation":"operate"}},"yes":["namedByRequest"],"no":["privateMessage","includedScriptedRoute","separatelyBilled"],"at":["report"],"report":{"asked":false,"ownerResearchGoalReached":false,"decidedByAuthority":true,"inScope":true,"changesAction":false,"reversible":true,"urgent":false,"important":true,"agentCanResolve":true}})

def paid : Json := guide (json% {"assignment":{"first":{"bucket":"integrateComponents","operation":"implement"}},"yes":["separatelyBilled"],"no":["includedScriptedRoute"]})

/-! Discovery comes before dispatch. -/

#guard holds (sub topics ["observe", "families"]) "systems"
#guard holds (sub systems ["observe", "buckets"]) "mountAndSyncStorage"
#guard lacks (sub systems ["observe", "buckets"]) "integrateComponents"
#guard holds (sub scope ["observe", "facts"]) "namedByRequest"

/-! Only the relevant instructions reach a bounded task. -/

#guard [mount, small, question].all fun r =>
  sub (first r) ["route"] == "direct" && filled (ready r) && !mentions (ready r) "speckit-flow" &&
    lacks (sub (ready r) ["skills"]) "reading-transcripts"
#guard lacks (sub (ready question) ["skills"]) "git-guidelines"

/-! New evidence changes the next question. -/

#guard holds (sub estimate ["observe", "scope", "inputs"]) "multipleSubsystems"
#guard sub (first focused_edit) ["route"] == "direct"
#guard [wide, growth].all fun r => keys (sub r ["observe", "assignment"]) == ["specification"]
#guard [(estimate, "estimate"), (spec, "specification"), (plan, "plan"), (statement, "approvedStatement")].all
  fun (r, field) => keys r == ["observe"] && keys (sub r ["observe", "assignment"]) == [field] &&
    filled (sub r ["observe", "assignment", field, "question"]) &&
    filled (sub r ["observe", "assignment", field, "inputs"])
#guard sub (first stale) ["intake"] == "plan" && mentions (sub (first stale) ["instruction"]) "speckit-flow"
#guard sub (first prove) ["route"] == "research-task" && holds (sub (ready prove) ["skills"]) "mathematics"

/-! Delivery keeps the whole assignment. -/

#guard (items (sub (ready mixed) ["destinations"])).map (sub · ["intake"]) == [Json.null, Json.str "feature"]
#guard (items (sub (ready mixed) ["destinations"])).map (sub · ["parts"]) == [json% [1], json% [2]]
#guard sub (ready mixed) ["checkpoint"] == "workflowCheckpoint"
#guard sub (ready run) ["runs"] == json% ["speckit-flow next 1234abcd"]
#guard sub (ready run) ["destinations"] == json% []
#guard checkpoint == partial_checkpoint
#guard act (ready direct_commit) ["actions", "checks"] == "skipHooksAndCi"
#guard act stale_review ["review"] == "obtainEvidence" && holds (sub stale_review ["restricted"]) "deliveryEvidence"
#guard [(checkpoint, "checks", "advanceWorkflow"), (paid, "cost", "exclude"),
    (unheard, "audio", "withholdListeningVerdict")].all
  fun (r, rule, action) => keys r == ["restricted"] && act r ["restricted", rule] == Json.str action &&
    filled (sub r ["restricted", rule, "instruction"])

/-! Guidance follows the operation. -/

#guard act (ready command) ["actions", "privilege"] == "runUnprivileged" && lacks (ready command) "next" &&
  lacks (sub (ready command) ["read"]) "docs/operating-constraints.md#packages-and-privileges"
#guard act (ready dependency) ["actions", "package"] == "addManagedAndCommitLocks"
#guard act (ready system_tool) ["actions", "package"] == "installSystem" &&
  !mentions (sub (ready system_tool) ["next"]) "uv or bun"
#guard ((strings (sub (ready workflow) ["skills"])).filter (· == "procedure-enforcement")).length == 1
#guard ["reading-transcripts", "writing-for-agent-audiences"].all (holds (sub (ready workflow) ["skills"]))
#guard holds (sub (ready edit) ["skills"]) "config-file-editing" && lacks (ready edit) "destinations" &&
  act (ready edit) ["actions", "editing"] == "editWithStructuredTool" &&
  lacks (sub (ready edit) ["actions"]) "audio"
#guard act (ready audio) ["actions", "audio"] == "listenToShortClip"

/-! An edit cannot outrun the assigned workflow. -/

#guard [(unbound, "plan"), (workflow_part, "feature"), (unfinished_plan, "feature")].all
  fun (r, intake) => keys r == ["restricted"] && sub r ["restricted", "workflow", "intake"] == Json.str intake
#guard act (ready direct_part) ["actions", "editing"] == "editWithStructuredTool"
#guard filled (sub (ready bound) ["runs"]) && sub (ready bound) ["runs"] == sub (ready run) ["runs"]

/-! Gathering evidence authorizes no work. -/

#guard act (ready gather) ["actions", "reading"] == "inspectLayout" && lacks (ready gather) "destinations"
#guard act (ready load) ["actions", "skills"] == "loadSelectedSkill"
#guard act (ready project_cli) ["actions", "skills"] == "loadProjectSkill"
#guard keys gather_and_edit == ["observe"]

/-! The reply follows the actual decision. -/

#guard holds (sub question_draft ["observe"]) "question"
#guard act (ready literal) ["question"] == "answerOnly"
#guard act incomplete ["restricted", "question"] == "answerAndRepair"
#guard act cause ["restricted", "question"] == "explainCauseAndRepair"
#guard act (ready corrected) ["continuation"] == "conclude"
#guard act open_work ["restricted", "continuation"] == "continueWork"
#guard act (ready done) ["continuation"] == "conclude"
#guard act diagnosis ["restricted", "failure"] == "diagnoseOnly"
#guard sub no_update ["restricted", "report", "send"] == false

/-! The first decision and the checkpoint cover the whole assignment. Each row is a name, an assignment,
    its route and its intake. -/

def decided : List (String × Json × String × Json) := [
  ("link a checkout", json% {"first":{"bucket":"mountAndSyncStorage","operation":"operate"}}, "direct", .null),
  ("rotate logs and retire artifacts", json% {"first":{"bucket":"cleanUpFilesAndReclaimSpace","operation":"operate"},"rest":[{"bucket":"maintainRepositoryHygiene","operation":"repair","target":"editCheck"}]}, "direct", .null),
  ("restore an established layout", json% {"first":{"bucket":"buildWidget","operation":"repair"},"boundedOwnerDirectiveNeedsNoSpec":true,"estimate":{"taskTokens":6000,"contextTokens":32000}}, "direct", .null),
  ("prepare the development environment", json% {"first":{"bucket":"integrateComponents","operation":"implement"},"mode":"preparation"}, "direct", .null),
  ("a small complete edit", json% {"first":{"bucket":"integrateComponents","operation":"implement"},"changes":[{"kind":"implementation","additions":30,"deletions":8}],"specification":"absent","estimate":{"taskTokens":6000,"contextTokens":32000}}, "direct", .null),
  ("design the shared storage service", json% {"first":{"bucket":"mountAndSyncStorage","operation":"plan"},"changes":[{"kind":"implementation","additions":30,"deletions":8}],"specification":"absent","estimate":{"taskTokens":32001,"contextTokens":32000}}, "owner-sdd", "feature"),
  ("plan a cross-repository integration", json% {"first":{"bucket":"integrateComponents","operation":"plan"},"changes":[{"kind":"implementation","additions":30,"deletions":8}],"specification":"absent"}, "owner-sdd", "feature"),
  ("a small patch in a multi-context change", json% {"first":{"bucket":"integrateComponents","operation":"implement"},"changes":[{"kind":"implementation","additions":30,"deletions":8}],"specification":"absent","estimate":{"taskTokens":32001,"contextTokens":32000}}, "owner-sdd", "feature"),
  ("a partial contract", json% {"first":{"bucket":"integrateComponents","operation":"implement"},"changes":[{"kind":"implementation","additions":30,"deletions":8}],"specification":"partial","estimate":{"taskTokens":32001,"contextTokens":32000}}, "owner-sdd", "revise"),
  ("estimated review overhead", json% {"first":{"bucket":"integrateComponents","operation":"implement"},"changes":[{"kind":"implementation","additions":30,"deletions":8}],"specification":"absent","estimate":{"taskTokens":32001,"contextTokens":32000},"disproportionateWorkflowCost":true}, "owner-sdd", "feature"),
  ("a continuing delivery", json% {"first":{"bucket":"integrateComponents","operation":"implement"},"changes":[{"kind":"implementation","additions":30,"deletions":8}],"specification":"absent","continuing":true,"estimate":{"taskTokens":6000,"contextTokens":32000}}, "owner-sdd", "feature"),
  ("a material decision remains open", json% {"first":{"bucket":"integrateComponents","operation":"implement"},"changes":[{"kind":"implementation","additions":30,"deletions":8}],"specification":"absent","ambiguity":"high","estimate":{"taskTokens":6000,"contextTokens":32000}}, "owner-sdd", "feature"),
  ("a bounded change with explicit scope risk", json% {"first":{"bucket":"integrateComponents","operation":"implement"},"changes":[{"kind":"implementation","additions":30,"deletions":8}],"specification":"absent","boundedOwnerDirectiveNeedsNoSpec":true,"drift":"high"}, "owner-sdd", "feature"),
  ("a large translation", json% {"first":{"bucket":"translateTechnicalMaterial","operation":"implement"},"changes":[{"kind":"implementation","additions":30,"deletions":8}],"specification":"absent","estimate":{"taskTokens":32001,"contextTokens":32000}}, "source-transfer", .null)]

#guard decided.all fun (_, q, route, intake) =>
  sub (ready (assigned q)) ["checkpoint"] ==
      Json.str (if route == "direct" then "directWithHooks" else "workflowCheckpoint") &&
    (items (sub (ready (assigned q)) ["destinations"])).map (fun d => (sub d ["route"], sub d ["intake"])) ==
      [(Json.str route, intake)]

/-- A diff does not estimate the work. -/
def unestimated : Json := assigned (json% {"first":{"bucket":"integrateComponents","operation":"implement"},"changes":[{"kind":"implementation","additions":30,"deletions":8}],"specification":"absent"})

#guard sub unestimated ["observe", "fields"] == json% ["estimate"]

/-- A specification does not establish a plan. -/
def unplanned : Json := assigned (json% {"first":{"bucket":"integrateComponents","operation":"implement"},"changes":[{"kind":"implementation","additions":30,"deletions":8}],"specification":"detailed","estimate":{"taskTokens":32001,"contextTokens":32000}})

#guard sub unplanned ["observe", "fields"] == json% ["plan"]

def twoRoutes : Json := assigned (json% {"first":{"bucket":"cleanUpFilesAndReclaimSpace","operation":"operate"},"changes":[{"kind":"implementation","additions":30,"deletions":8}],"specification":"absent","estimate":{"taskTokens":32001,"contextTokens":32000},"rest":[{"bucket":"integrateComponents","operation":"implement"}]})

#guard (items (sub twoRoutes ["tasks"])).map (sub · ["route"]) == [Json.str "direct", Json.str "owner-sdd"] &&
  sub (ready twoRoutes) ["checkpoint"] == "workflowCheckpoint"

def recorded : Json := assigned (json% {"first":{"bucket":"integrateComponents","operation":"implement","run":"1234abcd"},"changes":[{"kind":"implementation","additions":30,"deletions":8}],"specification":"absent"})

#guard ready recorded == json% {"checkpoint": "workflowCheckpoint", "destinations": [], "runs": ["1234abcd"]}

/-- The workflow owns the commit of work that it routes. -/
def owned : Json :=
  ((fromJson? (json% {"first":"commit","assignment":{"first":{"bucket":"integrateComponents","operation":"implement"},"changes":[{"kind":"implementation","additions":30,"deletions":8}],"specification":"absent","estimate":{"taskTokens":32001,"contextTokens":32000}},"yes":["namedByRequest","nonobviousRule"],"no":["privateMessage","separatelyBilled","includedScriptedRoute","destructiveGit","editBlocksUpdate","hookRewrote","policyIdsMissing"]}) : Except String Procedure.Context).bind (·.route)).toOption.getD .null

#guard owned == json% {"restricted": {"checks": "advanceWorkflow"}}

def sized : Json :=
  (Estimation.estimate Assignment.result (json% {"assignment":{"first":{"bucket":"integrateComponents","operation":"implement"},"changes":[{"kind":"implementation","additions":30,"deletions":8}],"specification":"absent"},"size":"l","complexity":"low","drift":"low","ambiguity":"low","direct":{"source":"integration","unit":"component","count":2,"lower":3000,"upper":5500},"contextTokens":32000})).toOption.getD .null

#guard ["lower", "upper"].all fun end_ => sub sized ["workflow", end_, "ready", "checkpoint"] == "workflowCheckpoint"

end Policy.Cases
