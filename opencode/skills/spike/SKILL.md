---
name: spike
description: "Use when running a throwaway experiment to validate an idea before building it."
license: MIT
metadata:
  version: 1.0.0
  hermes:
    tags:
    - spike
    - prototype
    - experiment
    - feasibility
    - throwaway
    - exploration
    - research
    - planning
    - mvp
    - proof-of-concept
    related_skills:
    - sketch
    - plan
---
# Spike

Use this skill when the user wants to **feel out an idea** before committing to a real
build — validating feasibility, comparing approaches, or surfacing unknowns that no
amount of research will answer.
Spikes are disposable by design.
Throw them away once they’ve paid their debt.

Load this when the user says things like “let me try this”, “I want to see if X works”,
“spike this out”, “before I commit to Y”, “quick prototype of Z”, “is this even
possible?”, or “compare A vs B”.

## When NOT to use this

- The answer is knowable from docs or reading code — just do research, don’t build

- The work is production path — use the [[plan/SKILL|plan]] skill instead

- The idea is already validated — jump straight to implementation

## If the user has the full GSD system installed

If `gsd-spike` shows up as a sibling skill (installed via
`npx get-shit-done-cc --hermes`), prefer **`gsd-spike`** when the user wants the full
GSD workflow: persistent `.planning/spikes/` state, MANIFEST tracking across sessions,
Given/When/Then verdict format, and commit patterns that integrate with the rest of GSD.
This skill is the lightweight standalone version for users who don’t have (or don’t
want) the full system.

## Core method

Regardless of scale, every spike follows this loop:

```
decompose  →  research  →  build  →  verdict
   ↑__________________________________________↓
                  iterate on findings
```

### 1. Decompose

Identify the unresolved feasibility questions that could change the
decision. A single question can be enough. Use Given/When/Then framing.
These examples illustrate questions only. Ground priorities in the real
journey and any numeric target in a cited measurement or requirement.

| # | Spike | Validates (Given/When/Then) | Risk |
| --- | --- | --- | --- |
| 001 | websocket-streaming | Given an open connection, when a reply streams, can the client display a partial reply before generation finishes? | Output may be buffered |
| 002a | existing-reader | Given a paper from the library, when the reader extracts a passage, does it preserve reading order? | Columns may interleave |
| 002b | alternative-reader | Given the same paper and passage, does the alternative preserve reading order? | Columns may interleave |

**Spike types:**

- **standard** — one approach answering one question

- **comparison** — same question, different approaches (shared number, letter suffix
  `a`/`b`/`c`)

**Good spike questions:** specific feasibility with observable output.
**Bad spike questions:** too broad, no observable output, or just “read the docs about
X”.

**Order by risk.** The spike most likely to kill the idea runs first.
No point prototyping the easy parts if the hard part doesn’t work.

Keep one decisive question intact when splitting it would lose the
interaction that matters.

### 2. Align (for multi-spike ideas)

Use the table to choose the first experiment that could change the
decision. Work within the authorized scope. For planning alone, use
existing evidence and describe any unresolved experiment in the plan.

### 3. Research (per spike, before building)

Spikes are not research-free — you research enough to pick the right approach, then you
build. Per spike:

1. **Brief it.** 2-3 sentences: what this spike is, why it matters, key risk.

2. **Surface competing approaches** if there’s real choice:

| Approach | Tool/Library | Pros | Cons | Status |
| --- | --- | --- | --- | --- |
| … | … | … | … | maintained / abandoned / beta |
3. **Pick one.** State why.
   If 2+ are credible, build quick variants within the spike.

4. **Skip research** for pure logic with no external dependencies.

Use Hermes tools for the research step:

- `web_search("python websocket streaming libraries 2025")` — find candidates

- `web_extract(urls=["https://websockets.readthedocs.io/..."])` — read the actual docs
  (returns markdown)

- `terminal("uv pip show websockets | grep Version")` — check what’s installed in the
  project’s venv

For libraries without docs pages, clone and read their `README.md` / `examples/` via
`read_file`. Context7 MCP (if the user has it configured) is also a good source —
`mcp_*_resolve-library-id` then `mcp_*_query-docs`.

### 4. Build

One directory per spike.
Keep it standalone.

```
spikes/
├── 001-websocket-streaming/
│   ├── README.md
│   └── main.py
├── 002a-existing-reader/
│   ├── README.md
│   └── parse.js
└── 002b-alternative-reader/
    ├── README.md
    └── parse.py
```

**Bias toward something the user can interact with.** Spikes fail when the only output
is a log line that says “it works.”
The user wants to *feel* the spike working.
Default choices, in order of preference:

1. A runnable CLI that takes input and prints observable output

2. A minimal HTML page that demonstrates the behavior

3. A small web server with one endpoint

4. A unit test that exercises the question with recognizable assertions

Start with the actual user's input. Try the closest case that could
disprove the claim. Follow surprises that change feasibility. Keep
unobserved edge cases out of scope unless the contract requires them.

**Avoid** unless the spike specifically requires it: complex package management, build
tools/bundlers, Docker, env files, config systems.
Keep configuration minimal and use the project's normal secret handling.

**Building one spike** — a typical tool sequence:

```
terminal("mkdir -p spikes/001-websocket-streaming")
write_file("spikes/001-websocket-streaming/README.md", "# 001: websocket-streaming\n\n...")
write_file("spikes/001-websocket-streaming/main.py", "...")
terminal("cd spikes/001-websocket-streaming && python3 main.py")
# Observe output, iterate.
```

For comparisons, share the same inputs and success criteria across
variants. Keep their outputs separate. When delegation is authorized,
check the resulting artifacts yourself before selecting an approach.

### 5. Verdict

Each spike’s `README.md` closes with:

```markdown
## Verdict: VALIDATED | PARTIAL | INVALIDATED

### What worked
- ...

### What didn't
- ...

### Surprises
- ...

### Recommendation for the real build
- ...
```

**VALIDATED** = the core question was answered yes, with evidence.
**PARTIAL** = it works under constraints X, Y, Z — document them.
**INVALIDATED** = doesn’t work, for this reason.
This is a successful spike.

## Comparison spikes

When two approaches answer the same question, inspect their outputs
against the same source material before choosing.

```markdown
## Reading order on the same passage

| Evidence | Existing reader (002a) | Alternative (002b) |
| --- | --- | --- |
| Input and expected order | <page and passage> | <same passage> |
| Extracted order | <output link> | <output link> |
| Additional dependencies | <observed> | <observed> |

Decision and supporting observation — <what settled the question or remains unknown>
```

### When speed decides the comparison

Write the decision and the claim the measurement could support. Inspect
the timer and counters. Does the timed region include the work through
the event the user cares about? For an export, read back the result,
check its contents and count failures separately. Timing a successful
enqueue answers a different question.

Compare realistic builds, inputs, concurrency and cache states. Alternate
the order across trials to expose warmup and machine load. Report the
spread and the conditions with the result. Profile separately to locate
the limiting resource. Check that implied throughput is possible given
the bytes moved and the measured resource capacity.

If a small operation improves, rerun the whole journey. If the end result
is indistinguishable or outputs differ, withhold the speed claim. Keep a
record of what the experiment ruled out so the next trial tests a
different cause.

## Frontier mode (picking what to spike next)

If spikes already exist and the user says “what should I spike next?”, walk the existing
directories and look for:

- **Integration risks** — two validated spikes that touch the same resource but were
  tested independently

- **Data handoffs** — spike A’s output was assumed compatible with spike B’s input;
  never proven

- **Gaps in the vision** — capabilities assumed but unproven

- **Alternative approaches** — different angles for PARTIAL or INVALIDATED spikes

Rank remaining candidates by the decision each would change. Ask for
a choice only where the user needs to resolve a tradeoff.

## Output

- Create `spikes/` (or `.planning/spikes/` if the user is using GSD conventions) in the
  repo root

- One dir per spike: `NNN-descriptive-name/`

- `README.md` per spike captures question, approach, results, verdict

- Carry the evidence and decision into the plan. Keep experimental code separate.

## Attribution

Adapted from the GSD (Get Shit Done) project’s `/gsd-spike` workflow — MIT © 2025 Lex
Christopherson ([gsd-build/get-shit-done](https://github.com/gsd-build/get-shit-done)).
The full GSD system offers persistent spike state, MANIFEST tracking, and integration
with a broader spec-driven development pipeline; install with
`npx get-shit-done-cc --hermes --global`.
