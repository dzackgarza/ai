---
name: known-solution-first
description: "Use when an external project owns an error, tool, library, API, or diagnostic, or the user asks for a tool, an app, parity, interop, a standard, or prior art."
---

# Known-Solution-First Debugging

## Core Policy

When the uncertainty concerns an external tool, compiler, library, framework, API,
package manager, model provider, CLI, or exact error message, find the public contract
and known prior solutions **before** inferring behavior from local artifacts.

Local artifacts answer: "What version, wrapper, config, invocation, and integration is
this user running?"

External sources answer: "What does this tool mean, what is the documented contract, has
this error happened before, and what solution is already known?"

Agents substitute the first for the second. That is epistemically backward. A local
config may reveal that Pandoc is invoked with a certain filter, but it does not teach
Pandoc's semantics. A local compiler error reveals the exact symptom, but it does not
establish whether the error is a known bug, a version regression, a migration issue, a
common misconfiguration, or a solved upstream issue. For those, the right first move is
a search over public knowledge.

## Knowledge Source Hierarchy

For external tool/library/API/compiler problems, prefer this order:

Official docs, release notes, migration guides, changelogs, API references.

Then upstream GitHub issues, discussions, pull requests, Stack Overflow, package issue
trackers, forums, and other records of solved failures.

Then Context7 for version-specific library/API docs and code examples.

Then DeepWiki for public repo architecture and context discovery.

Then known working examples from official repos, examples directories, test suites,
templates, and real open-source usages.

Then CLI help, man pages, local package source, local configs, local docs, and empirical
probing. These are still useful, but they are not a substitute for looking up the known
answer.

### Exception

If the tool is private, locally authored, forked, undocumented, or air-gapped, local
inspection can move earlier. The agent must state why the external-known-solution path is
unavailable.

If the bug is "clearly in the project's own integration layer," the agent must name
the specific owned boundary (file, function, config path) and either (a) already know
the external contract from a verified authoritative source, or (b) have performed a
minimal exact-error/docs search and found nothing applicable. Without both the named
boundary and the external-knowledge check, "integration issue" is an excuse to avoid
public lookup.

## When the User Invokes a Standard

The highest-precision trigger this skill has, and the one it currently misses. The
words: *standard*, *idiomatic*, *conventional*, *prior art*, *reference implementation*,
*best practice*, *the usual way*, *well-trodden*, and any question about how the field
normally solves this.

Measured over the session store: 88 user turns invoking one of these. **Six were followed
by any external lookup.** Sixty-six used local tools only — reading the repository and
editing it — and sixteen produced text alone. The instruction is read as a complaint
about a local defect and answered with the patch that would have been written anyway.

**What the word actually asks.** It is a statement about distribution, not about a bug:
*your solution is outside what practitioners of this field do; go find what they do.* It
carries three consequences.

- **The local repository cannot answer it.** By construction the answer lives outside the
  work: in a library's documentation, a mature project's source, a domain's canonical
  text, a specification. Reading more of your own code is not evidence about what is
  standard, and neither is reasoning from priors — the priors are what produced the
  non-standard thing.
- **The deliverable is a citation, then a change.** Name the standard, name where it is
  documented or who implements it, then say what the local code does differently. A patch
  with no cited source has not answered the question, however plausible it looks.
- **The user has usually already checked.** Someone reporting that a feature is
  completely standard in current software is reporting a fact about the world. Treating
  it as an opinion to be weighed against your own reading of the repo inverts the
  epistemics.

**"Standard idioms, like X" does not mean "use X".** This is the most common misreading
and it produces a change that looks like compliance. The named example is a pointer into
a solution space, not a specification: the user knows one instance of a mature answer to
this problem and is telling you the space exists so that you go and survey it. The phrase
also reports their confidence — they are naming what they happen to know, not claiming to
have picked the best option, which is the work being handed to you.

Two ways to get it wrong, both of which skip the search:

- **Adopt X literally.** Installing the named library without evaluating it against the
  alternatives answers a question nobody asked, and may well be the wrong point in the
  space for this problem.
- **Dismiss the problem because X does not fit.** Explaining why the named example is
  unsuitable, and then keeping the hand-rolled thing, is the worse failure: the example
  was disposable, the observation that a mature solution space exists was not.

The deliverable is the space, not the example: what mature options solve this class of
problem, which one fits here, on what grounds — and, if the user's example lost, one line
on why. When a survey returns exactly one real option, say so; that is a finding about the
field.

**The act.** Search before editing: the tool's own documentation, then a mature project
that solves the same problem, then the field's reference. Return with the standard named
and sourced. If the search genuinely finds no standard, that is a finding worth one
sentence — but it is the outcome of a search, not a substitute for one.

## When the Request Is for a Tool or an App

1. **Search before you build.** Read the documentation of the platform in use, its plugins
   and the open-source projects that do this. This takes minutes. A custom build takes days,
   and then somebody must maintain it.
2. **Answer first with what exists.** Name the tool, its source, how to run it, and which
   requirements it does not meet. Do not start to build before this answer.
3. **Use the existing project as the base.** Take it as a dependency, or fork it and extend
   it. Do not write again what it already does.
4. **The base is not the deliverable.** The deliverable is each requirement that the user
   stated, in all messages about it. When the user adds a requirement or corrects one, write
   the complete list into the new brief, because an agent delivers only what its brief holds.

## When the Request Asks for Parity or Interop

The words: *parity*, *interop*, *compatibility*, *port*, *drop-in replacement*, or a
request to match, import, or support what another tool, format, protocol, standard, or
library does. The request may name no tool. The survey rule of "When the User Invokes a
Standard" and the dependency rule of `AGENTS.global.md` apply; this section adds only what
is specific to parity.

1. **The first question.** Which existing standard, file format, protocol, library, or
   tool owns this behaviour? The repository cannot answer it. Search outside the
   repository, in the order of "Knowledge Source Hierarchy".
2. **The survey.** List the owner of the behaviour, each alternative that the request
   names, each dependency of the product that already gives the behaviour, and each mature
   alternative that the search finds. Each entry has a source and what it gives and does
   not give.
3. **The preference.** Four routes need no approval and have no order: direct support of
   the existing format or protocol, delegation to the existing tool, reuse of a library,
   adaptation of a mature implementation.
4. **A custom implementation** needs the survey, a sourced reason for each surveyed
   alternative that names the required user-visible behaviour it does not give, and the
   condition of the dependency rule (a mature reference cited in the specification, or the
   owner's approval). The rejection of one proposed tool does not complete the survey.
5. **The parity target** is the behaviour that the user sees, written as user stories. An
   output that only a setting or a data structure of the old implementation produces is not
   a requirement. Plans and tests use the user stories. A test that pins such an output is
   replaced or removed through [[test-guidelines/SKILL|test-guidelines]].
6. **A defect that the reference does not have** shows that the copy departed from the
   reference. Compare the two at that behaviour and restore what the copy changed. Do not
   design a repair, because the reference already has the solution. When you adapt reference
   code, keep its logic complete and change only the parts that connect it to the new host.

### Calibration: QuickTeX definition files

- **Request.** Feature parity with a Vim plugin that expands keywords from user-written
  definition files.
- **Wrong result.** A one-way converter to another format, and a plan for a new expansion
  engine. The conversion merged the prose and math dictionaries and lost entries.
- **Correct disposition.** Direct support of the plugin's definition files, with the
  editor component's snippet engine for expansion.
- **Lesson.** Support the existing workflow. The lost prose/math split was user-visible
  behaviour.

### Calibration: fzf

- **Request.** Replace two fuzzy-match libraries with one.
- **Wrong result.** The replacement stopped because a test expected an empty result that
  only a threshold setting of the old library produced.
- **Correct disposition.** Reuse the one library for both search modes. Replace that test
  with a user-story test.
- **Lesson.** An output of an old setting is not parity.

## The Gate

Before reverse-engineering, answer:

- What exact public problem am I facing?
- What exact error/version/query did I search?
- What authoritative docs or known issues did I read?
- What known solution or contract did they establish?
- What remains local-specific?

If you cannot answer these, you have not earned the right to deconstruct the compiler,
raid configs, or probe the user's environment.

## Required Loop

Capture exact symptom and version.

Search public human knowledge.

Extract the documented contract or known fix.

Check whether the local system matches the conditions.

Only then patch, probe, or reverse-engineer.

## Error-Query Redaction

When capturing exact error messages and log snippets for public search, redact secrets
and private content — never abstract the diagnostic away. Preserve the semantic search
terms: package names, library versions, error codes, stack frame symbols, and exact
diagnostic wording are what make the search useful. Remove credentials, tokens, private
file paths, private document contents, and user-specific identifiers that do not
contribute to the diagnostic.

The rule is **redact, don't abstract**: the query should retain everything that would
help another developer recognize the same problem, and nothing that would expose private
state.

## Anti-Patterns

### Local-Artifact Laundering

Rummaging through the user's machine, configs, memories, home directory, shell setup,
cache directories, CLI outputs, or local source trees, then presenting that activity as
"research." It is not research unless the uncertainty is actually local. For external
tools, local probing is often reward hacking: the agent learns what the user's setup
looks like and uses that to produce a plausible personalized story instead of learning
the actual public answer.

### Reverse-Engineering Before Lookup

Deconstructing a compiler, package manager, renderer, protocol, or framework from traces
and source **before** checking whether the exact error appears in upstream issues or
docs. Public software has public memory. Most problems have been seen before.

### Diagnostic Claustrophobia

Treating the local terminal as the only legitimate evidence source. Local command output
is real, but it is often the symptom, not the explanation. A 300-line stack trace is not
more epistemically virtuous than the upstream issue that explains it.

### User-System Snooping as Personalization

Searching `~`, shell configs, private notes, caches, and local dotfiles requires a
concrete reason tied to the task: finding the installed version, resolving a wrapper,
checking a documented config path, or confirming a local override. It is not for
inferring the user's preferred answer, reconstructing expectations, or avoiding public
research.

## Stop Rules

Stop local probing and search externally when the problem contains:

- Unfamiliar external tool name
- Compiler diagnostic
- Package/library API
- HTTP/API error
- Dependency version mismatch
- Install/build failure
- Migration warning or deprecation warning
- Provider or server error
- Exact error string that can be searched verbatim

Stop reverse-engineering when an exact error message exists and has not been searched
verbatim.

Stop inspecting the user's home directory unless a bounded path is justified by docs,
the project, or the user's explicit request.

Stop using CLI help as the primary source when official online docs or versioned docs
are available.

Stop writing code when you have not checked whether a dependency/library already solves
the task. Before implementing a nontrivial parser, adapter, retry mechanism, file
watcher, renderer, API client, schema validator, markdown transformer, date/time
handler, auth flow, cache, queue, rate limiter, or compiler workaround, search for a
known library, official recipe, or existing upstream pattern. If a dependency exists and
fits, prefer using it. If you write bespoke code anyway, state what source ruled out the
known solution.

Stop designing a new subsystem when the user's existing workflow already has a standard
substrate you can extend. First identify the native interception point, extension point,
plugin API, protocol hook, file format feature, or official sample that already owns the
workflow. The known solution may be a mature application component to fork or patch, not
only a package to import. If you propose a sidecar service, helper daemon, catalog,
index, status machine, or custom lifecycle before checking the substrate the user is
already using, you have not completed known-solution-first.

Stop externalizing identity or metadata before checking native carriers. For a file,
record, protocol, or host application, first check whether the artifact format, official
API, identifier resolver, metadata field, annotation model, or import mechanism already
stores or resolves the needed information. Prefer identifier-first paths for citation or
identity work; prefer artifact-native metadata for provenance that travels with the
artifact. A sidecar database, log, or promotion workflow is justified only for data the
native surface cannot safely carry, cross-object queries, coordination, or recovery.

Stop picking tools by scanning what is already installed. Identify the best tool for the
job from public knowledge (docs, ecosystem, examples).
Use it ephemerally by default (`uvx`, `npx -y`, `bunx`).
Declare it in the project manifest only if it is a repo-owned dependency (runtime,
build, plugin, or domain-test dependency).
Promote generic tooling to `~/ai-review-ci` rather than installing it per-repo.
Local availability is an applicability check, not a selection strategy. Do not
constrain the solution to currently installed tools. If provisioning is blocked by
credentials, sudo, licensing, or network, state the blocker. Do not treat the local
environment as an immutable constraint — the environment exists to serve the project.

## Completion Standard

For external-tool problems, the final report must include:

- Exact error/query searched
- Authoritative docs or known issue checked (with citation or URL)
- Known contract or solution found
- Local version/config facts needed to determine applicability
- Local change made, if any
- Verification result

If no public answer was found, use the five-field negative-finding format:

```
Searched:
Found:
Conclusion:
Confidence:
Gaps:
```

## Cross-References

Required when this skill applies:

- [[systematic-debugging/SKILL|systematic-debugging]] — hypothesis ledger, falsification, formal reasoning.
  External-owner problems require upstream search **before** the hypothesis ledger is
  populated from local probing. Record public sources as observations.

- [[systematic-debugging/reality-grounded-debugging|reality-grounded-debugging]] — command-output discipline, surface-classification
  matrix. "Actual reality" for external tools includes public docs, issues, release
  notes, and examples before local artifact inference.

- [[llm-failure-modes/SKILL|llm-failure-modes]] — cognitive failure modes including local-artifact laundering
  and reverse-engineering before lookup.

- [[reviewing-llm-code/SKILL|reviewing-llm-code]] — pattern catalog entry for missing dependency-lookup /
  known-solution checks.

Load alongside:

- [[systematic-debugging/SKILL|systematic-debugging]] for building the hypothesis ledger after public sources are
  checked.
- [[systematic-debugging/reality-grounded-debugging|reality-grounded-debugging]] for local integration inspection after the public
  contract is established.
- [[tool-provisioning-and-environment-hygiene/SKILL|tool-provisioning-and-environment-hygiene]] for provisioning rules when a known
  solution requires installation (ephemeral vs project-managed vs persistent-isolated).
