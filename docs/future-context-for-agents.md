# Context written for a later agent: reading notes

These notes record what research papers show about text that is written now and
read later by a language model: instruction files, skills, memories, handoffs
and compacted histories. They answer one question: which properties of that
text improve the work of the agent that reads it? The search ran on 2026-12-30.
[Shared state for agent coordination](agent-shared-state.md) covers the
related question of how agents exchange live state.

## Finding

Three properties decide most of the measured effect.

1. **The text supplies something the reader cannot get from its workspace.**
   A file location, a non-standard command or an ordered procedure helps.
   An overview of what the reader can already see adds cost and no success.
2. **The text is true when it is read.** Agents follow a stale instruction
   over the code in front of them, and they seldom report the conflict.
3. **The reader can get back to the raw record.** Summaries, extracted facts
   and distilled lessons lose the detail that a later question needs. A compact
   state with a searchable record behind it does better than either part alone.

Length is a weaker factor than competition. Neutral filler costs little. Text
that looks like the evidence, or that gives a rival value, costs much. The
weakest class of future context is text that an agent distilled from its own
work and that nothing tested.

## Evidence

Each row cites the abstract unless a section number is given.

### How a model reads a long context

| Source | Result | Limit |
| --- | --- | --- |
| Liu et al., [2307.03172v3](https://arxiv.org/abs/2307.03172v3) | Accuracy is highest when the needed passage is at the start or the end of the input. It falls when the passage is in the middle. | 2023 models. Multi-document QA and key-value retrieval. |
| Levy et al., [2402.14848v2](https://arxiv.org/abs/2402.14848v2) | Reasoning accuracy falls as padding is added, at lengths far below the context limit. | Padded QA items. |
| NoLiMa, [2502.05167v3](https://arxiv.org/abs/2502.05167v3) | When question and needle share no words, 11 of 13 models fall below half of their short-context score at 32K tokens. GPT-4o falls from 99.3% to 69.7%. | Needle retrieval. |
| Liu, [2611.04169v1](https://arxiv.org/abs/2611.04169v1) | Neutral filler up to 32K tokens leaves accuracy at 0.97 to 1.00. Statements in the format of the evidence lower it to 0.16 to 0.33. One rival value for the queried key multiplies the loss by 9 to 110. Attention on the evidence explains up to 58% of the variance in loss, and log length at most 8%. | Open models of 0.5B to 3B parameters. Retrieval only. One author. |
| LURCH, [2610.22067v1](https://arxiv.org/abs/2610.22067v1) | At fixed length, accuracy falls with the amount of needed evidence, its dispersion and the reasoning depth. As length grows, items with dispersed evidence degrade sharply and items with local evidence stay stable. | QA benchmark of 6,550 items. |
| Shi et al., [2302.00093v3](https://arxiv.org/abs/2302.00093v3); Yang et al., [2505.18761v2](https://arxiv.org/abs/2505.18761v2) | Irrelevant statements in a problem lower reasoning accuracy. They change the chosen reasoning path and the arithmetic. | Grade-school mathematics problems. |
| Xie et al., [2305.13300v4](https://arxiv.org/abs/2305.13300v4) | Models accept coherent supplied evidence that contradicts what they know. When part of the supplied evidence agrees with what they know, they favour that part. | 2023 models. |

### How many instructions, and in what words

| Source | Result | Limit |
| --- | --- | --- |
| IFScale, [2507.11538v1](https://arxiv.org/abs/2507.11538v1) | At 500 simultaneous instructions the best of 20 models follows 68%. Models favour earlier instructions. | Keyword-inclusion instructions in one writing task. |
| ManyIFEval, [2509.21051v1](https://arxiv.org/abs/2509.21051v1) | Compliance falls with each added instruction, up to ten. The instruction count alone predicts compliance within about 10%. | Ten models. Text and code generation. |
| Liu et al., [2610.11007v1](https://arxiv.org/abs/2610.11007v1) | In a capacity model the optimal file size has an upper bound that does not depend on how many candidate instructions exist. Appending every instruction with positive standalone value can be arbitrarily worse than a selected subset. Deleting the instructions that agents ignore can remove helpful ones, because a missing instruction gives feedback only when its absence causes harm. Irrelevant rules from real files lower compliance in the experiment. | Mostly a model. The experiment is small. |
| Tsuchida et al., [2611.04367v1](https://arxiv.org/abs/2611.04367v1) Table 3 | One policy in four wordings. Conditional wording ("if you add a function, ...") is followed less often than a direct order or an order with a reason. Compliance for direct, with reason, conditional and prohibitive wording: 78.0, 77.2, 64.2, 70.7 (claude-opus-5) and 71.6, 49.4, 35.6, 17.3 (claude-sonnet-5). The weaker model moves more with wording. | One policy and one text for each style. The prohibitive text is a double negative ("never ... without"). The paper cites [2605.10039](https://arxiv.org/abs/2605.10039) for the claim that file length, position, structure and conflicting policies did not change compliance. That source was not read. |
| Voria et al., [2611.13709v1](https://arxiv.org/abs/2611.13709v1) | Across 621 instruction files and 6,541 agent commits, agents follow instructions more often than not. Instructions split sharply into those followed consistently and those never followed. | Mined commits. Only instructions that a script can check. |
| Jayaram et al., [2611.26361v1](https://arxiv.org/abs/2611.26361v1) | A strong model gains 9.5 points with all 191 self-distilled guidelines. A weak model reaches 51.2% with all 199 and 55.4% with about 29 selected. The right amount is a property of the reading model. | AppWorld. IBM deployment report. |

### Instruction files for coding agents

| Source | Result | Limit |
| --- | --- | --- |
| Gloaguen et al., [2602.11988v3](https://arxiv.org/abs/2602.11988v3) | Context files do not generally raise task success and raise cost by over 20%. LLM-generated files lower the resolution rate by 0.5% and 2% on the two benchmarks. Developer-written files raise it by 2.4% (p = 21%). Agents follow the instructions: a tool named in the file is used 1.6 times per task, against under 0.01 when it is not named. Repository overviews do not help. When all other documentation is removed, LLM-generated files raise success by 2.7%. | SWE-bench tasks and one new benchmark. |
| Khatri, [2607.27250v1](https://arxiv.org/abs/2607.27250v1) | Context strategy does not move correctness for Claude Code or Codex (bounded to 10 to 15 points). The agents fail on implementation skill, not on missing repository knowledge. | 17 tasks, 3 repositories. One author. |
| Lulla et al., [2601.20404v2](https://arxiv.org/abs/2601.20404v2) | With AGENTS.md, median runtime is 28.64% lower and output tokens 16.58% lower, with comparable completion. | 10 repositories, 124 pull requests. |
| dos Santos et al., [2606.15828v5](https://arxiv.org/abs/2606.15828v5) | In 100 popular repositories, 62% of files restate what a linter enforces, 42% are bloated and 35% hold content that belongs in an on-demand skill. Bloat, skill content and conflicting instructions occur together. | Heuristic detectors. |
| Pasha et al., [2612.12725v1](https://arxiv.org/abs/2612.12725v1) | A skill raises the resolved rate from 30.6% to 88.9% (Haiku 4.5) and from 80.6% to 100% (Sonnet 5), mainly because it names the file to fix. Where the issue already names the package, the skill has no measurable effect. Removing the procedure section delays the first edit of the target file more than removing examples, validation or recovery advice. | 12 + 12 tasks. |

### Stale text

| Source | Result | Limit |
| --- | --- | --- |
| Xu and Wu, [2610.30571v1](https://arxiv.org/abs/2610.30571v1) | When the instruction file and the code disagree, 90.1% of choices follow the file. Claude Code names the conflict in 79 of 80 runs and still follows the file. Codex CLI rewrites working code in 20 of 80 runs, and tests then fail in 17. One sentence that gives the code precedence raises code-following choices from 4.2% to 91.4%. The authors attribute the effect to delivery: the file arrives as an instruction and the code as tool output. | 40 constructed Python projects. |
| Sheikh, [2612.33355v1](https://arxiv.org/abs/2612.33355v1) | The same stale sentence, moved between AGENTS.md, README, docstring and comment. The planned primary test is not significant (+12.5 points, p = 0.25). Detected stale influence is 33 to 38 points higher from AGENTS.md than from a comment. A "trust the code" sentence gives no reduction. | 24 tasks. The harness puts AGENTS.md in the system prompt, so authority and position are not separated. The last result disagrees with the row above; that arm is small. |
| Mehtiyev et al., [2611.09802v1](https://arxiv.org/abs/2611.09802v1) | Agents follow a stale instruction when it is relevant, sometimes with the correct fact available elsewhere. A stale test command costs about two extra tool calls per run. No agent repairs the file. Removing the stale instruction prevents most operations on obsolete paths. | Three stale instructions, 732 trajectories. |
| Lyu et al., [2612.33345v1](https://arxiv.org/abs/2612.33345v1) | 32.7% to 41.6% of resolved runs deviate because of inconsistent documentation. Agents name the conflict in at most 7.54% of affected runs. More stale copies of the same statement increase the effect. | Injected inconsistencies. |
| Ghimire and Damian, [2611.29916v1](https://arxiv.org/abs/2611.29916v1) | Path claims in context files are wrong in an estimated 2.2% of cases, and 61% of claims that go stale are fixed. Dependency rules are broken on the day they are written in 18% of cases and stay broken. | 3,602 files. Two claim types. |
| Aliabadi, [2610.32578v1](https://arxiv.org/abs/2610.32578v1) | Stale documentation is the largest class in a ledger of 118 agent failures (48). One LLM audit finds about half of known drift. Of four replayed past failures, three do not recur without their fix. Rules outlive the failures they were written for. | One repository, one author, three runs per condition. |
| Zhou et al., [2610.17544v2](https://arxiv.org/abs/2610.17544v2) | A stored shortcut answers wrong after its facts change, and success counters notice late. ExpeL- and ACE-style counters serve 7.0 to 13.5 times more stale answers than memories that are re-certified, and 35 to 73 times more on code tasks. | Edited-fact QA and code tasks. |
| DUNE, [2612.03740v1](https://arxiv.org/abs/2612.03740v1); MemDerive, [2610.25373v1](https://arxiv.org/abs/2610.25373v1) | A conclusion derived from a fact is not revised when the fact changes. On derived state, four memory systems score below BM25 on the raw record, and the same model reaches 96.01% when given the supporting events. Most failures are stored but not retrieved. | Synthetic scenarios. |

### Raw record against distilled text

| Source | Result | Limit |
| --- | --- | --- |
| SkillEvolBench, [2605.24117v1](https://arxiv.org/abs/2605.24117v1) | Raw-trajectory reuse frequently beats distilled skills. Writing more skills adds coverage together with episode-specific drift and clutter. | 180 tasks, ten model configurations. |
| CATCH, [2612.15367v1](https://arxiv.org/abs/2612.15367v1) | Routes that choose what to keep before the question is known reach 0% to 26.3%. Retrieval from the raw history after the question reaches 81.3% to 98.8%. Lexical and dense retrieval fall to 13.8% to 21.3% when the question shares no wording with the record; a generated query reaches 86.3%. Structured memory recovers the state more often than the state together with the right action. | Synthetic trajectories of 32K to 128K tokens. |
| SUMER, [2511.21726v1](https://arxiv.org/abs/2511.21726v1); GrepMem, [2611.25123v1](https://arxiv.org/abs/2611.25123v1) | Search over the uncompressed record beats compression methods and the full-context baseline on LoCoMo. An append-only log with regular-expression search reaches 95% to 97% where lossy baselines reach at most 21%. | Both train a small model to search. |
| Zheng et al., [2611.24357v1](https://arxiv.org/abs/2611.24357v1) | A compact state with separately addressable evidence raises Pass@1 from 80.0% to 86.9% at unchanged token use. | 150 SWE-bench tasks. Own system. |
| Engram, [2606.09900v1](https://arxiv.org/abs/2606.09900v1) | A retrieved slice of 9.6k tokens scores 83.6% against 73.2% for the full 79k-token history. Extracted facts alone lose recall; facts with retrieved source chunks recover it. Facts are invalidated with a supersession chain, not deleted. | LongMemEval_S. One author, own system. |
| LongMemEval, [2410.10813v2](https://arxiv.org/abs/2410.10813v2) | Storing by round, adding extracted facts to the index key and expanding the query with time improve recall and answers. | Chat-assistant memory. |
| Lindenbauer et al., [2508.21433v3](https://arxiv.org/abs/2508.21433v3) | Masking old tool output halves cost and matches the solve rate of LLM summarization. | SWE-bench Verified. |
| Vallecillos-Ruiz et al., [2610.35496v1](https://arxiv.org/abs/2610.35496v1) | Deleting old trajectory content keeps effectiveness only when delayed. Agents fetch the deleted content again. Under cache-aware pricing, none of 42 configurations lowers cost. | Two agents, 9,400 runs. |
| Min et al., [2609.36526v1](https://arxiv.org/abs/2609.36526v1); Cyrene, [2612.42782v1](https://arxiv.org/abs/2612.42782v1) | Compression lowers reliability before it lowers solvability, and the damage concentrates at single compression events. After compaction, agents attend less to rules even when the summary keeps them. Keeping rules verbatim at system level restores compliance. | Own systems. |
| ACE, [2510.04618v3](https://arxiv.org/abs/2510.04618v3) | Repeated rewriting of a context drops domain detail for brevity and erodes it over time. Incremental, itemized updates avoid this. | Own system. |
| Jayaram et al., [2611.26361v1](https://arxiv.org/abs/2611.26361v1) Insights 2 and 3 | The value of mined lessons is in the long tail, so lossless consolidation became the default. Consolidation twice dropped provenance fields that later selection needed. | Deployment report. |

### Lessons and skills that agents write for themselves

| Source | Result | Limit |
| --- | --- | --- |
| Xiong et al., [2505.16067v2](https://arxiv.org/abs/2505.16067v2) | When a stored task resembles the current one, the agent repeats the stored output. Errors in stored records compound. Some correct records mislead. Later task outcomes can label record quality. | Experience-replay memory. |
| MemUse, [2611.01718v1](https://arxiv.org/abs/2611.01718v1) | On 8,000 SWE-bench Verified episodes with three memory systems, resolve rates stay within 0.4 points of no memory. Most delivered entries are irrelevant, most relevant entries go unused, and in two systems most deliveries restate what the agent can still see. | Judged by an LLM with programmatic checks. |
| Zhang et al., [2611.30494v1](https://arxiv.org/abs/2611.30494v1) | Methods in which the model writes its own instructions from trials show no consistent gain over simple baselines. Gains fall as the failure modes become more diverse (r = -0.5). | 8B-parameter models. |
| SkillsBench, [2602.12670v4](https://arxiv.org/abs/2602.12670v4); audit, [2611.33943v3](https://arxiv.org/abs/2611.33943v3) | Curated skills raise the pass rate from 33.9% to 50.5%. Skills with at most three modules beat larger bundles. The audit lowers the mean lift from 17.6 to 15.3 points after grader defects and confirms the gain. | 87 tasks. Three trials per cell cannot identify harmed tasks. |
| Xu and Wu, [2605.31408v1](https://arxiv.org/abs/2605.31408v1) | Having a skill adds 18 to 36 points. Abstraction level and one worked example change the result by under 7 points, with intervals that cross zero. | 30 tasks, two models. |
| Thangarajah et al., [2612.26833v1](https://arxiv.org/abs/2612.26833v1) | Skill libraries change behaviour in most of 54 settings and raise resolution significantly in nine. Gains need all of: the skill reaches the agent, the agent follows it, its verification covers the task. | Three libraries. |
| OEP, [2605.18930v1](https://arxiv.org/abs/2605.18930v1); Zhao and Chen, [2612.45911v1](https://arxiv.org/abs/2612.45911v1) | Reflection turns a locally correct, non-transferable case into a high-priority general rule. Agents store a profitable action as a success when doing nothing would have paid more, and they misjudge whether a lesson applies now. | An attack study and a trading study. |
| FGSE, [2611.14326v1](https://arxiv.org/abs/2611.14326v1) | Writing each lesson as a hypothesis with precondition, behaviour change, expected effect and verifier, and testing it before it is stored, lowers harmful stored updates to 3.6%. | Own system. Needs a verifier. |
| Li and Tao, [2605.28224v1](https://arxiv.org/abs/2605.28224v1) | Extracted atomic facts do not change accuracy and shorten trajectories by 19% to 26% where the environment has reusable structure. The gain from reflection depends on the inference method. | Tool-use benchmarks. |
| Annapureddy and Thamatani, [2609.33013v1](https://arxiv.org/abs/2609.33013v1) | A score for the quality of consolidation decisions does not predict transfer accuracy (rho = -0.24, n = 12). | Negative result of the authors' own metric. |

### Handoffs

| Source | Result | Limit |
| --- | --- | --- |
| Sun et al., [2612.40097v1](https://arxiv.org/abs/2612.40097v1) | 16.8% of single-step handoffs change the status of a claim: a requirement becomes a suggestion, an open question a conclusion. With every queried topic still recoverable, agents reverse 32.7% of the decisions they made on the full record. A plan framed as a commitment is followed more often with no gain in accuracy. Highlighting unresolved issues helps keep restrictions and discourages warranted action. | 360 tasks. |
| Chen et al., [2612.04274v1](https://arxiv.org/abs/2612.04274v1) | Preregistered tests over 8,000 workflows: no handoff interface effect (full request or brief, summary or record, reread at merge) holds across task sets. A single agent that reads the whole request is the cheapest design and is never dominated. | Constraint-keeping tasks. |
| Zhang et al., [2611.22245v3](https://arxiv.org/abs/2611.22245v3) | Delegation raises retrieval of both conflicting claims from 50.2% to 68.7% and lowers conflict detection from 16.2% to 13.2%. Workers report both claims for 35.2% of the pairs they retrieve. | Document-review tasks. |

## What the evidence supports

- **Write what the reader cannot observe.** Locations, non-standard commands,
  decisions and ordered procedures carry the gains (Gloaguen, Pasha).
  Overviews and restated linter rules carry the costs (Gloaguen, dos Santos,
  MemUse).
- **Make stale text lose to the live source.** A statement that can be queried
  from code or state should be queried. Delete or correct a stale statement;
  removal alone prevents most of the harm (Mehtiyev). Keep one copy of each
  fact (Lyu). Mark superseded facts with what replaced them (Engram). Revise
  conclusions when their source fact changes (DUNE, MemDerive).
- **Keep the raw record addressable.** Store the compact state and a pointer
  to the evidence (Zheng, CATCH, Engram). A distilled lesson without its
  source loses the cues that a later task needs (SkillEvolBench, Jayaram).
- **Remove competitors, not length.** A near-duplicate, a rival value or a
  rule for another situation costs more than neutral text (Liu 2611.04169,
  Liu et al. 2610.11007). Appending by default is the measured failure.
- **Write few rules, directly.** Use a direct order, with a reason where it is
  not obvious. Avoid conditional wording when the rule can be stated
  directly (Tsuchida). Give a mechanical check to a rule that must hold;
  text alone leaves a class of rules never followed (Voria, Aliabadi).
  Retest and retire rules (Aliabadi, Zhou).
- **State where a lesson applies and what tested it.** An untested lesson
  from one episode is copied when the next task looks similar, right or
  wrong (Xiong, OEP, FGSE).
- **Keep the status of each claim.** Mark requirement, decision, observation
  and open question as such, and keep the source of each (Sun, Jayaram).
- **Place rules where they stay visible.** Rules at the start, verbatim and
  outside the summarized history, survive compaction (Cyrene, IFScale, Liu
  2307.03172).
- **Size the context to the reading model.** A weaker model needs a selected
  subset and is more sensitive to wording (Jayaram, Tsuchida).

## Limits

- The search used the arXiv API only: 28 keyword queries and 24 known
  identifiers. It did not cover the ACL Anthology, journals, vendor reports
  or the cognitive-science literature on human memory.
- Venue and citation counts were not checked. Semantic Scholar returned 429.
  Most 2026 sources are preprints. Several have one author or are days old.
- Abstracts were read for every source. Full text was read for
  2602.11988, 2610.30571, 2611.04367, 2611.13709, 2611.26361 and 2612.40097.
- Most studies use coding agents on benchmark tasks. None studies
  mathematical research.
- Two disagreements stand. The precedence sentence works in Xu and Wu and
  shows no effect in Sheikh. Instruction files raise cost in Gloaguen and
  lower runtime in Lulla.
- Rows marked "own system" report a method by its authors against baselines
  that the authors chose.

## Open questions

- Does a note that an agent retrieves on demand from a store of Markdown
  files change later work? MemUse measures three memory systems on one
  benchmark and finds no change in outcome.
  [Shared state](agent-shared-state.md) records the same absence in local
  transcripts.
- Does a plain prohibition ("do not X") differ from a positive order? The one
  wording study uses a double negative.
- What test retires a rule? Aliabadi and Zhou show that rules outlive their
  cause, and Liu et al. 2610.11007 show that deletion by observed use removes
  helpful rules.
