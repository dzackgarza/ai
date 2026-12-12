# Tasks: Released contract, protocol 2

**Input**: [spec.md](spec.md), [plan.md](plan.md), [research.md](research.md),
[data-model.md](data-model.md), [contracts/protocol-2.md](contracts/protocol-2.md),
[quickstart.md](quickstart.md).

## Execution order

Task IDs are stable, not a total order. Follow the actual dependencies of the first selected
category interfaces and the advertised protocol. Work with the current cas-dsl T001–T004 and the
actual mathematical and computational owners. The contract and the initial checked direct Lean
client and real leaf develop together. Neither a completed generic kernel nor the surface DSL
nor advanced category data forms are prerequisites to the first real finite computation.
Historical consumer identifiers in individual tasks below refer to the archived workload
requirements, not active dependencies. All original substantive protocol checks remain due.

Each frame task changes the Lean codec, the native binding, public documentation and applicable
real-process tests together. Run contract tests after `just setup`; preserve existing valid code.
Use the current shared compatible tuple and publish the tested release before dependent work.

## Phase 1: Setup

- [ ] T001 Recover the applicable protocol-2 implementation at `a0417b0`, the historical
  integration branch and any outstanding local work. Compare actual code with the current
  contract and preserve valid changes. Do not reset or discard another workstream's modifications.
  **Acceptance**: applicable work is available in a published revision; any superseded mechanism
  is replaced against the actual contract, not carried forward merely because it existed.
- [ ] T002 Reconcile recovered implementation, constitution, public spec and current plan on the
  current contract development line (FR-028). **After**: T001. **Acceptance**: no old-kernel
  dependency or conflicting protocol semantics remains operative; genuine existing checks remain.

- [X] T022 Move `main` to the Mathlib revision and the toolchain that the research image records
  (FR-026; research R18; issue #12). On `main`, set `lean-toolchain` to the toolchain of the image
  and run `lake update lean_categories`; repair in this repository each module that the new
  Mathlib breaks, with its statement unchanged; close #12 with a comment that names the commit.
  **Files**: `lean-toolchain`, `lake-manifest.json`, `.github/workflows/ci.yml`, the modules that
  the update breaks.
  **Check**: in a container made from the image, `lake build` passes and `lake env lean` elaborates
  a file whose only line is `import Mathlib` (SC-007).
  **Acceptance**: `lake-manifest.json` names the Mathlib revision that the image records.
  **Consumer**: shared research image and cas-dsl T001–T003. **After**: none.

## Phase 2: Foundational

- [ ] T003 Build the tier 1 harness and both protocol peers at negotiation (FR-020; research R11,
  R16). Add `pytest` as a dev dependency (`uv add --dev pytest`); add recipes `setup` (`uv sync
  --frozen`, `lake build cas-peer`) and `test` (`uv run --frozen pytest tests/contract`) to
  `justfile`, and run `test` in `test-push` and in CI after `setup`. Write `peer/Driver.lean`
  (executable `cas-peer` in `lakefile.lean`, importing only `CasContract.Port` and
  `CasContract.Failure`): `cas-peer run SCENARIO -- LEAF_COMMAND` starts the leaf, runs
  `negotiateV2`, sends each scenario frame and compares each reply or outcome, exiting nonzero at
  the first difference; `cas-peer manifest PATH` decodes a manifest. Write `peer/protocol_peer.py`
  and `peer/leaves.json`: an SDK leaf whose replies come from the scenario file given as its
  argument. Write `tests/leaves/immediate.py`, an SDK leaf that negotiates and answers one
  immediate request. Write `tests/conftest.py`, which writes `tests/logs/<UTC>-<rev>.log` and
  appends one record per test to `tests/timing/records.jsonl` (research R12).
  **Files**: `pyproject.toml`, `uv.lock`, `justfile`, `.github/workflows/ci.yml`,
  `lakefile.lean`, `peer/Driver.lean`, `peer/protocol_peer.py`, `peer/leaves.json`,
  `peer/README.md`, `tests/conftest.py`, `tests/leaves/immediate.py`, `tests/contract/test_peer.py`,
  `tests/logs/`, `tests/timing/records.jsonl`.
  **Check**: `just setup && just test` runs a test that negotiates between `cas-peer` and
  `tests/leaves/immediate.py` and a test in which `cas-peer` drives `peer/protocol_peer.py`
  through its scenario.
  **Acceptance**: the run writes one log and one timing record per test and finishes in under five
  minutes (SC-001, SC-002); raw logs and timings stay outside Git. **Consumer**: kernel T017 (protocol peer for its checks).
  **After**: T002.

## Phase 3: User Story 2 and User Story 1 — the protocol frames

- [ ] T004 [US2] Framing and negotiation (FR-001, FR-002, FR-003; disagreement D1). Delete
  `Ready`, `readyOf`, the `capabilities` field and every v1 frame and argument from
  `CasContract/Port.lean`, `python/cas_port.py` and the documents; keep `ReadyV2`,
  `negotiateV2`, `checkHelloV2Ack`; state the request grammar and monotone request IDs.
  **Files**: `CasContract/Port.lean`, `python/cas_port.py`, `python/cas_session.py`,
  `api/python-sdk.md`, `api/manifest.md`, `api/wire-examples.md`, `tests/contract/test_negotiation.py`,
  `tests/leaves/immediate.py`, `tests/scenarios/negotiation-*.json`.
  **Check**: `uv run --frozen pytest tests/contract/test_negotiation.py`, then
  `git grep -n "readyOf\|adapter_version\|capabilities" -- CasContract python api` prints nothing.
  **Acceptance**: the tests show a complete negotiation; a `ready` frame without `suspend-resume/2`
  gives `unavailable` with `incompatible_protocol` and no request; an extra feature string is
  accepted; an extra field is malformed. **Consumer**: kernel T017. **After**: T003.
- [ ] T005 [US1] [US3] Manifest (FR-004; D2; issue #1). Make `backends`, `registrations`, `args`,
  `preferredRoutes`, `category` and `version` required; implement the typed category-version
  metadata and admit each exact quadruple with Manifest.admit on the checked port payloads, using the existing route resolver (FR-004), reject every unknown field, keep the nonempty-route rule, and
  keep all-or-none admission of a manifest. Add the manifest of User Story 3, two registrations of
  one operation at one input form with different backends.
  **Canonical fields** (data model, lines 12-15): `Backend.name` is unique and each
  `Registration.backend` names a declared backend (`data-model.md:12-13`); a registration's
  `operation`, `input`, `category` and `version` are one exact port admitted at the declared
  category/version, where the version is a nonnegative integer of a published supported domain
  (`data-model.md:13-14`); `PreferredRoute.route` is nonempty and a surviving route of `name` on
  `receiver` (`data-model.md:15`). **Source decisions**: `research.md` R8, "T005 typed supplier"
  — the payload is `meth.cardinality` resolved through
  `fun.sets.cardinality : Core(Sets) ⥤ Disc(Card)` with its checked input object; the supported
  versions are `obj.sets.fin@1` and `obj.sets.integers@2`; a preferred route resolves its
  receiver identifier to the registered category expression and each ordered label to a typed
  `EdgeRef` before `isFirstOperationBindingRoute`.
  **Work surfaces**: `cas-peer manifest PATH` in `peer/Driver.lean` decodes the document and then
  calls the shared typed `Manifest.admit` (`CasContract/Interface.lean`) with the checked port
  supplier and the real route resolver; a command that stops at `Manifest.parse` and echoes the
  input does not satisfy this task. The typed admission returns the resolved payloads, and the
  command prints those, keeping the `invalid` (reached semantic) and `malformed` (document/wire)
  strata distinct with `registrations: []` on rejection.
  The local typed control in `CasContract/InterfaceTests.lean` carries the actual resolved
  functor-action payload together with its checked input object, and the category-local ports
  `obj.sets.fin@1` and `obj.sets.integers@2`; a `Name × Name` payload or an `obj.sets.fin` row at
  version 0 is replaced, not retained.
  **Proof obligations**: independent admission of the valid first row; every competing-provider
  pair admitted in either input order without ranking; the schema-valid semantically invalid
  second row rejected at its exact index with no admitted prefix; a surviving preferred route and
  a shadowed one — `·` on `cat.groups` along `fun.groups.monoid` survives, while the same name on
  `cat.rings` along `fun.rings.multiplicative_monoid` is rejected because `cat.rings` binds `·`
  directly; and malformed, unknown or non-serving typed route identities (unknown functor,
  classifier or constructor, a label that is not an edge of the current expression, an unknown
  receiver identifier) rejected rather than only an empty route. Keep the existing schema,
  category, version and backend negatives.
  **Files**: `peer/Driver.lean`, `CasContract/Interface.lean`,
  `CasContract/InterfaceTests.lean`, the checked port supplier generated per `research.md` R8,
  `CasContract/Registration.lean`, `api/manifest.md`, `api/manifest.schema.json`,
  `tests/contract/test_manifest.py`, `tests/scenarios/manifest-*.json`,
  `tests/scenarios/two-providers.json`.
  **Check**: `uv run --frozen pytest tests/contract/test_manifest.py`, plus the typed control
  `lake env lean CasContract/InterfaceTests.lean` after `lake build cas-peer`.
  **Acceptance**: `cas-peer manifest` accepts the example of `api/manifest.md` and
  `tests/scenarios/two-providers.json` with both registrations and no order between them; it
  rejects a field `priority`, a missing `registrations`, an empty `route`, and a manifest whose
  second registration is invalid, naming the field or row and admitting none of its registrations
  (issue #1); missing, unknown or inconsistent category/version also rejects all rows. **Consumer**: kernel T017, kernel T028. **After**: T004.
- [ ] T006 [US2] Exact references and graph controls (FR-005). Complete the decoders of
  `inputRef`, `resultRef`, `scopeRef`, `$cas.project` and `$cas.apply` and the SDK `Proxy` and
  gateway checks.
  **Files**: `CasContract/Port.lean`, `python/cas_session.py`, `api/kernel-service.md`,
  `api/python-sdk.md`, `tests/contract/test_references.py`, `tests/leaves/references.py`,
  `tests/scenarios/references-*.json`.
  **Check**: `uv run --frozen pytest tests/contract/test_references.py`.
  **Acceptance**: a self, forward or out-of-range `resultRef`, a negative `inputRef` index and a
  `scopeRef` of an expired frame are rejected, and valid references pass unchanged.
  **Consumer**: kernel T018. **After**: T004.
- [ ] T007 [US2] Replies, exports, export invocation and discard (FR-006, FR-007, FR-008). Fix the
  exact `ok` reply with `exports`; one export entry per new token; the `$cas.invoke_export`
  grammar with the capture prefix and the `published` and `dependent` contexts; invocation-local
  frames; `$cas.discard` and its acknowledgement.
  **Files**: `CasContract/Port.lean`, `python/cas_session.py`, `api/kernel-service.md`,
  `api/python-sdk.md`, `tests/contract/test_replies_exports.py`, `tests/leaves/exports.py`,
  `tests/scenarios/exports-*.json`.
  **Check**: `uv run --frozen pytest tests/contract/test_replies_exports.py`.
  **Acceptance**: an export with two captures is invoked twice with fresh frames; a duplicate
  token entry is malformed; a reply without `exports` is malformed; discard revokes only the
  tokens of its request and a later invocation of a revoked token fails as `unavailable`.
  **Consumer**: kernel T021, kernel T020. **After**: T006.
- [ ] T008 [US2] [US3] Failure strata (FR-011; D4; pull request #6). Add `internal` to
  `CasContract/Failure.lean`; map `error`, `unsupported` and malformed replies; rewrite the
  failure table of `api/kernel-service.md` with stratum names; close pull request #6 with a
  comment that names the commit that carries its stratum.
  **Files**: `CasContract/Failure.lean`, `CasContract/Port.lean`, `api/kernel-service.md`,
  `tests/contract/test_failures.py`, `tests/leaves/failing.py`, `tests/scenarios/failures-*.json`.
  **Check**: `uv run --frozen pytest tests/contract/test_failures.py`.
  **Acceptance**: each of the seven strata is reached from a real frame or an empty registration
  set; `unsupported` naming a different `op` is malformed; a well-framed reply with arbitrary
  opaque data is admitted and no stratum names it (User Story 3, scenario 2).
  **Consumer**: kernel T027. **After**: T007.
- [ ] T009 [US1] Deferred programs (FR-009; D5). State and decode `deferredData` with backward
  references, reject a nested literal `deferredData`, and state that a child with no eligible
  realization gives the parent the `noImplementation` outcome naming the child operation.
  **Files**: `CasContract/Port.lean`, `python/cas_port.py`, `api/deferred.schema.json`,
  `api/kernel-service.md`, `tests/contract/test_deferred.py`, `tests/leaves/deferred.py`,
  `tests/scenarios/deferred-*.json`.
  **Check**: `uv run --frozen pytest tests/contract/test_deferred.py`.
  **Acceptance**: a two-node program with `resultRef(0)` in the second call is accepted, and a
  nested `deferredData` and a forward reference are rejected. **Consumer**: kernel T022.
  **After**: T008.
- [ ] T010 [US1] Adaptive suspension and the `noImplementation` slot (FR-010; D6; research R5).
  Add `cas_session.NoImplementation`, send it to the generator at its slot, reject a leaf reply
  that contains the constructor `noImplementation` before it is written, admit the constructor in
  the Lean decoder only in `$cas.resume` `results`, and keep one-use tokens and repeated
  suspension.
  **Files**: `CasContract/Port.lean`, `python/cas_session.py`, `api/python-sdk.md`,
  `api/kernel-service.md`, `tests/contract/test_suspension.py`, `tests/leaves/suspending.py`,
  `tests/scenarios/suspension-*.json`.
  **Check**: `uv run --frozen pytest tests/contract/test_suspension.py`.
  **Acceptance**: a generator that suspends with two children receives a proxy and a
  `NoImplementation("op.x","in.x")`, then suspends again with a new token and returns; a second
  resume of a consumed token is malformed; an empty child group is malformed; a reply containing
  `noImplementation` raises in the SDK and no frame is written. **Consumer**: kernel T023.
  **After**: T009.
- [ ] T011 [US2] Decision replies (FR-012; D14; research R6). Decode and encode the `Option Bool`
  decision packet as the value of every decision reply (property requests and morphisms into
  $\Omega$), map `none` to the outcome `unknown` with no stratum, add the SDK helper
  `cas_session.decision`, and keep the leaf statuses `ok`, `suspended`, `unsupported` and `error`.
  **Files**: `CasContract/Port.lean`, `python/cas_session.py`, `api/python-sdk.md`,
  `api/kernel-service.md`, `tests/contract/test_decision.py`, `tests/leaves/predicate.py`,
  `tests/scenarios/decision-*.json`.
  **Check**: `uv run --frozen pytest tests/contract/test_decision.py`.
  **Acceptance**: the packets `some true`, `some false` and `none` decode to two truth values and
  the outcome `unknown`; a JSON boolean, a string and a reply with `status:"unknown"` are
  malformed. **Consumer**: kernel T302, kernel T113. **After**: T010.
- [ ] T012 [US1] Routine observations and SDK logging (FR-013, FR-023). Keep
  `routine-observations/1` and `invoke_routine`; add the standard-error logger of every frame,
  handler, export, suspension, resume and disposal.
  **Files**: `python/cas_session.py`, `api/python-sdk.md`, `tests/contract/test_routines.py`.
  **Check**: `uv run --frozen pytest tests/contract/test_routines.py`.
  **Acceptance**: a negotiated reply has one `entrypoint` and one `delegated` record, a base hello
  has no `routines` field, and the run log has one log line per frame. **Consumer**: kernel T100.
  **After**: T011.
- [ ] T013 [US1] Public documents (FR-017, FR-018, FR-019; D3, D7–D11). Delete the legacy recipe
  framing, the raw-receiver permission and the three legacy wire forms; add `exports` to every
  example reply; delete the nearest-binding rule and link C6 and FR-004; remove the greatest
  common divisor condition from the scalar-literal admission rule; replace "producer receipt" by
  the kernel's retained occurrence of the executed action; replace restated catalogue mathematics
  by links to generated rows; state FR-017 and FR-018 with one example each. Write the test that
  replays each example frame of these documents through `cas-peer`.
  **Files**: `api/kernel-service.md`, `api/README.md`, `api/wire-examples.md`, `api/manifest.md`,
  `tests/contract/test_document_examples.py`, `tests/scenarios/document-examples-*.json`.
  **Check**: `uv run --frozen pytest tests/contract/test_document_examples.py`, then the two
  commands of SC-004.
  **Acceptance**: each example frame of these documents is accepted by `cas-peer` when a scenario
  replays it, and SC-004 holds. **Consumer**: kernel T028, kernel T042, kernel T061, kernel T322.
  **After**: T012.

## Phase 4: User Story 1 — the generated category interface

- [ ] T014 [US1] Exporter: category view and structural flag (FR-014, FR-015; D12, D13; research
  R8, R9). Publish the actual typed catalogue at its structural owners directly from the built contract checkout, without requiring a successor kernel. Establish shared concrete port descriptions and use InterfacePort.publication on exactly the checked ports admitted by Manifest.admit for the checked publication; do not enumerate independent operation/form sets. Complete `categoryInterfaces` with object and morphism constructors, operations at
  their domains, immediate functor actions and dependencies; write `structural` on each functor
  row and functor action; generate the category-version domains and typed registration addresses
  from the pinned accepted declarations and selected public interfaces; commit generated output.
  **Files**: `tools/export_declared_ports.lean`, `CasContract/Interface.lean` and the shared checked publication probe,
  `tools/export_api.py`, `api/README.md`; generated `api/declared-ports.json`,
  `api/extension-ports.json`.
  **Check**: `jq` over `api/declared-ports.json`: every row of `functors` has a boolean
  `structural` equal to its lean-categories row at the pinned revision (SC-005), and the `cat.sets`
  entry exposes its actual catalogue members; the first released version exposes only its exact specified domain. The Core(Sets) entry owns the cardinality functor action. Check exported port keys against the actual admission relation, including wrong version, wrong owner and mismatched operation/form negatives.
  **Acceptance**: the provenance of the generated files names the locked revisions.
  **Consumer**: kernel T028; computational milestone order (kernel plan). **After**: T013.
- [ ] T021 [US1] Value forms of category data (FR-025; D17; research R17; issue #14). Declare in
  `api/wire-examples.md` and `api/kernel-service.md`, and generate in `api/declared-ports.json`, the
  form, validators, one worked example and one malformed example of each data kind of #14: native
  constructor packets for `obj.sets.degrees`; registered rows applied to registered points for
  non-integral rationals, irrational reals, complex numbers, Kähler differentials and matrices;
  the power-object rows of lean-categories #191 for infinite subsets; the binder operation of
  #190 for binder requests; the registered limit with shape-object legs of #187 for a product with
  an infinite factor; the operation owners of #193 for an element operation in `apply`; a morphism
  packet for a closed point in a morphism position; the selected intermediate object in `compose`.
  Close #14 with a comment that names the commit.
  **Files**: `tools/export_declared_ports.lean`, `tools/export_api.py`, `api/wire-examples.md`,
  `api/kernel-service.md`, `api/README.md`, `python/cas_interfaces.py`,
  `tests/contract/test_value_forms.py`, `tests/leaves/value_forms.py`,
  `tests/scenarios/value-forms-*.json`; generated `api/declared-ports.json`.
  **Check**: `uv run --frozen pytest tests/contract/test_value_forms.py`, then
  `git grep -n "leaf-chosen\|leaf's choice" api/` prints nothing.
  **Acceptance**: for each of the ten kinds, one accepted and one malformed frame pass through
  `cas-peer`, and the accepted frame is built by `cas_interfaces` from the generated layout.
  **Consumer**: kernel T028, kernel T185; the rows of the lean-cas-dsl-leaves category specs whose
  plans name contract T021 (column "Inputs before it"). **After**: T014; lean-categories
  `specs/001-catalogue-inputs-for-the-cas` T005 (#193), T013 (#191), T027 (#190) and T031 (#187),
  completed at the mathematical owner for each demanded form. Do not wait for all ten forms
  before releasing the first finite interface; all ten remain required for issue #14.
- [ ] T015 [US1] SDK category helpers (FR-016; D12). Complete `cas_interfaces.load_interfaces`
  with category, constructor, call and result access, and explicit dependent descriptors; write
  `tests/leaves/sets_category.py`, an implementation of `cat.sets` operations that builds every
  request and reply with these helpers and returns opaque scenario data.
  **Files**: `python/cas_interfaces.py`, `api/python-sdk.md`, `tests/contract/test_interfaces.py`,
  `tests/leaves/sets_category.py`, `tests/scenarios/sets-category.json`.
  **Check**: `uv run --frozen pytest tests/contract/test_interfaces.py` and the User Story 1
  command of the [quickstart](quickstart.md).
  **Acceptance**: a method request at a category inside a route carries the receiver, the residual
  descriptors and the method functor (FR-017); a map request carries both image endpoints
  (FR-018). **Consumer**: kernel T028, kernel T042, kernel T061, kernel T322, the kernel category
  tasks. **After**: T014 and the applicable subset of T021. Resolve calls using the actual structural expression, selected version and exact operation/input pair in its ports array; independent operations/inputForms projections are documentation/search aids only. Update the load-time SDK accordingly, including tests for wrong version and cross-pair rejection. Do not key expressions by reprStr or treat different versions as implementation priorities.
- [ ] T016 [US1] Author guidance (FR-021; D16). Index in `api/README.md` every document, generated
  file, SDK module and setup command that a leaf author needs; state in `README.md` and
  `AGENTS.md` the category implementation as the unit, registrations as ports, the leaf's control
  logic (kernel C22), permitted private reuse, and the absence of leaf mathematical, proof and
  acceptance authority; set the ownership row of `lean-cas-dsl-leaves` to depend on this contract.
  **Files**: `api/README.md`, `README.md`, `AGENTS.md`.
  **Check**: for each module of `python/` that a file of `tests/leaves/` imports and each file of
  `api/` that it reads, `grep` finds its link in `api/README.md`.
  **Acceptance**: a public-only author finds every needed file from `api/README.md`.
  **Consumer**: kernel T028, the kernel category tasks. **After**: T015.
- [ ] T017 [US1] Publish generated public language interface and help (FR-029; R10), including
  data-only and preferred-route interfaces. Reuse actual cas-dsl surface-language declarations
  when available, not a dependency on the archived command. Generate
  `api/language-interface.json` and `api/language-help.md` and link both from
  `api/kernel-service.md` and `api/README.md`. **Acceptance**: regenerate both files from the
  actual surface declarations; both describe the actual public interface, all four links
  resolve, and neither contains private paths or acceptance answers.
  **After**: T016 and actual surface interface.
- [ ] T018 [US1] Public-only run (SC-003). Run the category quickstart in a fresh checkout with no
  kernel source. **Check**: every applicable quickstart command passes with the released native
  binding and generated interface. **After**: T016 and the applicable initial forms of T021.
  Peer tests establish the protocol, not mathematical correctness.

## Phase 5: Releases

- [ ] T019 Freeze and publish the first actual typed contract (FR-022, SC-006). Use the compatible
  shared tuple and the real first Sets/Cardinals leaf with cas-dsl's initial direct checked Lean
  client. Execute every FR-022 acceptance case and all advertised common protocol tests. Generate
  the interface from the pinned actual declarations; tag and publish the tested revision and pin it
  in the consumer (FR-027). Recheck SC-007 on the release tuple if the image or lock changed
  since the last successful SC-007 run. **After**: T001–T016, T018, T022, the demanded initial forms of T021 and the real
  first category/client work (concurrent with cas-dsl T002–T004).
- [ ] T020 Complete the remaining demanded forms and publish compatible contract revisions as
  needed; run all required tests on the shared tuple, recheck SC-007 whenever the image or lock
  changes, and pin the tested published revision in each consuming cas-dsl revision (FR-027).
  **After**: T019 and each actual mathematical
  dependency of T021; complete T017 when the public DSL is available. No automatic patch release.

## Dependencies and consumers

T003–T013 implement the common advertised protocol, with the actual local dependencies in their
rows. T014–T016 supply the first generated interface and native binding. T021 is governed by its
actual typed domains, not an unconditional prerequisite for all earlier interfaces. T018 tests
public-only authorship. T019 is the joint contract/first category release, not a kernel-first
readiness gate. All historical consumer requirements remain due at the actual category versions
and cas-dsl mechanisms that use them.
