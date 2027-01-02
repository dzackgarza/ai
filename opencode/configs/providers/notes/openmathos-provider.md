# Open Math OS (`openmathos`)

Open Math OS is an OpenAI-compatible gateway that serves open-weight models.

- Base URL: `https://os.openmathmodel.org/v1`
- Auth: bearer token. The key is `OPENMATH_OS_API_KEY` in `~/.envrc`.
- Setup reference: <https://os.openmathmodel.org/v1/doc/opencode>
- Model list: <https://os.openmathmodel.org/v1/models> (needs the key).

## Why a static fragment

`openmathos` is absent from models.dev. The fragment `openmathos.json` therefore
names each allowed model in `models`, and `scripts/build_config.py` checks the
fragment against the provider's own live `/v1/models` (the `options.baseURL`
branch of `providers-validate`). Run:

```bash
just providers-validate openmathos
```

The catalog is 8 models. A new live model fails that check until it is triaged
into `whitelist` or `blacklist`.

## The discovery plugin

The provider's own doc offers `opencode-models-discovery@2.1.0` (repo:
<https://github.com/yuhp/opencode-models-discovery>) so OpenCode loads the whole
catalog without a model list. This config does not use it. The plugin injects
every live model, which bypasses the whitelist policy in `../AGENTS.md`
(criterion 3, the Qwen3.7-Plus bar). The static fragment keeps the policy in
force and stays verifiable through `providers-validate`. The doc itself lists an
explicit `models` map as the alternative for single-run automation.

## Model triage

The catalog has no chat-model exclusions (no embedding, image, or router ids).

Whitelisted (scores in `model-scores.md`):

| Model | Same model whitelisted on |
| --- | --- |
| `moonshotai/kimi-k3.1-pro` | `nvidia` |
| `deepseek/deepseek-v4.1-flash` | `opencode`, `tokenharbor` |
| `z-ai/glm-5.3` | none |
| `z-ai/glm-5.3-flash` | `nvidia` |
| `mistralai/mistral-large-4-0` | `nvidia` |
| `meta/muse-spark-open` | none |
| `thinkingmachines/inkling-2-small` | `nvidia` |

Blacklisted:

| Model | Reason |
| --- | --- |
| `nvidia/nemotron-3-super-120b-a12b` | Below the Qwen3.7-Plus bar. Blacklisted on `nvidia`, `openrouter`, and `kilo` as the weak tier of the Nemotron 3 series. |

Each model passes the criteria in `../AGENTS.md` on its own scores. Scores and
display names come from `model-scores.md`.

## Model metadata

Open Math OS is absent from models.dev, so OpenCode has no limits for its
models. A model with no `limit` falls back to a default window near 200k
tokens, and auto-compaction fires at about 175k–190k tokens. Kimi K3.1 Pro
sessions on this provider compacted at that point, although the model has a
1,048,576-token window.

Each model entry therefore carries `limit`. `limit.context` is the
`context_length` from `GET /v1/models`. The endpoint reports no output cap, so
`limit.output` equals `limit.context`. Refresh the values from the endpoint when
the whitelist changes:

```bash
curl -s -H "Authorization: Bearer $OPENMATH_OS_API_KEY" \
  https://os.openmathmodel.org/v1/models | jq '.data[] | {id, context_length}'
```

## Key delivery to the background service

An ordinary `opencode api` client, including the timer's cleanup step, starts
the shared daemon when it is absent. [OpenCode run](https://github.com/anomalyco/opencode/blob/d98c6c183c72d0f9aa66108721b2a27c04936df2/packages/cli/src/commands/handlers/run.ts#L10)
reuses that daemon or starts a [private server](https://github.com/anomalyco/opencode/blob/d98c6c183c72d0f9aa66108721b2a27c04936df2/packages/cli/src/services/server-connection.ts#L51-L59).
Neither client needs a key. Both native launch paths must supply
`OPENMATH_OS_API_KEY` before spawning the server.

On rack, provision the CLI from the pinned [OpenCode 2.5.1 source](https://github.com/anomalyco/opencode/blob/d98c6c183c72d0f9aa66108721b2a27c04936df2/packages/client/src/service-contender.ts#L19-L29)
with the launch change maintained in this repository. At the native spawn
boundary use [direnv exec](https://direnv.net/man/direnv.1.html) on the
authorized home directory with the caller's key unset. Pass only that
variable from the evaluation into the service environment. Preserve
unrelated service settings. An unauthorized or failed evaluation must not
supply a stale key or disclose output. A home without a direnv file needs
no OpenMath account. Rotation takes effect at the next natural start.

Use the provider's [named environment variable](https://opencode.ai/docs/cli/providers/#environment)
for authentication and the same name for catalog validation. Resolving a
literal option would put the value into serializable settings. Keep
`~/.envrc` as the only persistent secret source. Never put a value in
arguments, logs, a service map, generated configuration or another store.
A timer export misses other launchers. Location plugins initialize after
spawn. A replacement shell command misses clients using the absolute binary.

Run `opencode/scripts/maintenance/install-openmath-launcher` on Linux x64.
It can also accept the path to an isolated build of the same release with
the repository patch applied. It tests the exact executable before replacing
the installed file. The original HTTP regression exercises private startup.
The shared-service test uses a separate home and port and checks the initial
environment of the daemon launched by the API client.

Build the existing channel, version and full application with pinned
dependencies in isolation. Test before atomic installation at the existing
executable path. Discard the private build and staging directories on exit.
Rebuild from the pinned release and the patch in Git if needed. Leave active
processes, unit files, locks and schedules intact. Reapply and verify the
launcher change on upgrades.

**Acceptance.** Use a synthetic credential to verify the child environment
at spawn, including absence, failed authorization and rotation. Verify that
the value does not appear in saved configuration, logs, stored state or
public settings. The unchanged `just test-opencode-service-credentials` must
pass with the delivered binary. An ordinary client without credentials must
start the background service automatically, receive the authenticated HTTP
response and preserve unrelated settings. On rack observe a fresh natural
service start and authenticated completion of the unchanged flock-guarded
timer cycle, then verify continued autonomous research progress. Never
interrupt active work to force a fresh start.
