import PlanGit

open Lean OpenMath.Wire OpenMath.Plan

namespace OpenMath.Feature

structure Spec where
  schema_version : String
  feature : String
  title : String
  issue : Option String := none
  requirements : List Requirement
  scenarios : List Json := []
  clarifications : List Json := []
  deriving FromJson, ToJson

def Spec.parse (feature : String) (value : Json) : Except String Spec := do
  unless exactFields value ["schema_version","feature","title","requirements"]
      ["issue","scenarios","clarifications"] &&
      (rows (get value "requirements")).all (fun r => exactFields r ["id","statement","acceptance"] []) do
    throw "Invalid specification fields"
  let defaults := Json.mkObj [("scenarios", .arr #[]), ("clarifications", .arr #[])]
  let s : Spec ← fromJson? (defaults.mergeObj value)
  unless s.schema_version == "speckit.spec.v1" && s.feature == feature &&
      !blank s.title && s.issue.all issueRef && !s.requirements.isEmpty do
    throw s!"Expected speckit.spec.v1 with a title and requirements for {feature}"
  let ids := s.requirements.map (·.id)
  uniqueIds "requirement" ids
  for r in s.requirements do
    if [r.id,r.statement,r.acceptance].any blank then throw "Incomplete requirement"
  for item in s.scenarios do
    unless exactFields item ["requirement","given","when","then"] [] && ids.contains (field item "requirement") &&
        ["given","when","then"].all (fun k => !blank (field item k)) do
      throw "A scenario needs a requirement ID, given, when and then"
  for item in s.clarifications do
    unless exactFields item ["question","decision","source"] [] && ["question","decision","source"].all (fun k => !blank (field item k)) do
      throw "A clarification needs a question, decision and source"
  return s

def specOf (plan : PlanDocument) : Spec :=
  ⟨"speckit.spec.v1",plan.feature,plan.title,plan.issue,plan.requirements,[],[]⟩

theorem preserves_requirements (p : PlanDocument) : (specOf p).requirements = p.requirements := rfl

structure Decision where
  issue : String
  choice : String
  evidence : String
  deriving FromJson, ToJson

structure Design where
  schema_version : String
  feature : String
  decisions : List Decision
  milestones : List Milestone
  deriving FromJson, ToJson

def Design.parse (feature : String) (raw : Json) : Except String Design := do
  let d : Design ← fromJson? raw
  unless exactFields raw ["schema_version","feature","decisions","milestones"] [] &&
      d.schema_version == "speckit.design.v1" && d.feature == feature &&
      !d.decisions.isEmpty && !d.milestones.isEmpty do
    throw s!"Expected design decisions and milestones for {feature}"
  for row in rows (get raw "decisions") do
    unless exactFields row ["issue","choice","evidence"] [] &&
        ["issue","choice","evidence"].all (fun k => !blank (field row k)) do
      throw "Each decision needs an issue, a choice and evidence"
  for row in rows (get raw "milestones") do
    unless exactFields row ["id","title","deliverable","inspect","acceptance_cmd","budget_hours"] [] &&
        ["id","title","deliverable","inspect","acceptance_cmd"].all (fun k => !blank (field row k)) do
      throw "Expected a complete milestone with an acceptance command"
  uniqueIds "milestone" (d.milestones.map (·.id))
  return d

structure Assessment where
  requirement : String
  status : String
  evidence : String
  deriving FromJson, ToJson

structure Finding where
  requirement : String
  severity : String
  description : String
  resolution : String
  deriving FromJson, ToJson

structure Review where
  schema_version : String
  feature : String
  requirements : List Requirement
  assessments : List Assessment
  findings : List Finding
  deriving FromJson, ToJson

def covers (spec : Spec) (review : Review) : Bool :=
  let assessed := review.assessments.map (·.requirement)
  let ids := spec.requirements.map (·.id)
  ids.all assessed.contains && assessed.all ids.contains && assessed.eraseDups == assessed

theorem assessment_for_each_requirement {s : Spec} {r : Review} (h : covers s r = true)
    {q : Requirement} (member : q ∈ s.requirements) :
    ∃ a ∈ r.assessments, a.requirement = q.id := by
  simp [covers] at h
  exact h.1.1 q member

def Review.parse (s : Spec) (raw : Json) : Except String Review := do
  let r : Review ← fromJson? raw
  unless exactFields raw ["schema_version","feature","requirements","assessments","findings"] [] &&
      r.schema_version == "speckit.review.v1" && r.feature == s.feature &&
      (rows (get raw "requirements")).all (fun q => exactFields q ["id","statement","acceptance"] []) &&
      r.requirements == s.requirements && covers s r do
    throw s!"Review every current requirement of {s.feature} exactly once"
  for a in rows (get raw "assessments") do
    unless exactFields a ["requirement","status","evidence"] [] && !blank (field a "evidence") &&
        ["met","gap","open"].contains (field a "status") do
      throw "Each assessment needs a requirement ID, status (met, gap or open) and evidence"
  for f in r.findings do
    unless s.requirements.any (·.id == f.requirement) && !blank f.description &&
        ["critical","high","medium","low"].contains f.severity do
      throw "Each finding needs a current requirement ID, severity, description and resolution"
  for row in rows (get raw "findings") do
    unless exactFields row ["requirement","severity","description","resolution"] [] do
      throw "Invalid review finding fields"
  return r

def Review.accept (r : Review) : Except String Unit := do
  if r.assessments.any (·.status != "met") || r.findings.any (fun f => blank f.resolution) then
    throw "Resolve the findings and supply evidence for each requirement before continuing"

def validateBundle (name : String) (p : Option PlanDocument) (spec design review : Option Json)
    (requireReview := false) : Except String Unit := do
  let s ← match spec, p with
    | some raw, _ => Spec.parse name raw
    | none, some plan => pure (specOf plan)
    | _, _ => throw s!"No structured requirements for {name}"
  if p.any (fun plan => plan.feature != name || plan.requirements != s.requirements || plan.issue != s.issue) then
    throw s!"The plan and specification disagree on the feature, issue or requirements of {name}"
  if let some raw := design then
    let d ← Design.parse name raw
    if p.any (·.milestones != d.milestones) then throw s!"The design and plan milestones differ for {name}"
  if let some raw := review then
    (← Review.parse s raw).accept
  else if requireReview then throw s!"Missing specs/{name}/review.json"

def regular (path : Root) : IO Unit := do
  match ← path.symlinkMetadata.toBaseIO with
  | .ok info => if info.type == .symlink then throw (IO.userError s!"Refusing a symbolic link at {path}")
  | .error (.noFileOrDirectory ..) => pure ()
  | .error error => throw error

def checkPaths (root : Root) (name : String) : IO Unit := do
  let dir := root / "specs" / name
  regular (root / "specs")
  regular dir
  for file in ["spec.json","design.json","plan.json","review.json"] do regular (dir / file)

def safe (name : String) : Bool :=
  !["", ".", ".."].contains name && !name.startsWith "-" &&
    name.all fun c => c.isAlphanum || ['_','-','.'].contains c

def nameOf (root : Root) (input : String) : Except String String := do
  let path := (((input.dropPrefix (root.toString ++ "/")).dropPrefix "./").dropSuffix "/").toString
  let name ← match path.splitOn "/" with
    | [s] | ["specs",s] => pure s
    | _ => throw "Use a feature directory inside specs/"
  unless safe name do throw "Invalid feature name"
  return name

def project : IO Root := do
  let result ← gitOutput "." ["rev-parse","--show-toplevel"]
  if result.exitCode == 0 then return strip result.stdout
  let some path ← IO.getEnv "SPECIFY_INIT_DIR" | throw (IO.userError "Open a repository or set SPECIFY_INIT_DIR")
  IO.FS.realPath path

def readObject (path : Root) : IO Json := do
  let value ← IO.ofExcept (Json.parse (← IO.FS.readFile path))
  unless value.getObj?.isOk do throw (IO.userError s!"Expected a JSON object in {path}")
  return value

structure Principle where
  id : String
  rule : String
  authority : String
  deriving FromJson, ToJson

structure Constitution where
  schema_version : String := "speckit.constitution.v1"
  project : String
  version : String
  ratified : String
  amended : String
  principles : List Principle
  deriving FromJson, ToJson

def Constitution.valid (c : Constitution) : Bool :=
  c.schema_version == "speckit.constitution.v1" && !blank c.project &&
    (c.version.splitOn ".").length == 3 && (c.version.splitOn ".").all (·.toNat?.isSome) &&
    [c.ratified, c.amended].all (fun date => date.length == 10 && !date.startsWith "0000" &&
      (Std.Time.PlainDate.fromLeanDateString date).isOk) && c.ratified ≤ c.amended &&
    !c.principles.isEmpty && c.principles.all (fun p => ![p.id,p.rule,p.authority].any blank)

def Constitution.parse (raw : Json) : Except String Constitution := do
  let c : Constitution ← fromJson? raw
  unless exactFields raw ["schema_version","project","version","ratified","amended","principles"] [] &&
      (rows (get raw "principles")).all (fun row => exactFields row ["id","rule","authority"] []) &&
      c.valid do throw "Expected a versioned constitution with dates, principles and their authorities"
  uniqueIds "principle" (c.principles.map (·.id))
  return c

theorem Constitution.has_authority {c : Constitution} (h : c.valid = true) {p : Principle}
    (member : p ∈ c.principles) : blank p.authority = false := by
  have covered := (Bool.and_eq_true_iff.mp h).2
  have row := List.all_eq_true.mp covered p member
  simp at row
  exact row.2.2

def constitution (root : Root) : IO Constitution := do
  let dir := root / ".specify" / "memory"
  let path := dir / "constitution.json"
  for item in [root / ".specify",dir,path] do regular item
  IO.ofExcept (Constitution.parse (← readObject path))

def checkBundle (directory : Root) (name revision : String) (plan : Option PlanDocument)
    (requireReview := false) : IO Unit := do
  let read := fun (file : String) => do
    let path := directory / file
    if revision == "worktree" then
      regular path
      if ← path.pathExists then return some (← readObject path)
    else if ← atRevision "." revision path.toString then
      return some (← IO.ofExcept (Json.parse (← git "." ["show",revision ++ ":" ++ path.toString])))
    return none
  IO.ofExcept (validateBundle name plan (← read "spec.json") (← read "design.json")
    (← read "review.json") requireReview)

def selected (root : Root) (explicit : String) : IO String := do
  if explicit != "" then return ← IO.ofExcept (nameOf root explicit)
  for key in ["SPECIFY_FEATURE_DIRECTORY","SPECIFY_FEATURE"] do
    if let some value ← IO.getEnv key then
      if value != "" then return ← IO.ofExcept (nameOf root value)
  let current := root / ".specify" / "feature.json"
  regular (root / ".specify")
  regular current
  if ← current.pathExists then
    return ← IO.ofExcept (nameOf root (field (← readObject current) "feature_directory"))
  let branch := strip (← gitOutput root ["branch","--show-current"]).stdout
  if safe branch && (← (root / "specs" / branch).isDir) then return branch
  throw (IO.userError "Select a feature with --feature NAME or SPECIFY_FEATURE_DIRECTORY")

def paths (root : Root) (name : String) (hasSpec : Bool) : List (String × Json) :=
  let dir := root / "specs" / name
  let file := fun (path : String) => Json.str (dir / path).toString
  [("REPO_ROOT",.str root.toString),("BRANCH",.str name),("FEATURE_DIR",.str dir.toString),
    ("FEATURE_SPEC",file (if hasSpec then "spec.json" else "plan.json")),
    ("IMPL_PLAN",file "design.json"),("TASKS",file "plan.json"),("REVIEW",file "review.json")]

def template (key name title : String) (reqs : List Requirement) : Except String Json := do
  let header := fun (version : String) => [("schema_version",Json.str ("speckit." ++ version ++ ".v1")),
    ("feature",Json.str name)]
  match key with
  | "constitution-template" =>
    return toJson (Constitution.mk "speckit.constitution.v1" "" "1.0.0" "" "" [])
  | "spec-template" => return toJson (Spec.mk "speckit.spec.v1" name title none reqs [] [])
  | "plan-template" => return Json.mkObj (header "design" ++ [("decisions",.arr #[]),("milestones",.arr #[])])
  | "tasks-template" =>
    return Json.mkObj (header "plan" ++ [("title",.str title),("requirements",toJson reqs),
      ("workflow",.str "owner-sdd"),("milestones",.arr #[]),("units",.arr #[]),("tasks",.arr #[])])
  | "checklist-template" | "review-template" =>
    return Json.mkObj (header "review" ++ [("requirements",toJson reqs),("findings",.arr #[]),("assessments",.arr #[])])
  | _ => throw s!"Unknown structured template {key}"

def create (root : Root) (description : String) (option : String → String) : IO Json := do
  let specs := root / "specs"
  regular specs
  let short := option "short-name"
  let raw := if short == "" then description else short
  let slug := "-".intercalate (((raw.toLower.map fun c => if c.isAlphanum then c else '-').splitOn "-").filter (!·.isEmpty))
  if slug.isEmpty then throw (IO.userError "Give a short name or feature title")
  let mut number := option "number"
  if option "timestamp" != "" then
    if number != "" then throw (IO.userError "Choose --number or --timestamp")
    number := strip (← IO.Process.run {cmd := "date", args := #["+%Y%m%d-%H%M%S"]})
  else
    if number == "" then
      let mut n := 0
      if ← specs.isDir then
        for f in ← specs.readDir do
          if let first :: _ :: _ := f.fileName.splitOn "-" then
            if first.length < 8 then n := max n (first.toNat?.getD 0)
      number := toString (n+1)
    unless number.toNat?.isSome do throw (IO.userError "Expected a numeric feature number")
    number := String.ofList (List.replicate (3-number.length) '0') ++ number
  let name ← IO.ofExcept (nameOf root (number ++ "-" ++ slug))
  let dir := specs / name
  let spec := dir / "spec.json"
  checkPaths root name
  regular (root / ".specify")
  regular (root / ".specify" / "feature.json")
  let dry := option "dry-run" != ""
  let present ← dir.pathExists
  if present && option "allow-existing" == "" then throw (IO.userError s!"Feature already exists at {dir}")
  if !dry then
    IO.FS.createDirAll specs
    unless present do IO.FS.createDir dir
    unless (← spec.pathExists) || (← (dir / "plan.json").pathExists) do
      let title := if description.isEmpty then slug else description
      let initial ← IO.ofExcept (template "spec-template" name title [])
      IO.FS.writeFile spec (initial.pretty ++ "\n")
    unless ["1","true"].contains ((← IO.getEnv "SPECIFY_FEATURE_NO_PERSIST").getD "") do
      IO.FS.createDirAll (root / ".specify")
      let ref := Json.mkObj [("feature_directory",.str ("specs/" ++ name))]
      IO.FS.writeFile (root / ".specify" / "feature.json") (ref.pretty ++ "\n")
  let file := if (← spec.pathExists) || !(← (dir / "plan.json").pathExists) then spec else dir / "plan.json"
  return Json.mkObj [("BRANCH_NAME",.str name),("FEATURE_NUM",.str number),
    ("SPEC_FILE",.str file.toString),("FEATURE_DIR",.str dir.toString),("DRY_RUN",.bool dry)]

def inspect (command : String) (option : String → String) : IO Json := do
  let root ← project
  let name ← selected root (option "feature")
  checkPaths root name
  let dir := root / "specs" / name
  let spec := dir / "spec.json"
  let plan := dir / "plan.json"
  let design := dir / "design.json"
  let hasSpec ← spec.pathExists
  let hasPlan ← plan.pathExists
  let hasDesign ← design.pathExists
  let fields := paths root name (hasSpec || !hasPlan)
  if option "paths-only" != "" then return Json.mkObj fields
  let required := option "require-tasks" != ""
  let p ← if hasPlan && (required || !hasSpec || !hasDesign && command != "setup-plan") then
    some <$> loadFile plan else pure none
  if p.any (·.feature != name) then throw (IO.userError s!"Feature does not match {dir}")
  if required && p.isNone then throw (IO.userError s!"Missing {plan}")
  let needsSpec := option "require-spec" != "" || command != "prerequisites"
  let s ← if hasSpec then
      some <$> IO.ofExcept (Spec.parse name (← readObject spec))
    else pure (p.map specOf)
  if needsSpec && s.all (·.requirements.isEmpty) then throw (IO.userError s!"Missing requirements in {dir}")
  let reviewRequired := option "require-review" != ""
  if required || reviewRequired then checkBundle dir name "worktree" p reviewRequired
  let key := match command with
    | "setup-plan" => "plan-template"
    | "setup-tasks" => "tasks-template"
    | _ => option "template"
  if command != "setup-plan" then
    if hasDesign then
      discard <| IO.ofExcept (Design.parse name (← readObject design))
    else if p.isNone then throw (IO.userError s!"Missing {design} or {plan}")
  let mut files := #[]
  for entry in ← dir.readDir do
    if entry.fileName.endsWith ".json" && (entry.fileName != "plan.json" || required ||
        option "include-tasks" != "" || !hasSpec || !hasDesign) then files := files.push entry.fileName
  let mut result := fields ++ [("AVAILABLE_DOCS",toJson (files.qsort (· < ·))),("SPEC",toJson s)]
  if hasPlan && !hasDesign && command != "setup-plan" then
    result := ("IMPL_PLAN",.str plan.toString) :: result.filter (·.1 != "IMPL_PLAN")
  unless key.isEmpty do
    let data ← IO.ofExcept (template key name (s.map (·.title) |>.getD name) (s.map (·.requirements) |>.getD []))
    let mut data := data
    if key == "tasks-template" then
      if let some issue := s.bind (·.issue) then data := data.setObjVal! "issue" (.str issue)
      if hasDesign then data := data.setObjVal! "milestones" (get (← readObject design) "milestones")
      else if let some existing := p then data := toJson existing
    result := result ++ [("TEMPLATE",data)]
  return Json.mkObj result

end OpenMath.Feature
