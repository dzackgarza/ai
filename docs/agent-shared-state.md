# Shared state for agent coordination: reading notes

These notes record what 2026 papers show about how agents share information:
direct messages, central stores, files and memory systems. They answer one
question: do agents communicate better through a central database than through
memories? They bear on [#121](https://github.com/dzackgarza/ai/issues/121),
[#138](https://github.com/dzackgarza/ai/issues/138) and
[control-plane#29](https://github.com/dzackgarza/control-plane/issues/29).

## Finding

Yes. A central store that all agents write to and query is better than separate
memories or direct messages. ScaleMAS gives the closest test: the same agents
and the same store, but each agent reads only its own records. Scores fall on
all four benchmarks. Three properties carry the gain: every agent sees current
claims and results, each read is a bounded query, and writes are validated. A
relational database supplies all three with standard parts.

## Evidence

| Source | Result | Limit |
| --- | --- | --- |
| ScaleMAS, [2610.16120v1](https://arxiv.org/html/2610.16120v1) §3.5, Table 2 | A shared searchable message store beats debate, coordinator and blackboard baselines. When each agent can read only its own messages, scores fall: 55.1 to 46.8 (BrowseComp-Plus), 80.0 to 71.6 (SWE-bench Verified). | Four Qwen3.5-9B agents in this ablation. Search ranks by BM25 and citation weight. |
| PatchBoard, [2605.29313v2](https://arxiv.org/html/2605.29313v2) §5 | Schema-checked, transactional writes to shared state: 84.6% success on ALFWorld. LangGraph 30.8%, Flock 61.6%. Plain and structured blackboards also score lower. | 43% of injected false claims still pass, because they fit the schema. |
| DeLM, [2606.10662](https://arxiv.org/html/2606.10662) §3.5 | Direct messages in place of shared context: speedup falls from 1.54× to 1.09×, accuracy by 3.0 points (GPT-6-Astra). Hidden peer status causes the largest slowdown. | Two agents, one benchmark. |
| When Agents Coordinate, [2608.16801](https://arxiv.org/abs/2608.16801) | Mandatory shared files cut output tokens by about 42% at eight agents. | Message-heavy work only. Files add cost where they already carry the coordination. |
| Decentralized Agent Swarms, [2612.31265v1](https://arxiv.org/html/2612.31265v1) §3.3, §6 | Pull requests alone stay within 3.1 points of all channels on two benchmarks. Shared workspace, ownership and stop rules matter more. | The third benchmark, TB2.1, shows larger and mixed effects. |
| grite, [2606.19616v1](https://arxiv.org/html/2606.19616v1) §4, §5 | Leases with shared task state cut duplicate work from 78% to 0%. A file tracker with last-writer-wins loses concurrent writes. | Synthetic agents, not LLMs. The store is a log in Git, with no server. |
| MemDerive, [2610.25373](https://arxiv.org/html/2610.25373) §5.2 | For state derived from many events, four memory systems score 30–48%. BM25 on the raw record scores 58%, full context 80%. | Question answering by one agent, not communication. |
| Oracle, [files and databases](https://blogs.oracle.com/developers/comparing-file-systems-and-databases-for-effective-ai-agent-memory-management) | The database agent scores 87.1% and the file agent 29.7% on the large corpus. | Vendor post. The database agent uses vector search and the file agent uses grep, so the test does not isolate storage. |

## Consequences

- **Live state goes in one transactional store.** This covers claims, owners,
  status and dependencies. Constraints and transactions give the write checks
  that PatchBoard tests. control-plane#29 specifies the database for
  workstreams, assignments and executions. It does not yet cover claims,
  findings or handoffs. [#195](https://github.com/dzackgarza/ai/issues/195)
  requires that part.
- **Memory is not a communication channel.** An agent that must know what
  another agent did, claimed or found queries the central store.
- **The `agent-memory` tool does not justify its upkeep.** Its search wraps
  `rg`, `zk` and Probe over a Git repository of Markdown files. On
  2026-12-23, one search for "sqlite" took 6.8 seconds. `rg` listed the
  matching files of the whole vault in 0.06 seconds. The
  [friction audit](https://github.com/dzackgarza/agent-memory/issues/109)
  counts 848 help requests in 3,503 calls. The Markdown notes are separate
  from the tool and stay readable without it. No test here measures if the
  notes improve the work of agents. The papers test other memory systems, so
  they support this conclusion only by analogy.
- **Keep SQLite on one host's local disk.** A live SQLite file in a synced
  folder has already failed here ([coordinator spec 004, F1](https://github.com/dzackgarza/coordinator/blob/main/specs/004-shared-storage/research.md)).
  Other hosts must use a service at the data owner.
