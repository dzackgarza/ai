# Shared state for agent coordination: reading notes

These notes record what 2026 papers show about how agents share information:
direct messages, shared stores, files and memory systems. They answer one
question: is a central SQL database better than agent memories for
communication? They bear on [#121](https://github.com/dzackgarza/ai/issues/121),
[#138](https://github.com/dzackgarza/ai/issues/138) and
[control-plane#29](https://github.com/dzackgarza/control-plane/issues/29).

## Finding

No paper found by 2026-12-23 compares a SQL database with agent memories as a
communication channel. The search covered web and arXiv results for SQL,
SQLite, relational, blackboard, stigmergy and swarm terms. The papers support a
different claim: a shared, persistent, queryable store is better than direct
messages. The gain comes from bounded reads, visible claims and validated
writes. No paper isolates SQL as the cause.

## Evidence

| Source | Result | Limit |
| --- | --- | --- |
| ScaleMAS, [2610.16120v1](https://arxiv.org/html/2610.16120v1) §3.5, Table 2 | A shared searchable message store beats debate, coordinator and blackboard baselines. When each agent can read only its own messages, scores fall: 55.1 to 46.8 (BrowseComp-Plus), 80.0 to 71.6 (SWE-bench Verified). | Four Qwen3.5-9B agents in this ablation. The store uses BM25 and citation rank. The paper does not name SQL. |
| PatchBoard, [2605.29313v2](https://arxiv.org/html/2605.29313v2) §5 | Schema-checked, transactional writes to shared state: 84.6% success on ALFWorld. LangGraph 30.8%, Flock 61.6%. Plain and structured blackboards also score lower. | JSON Patch, not SQL. 43% of injected false claims still pass, because they fit the schema. |
| DeLM, [2606.10662](https://arxiv.org/html/2606.10662) §3.5 | Direct messages in place of shared context: speedup falls from 1.54× to 1.09×, accuracy by 3.0 points (GPT-6-Astra). Hidden peer status causes the largest slowdown. | Two agents, one benchmark. |
| When Agents Coordinate, [2608.16801](https://arxiv.org/abs/2608.16801) | Mandatory shared files cut output tokens by about 42% at eight agents. | Message-heavy work only. Files add cost where they already carry the coordination. |
| Decentralized Agent Swarms, [2612.31265v1](https://arxiv.org/html/2612.31265v1) §3.3, §6 | Pull requests alone stay within 3.1 points of all channels on two benchmarks. Shared workspace, ownership and stop rules matter more. | The third benchmark, TB2.1, shows larger and mixed effects. |
| grite, [2606.19616v1](https://arxiv.org/html/2606.19616v1) §4, §5 | Leases with shared task state cut duplicate work from 78% to 0%. A file tracker with last-writer-wins loses concurrent writes. | Synthetic agents, not LLMs. The store is a log in Git, with no server. |
| MemDerive, [2610.25373](https://arxiv.org/html/2610.25373) §5.2 | For state derived from many events, four memory systems score 30–48%. BM25 on the raw record scores 58%, full context 80%. | Question answering by one agent, not communication. |
| Oracle, [files and databases](https://blogs.oracle.com/developers/comparing-file-systems-and-databases-for-effective-ai-agent-memory-management) | The database agent scores 87.1% and the file agent 29.7% on the large corpus. | Vendor post. The database agent uses vector search and the file agent uses grep, so the test does not isolate storage. |

## Consequences

- **Live state goes in one transactional store.** This covers claims, owners,
  status and dependencies. Constraints and transactions give the write checks
  that PatchBoard tests. control-plane#29 is this change.
- **Memory keeps durable lessons.** The evidence against memory systems is
  about changing, derived state. It gives no reason to replace the
  `agent-memory` vault.
- **Keep SQLite on one host's local disk.** A live SQLite file in a synced
  folder has already failed here ([coordinator spec 004, F1](https://github.com/dzackgarza/coordinator/blob/main/specs/004-shared-storage/research.md)).
  Other hosts must use a service at the data owner.

## Open question

Does SQL access help agents more than the same state behind fixed commands? A
test must hold the data, model and validation constant and change only the
interface.
