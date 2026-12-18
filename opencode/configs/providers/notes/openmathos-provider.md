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

The shared background server (`opencode serve --service`) reads provider
keys from its startup environment, not from attached clients. If started
without the authorized key in `~/.envrc`, it rejects provider calls even
when a later client has the key. Starting it from an authorized direnv
shell has restored authentication temporarily; it does not solve later
automatic starts. Do not terminate an active shared service.

**Durable repair remains blocked.** Native owner-sdd run `3ca1955b` has
a real failing automatic-start/provider-boundary regression
(`just test-opencode-service-credentials`, commit `345945b6`).
OpenCode 2.5.1's
[service config](https://github.com/anomalyco/opencode/blob/d98c6c183c72d0f9aa66108721b2a27c04936df2/packages/cli/src/services/service-config.ts)
and [launcher](https://github.com/anomalyco/opencode/blob/d98c6c183c72d0f9aa66108721b2a27c04936df2/packages/client/src/service-contender.ts)
support only a literal persistent environment map or inherited client
environment. The native setter accepts a literal argument and stops the
service. The proposed private native environment cache in commit
`22149f25` is **not authorized**: independent specification review
`spec-review-1.md` (finding H1) establishes its conflict with
`AGENTS.global.md`'s requirement that secrets live in `~/.envrc` via direnv.
Do not implement that candidate absent explicit owner authorization.
A compliant upstream startup environment-source mechanism would also
resolve that conflict. The earlier disabled headless systemd service is
not the native auto-started service.

**Acceptance remains unchanged.** The real automatic-start regression
must pass unchanged. On rack, a fresh native shared-daemon startup must
inherit the authorized key, and the unchanged `openmath-cycle.timer`
and flock-guarded `openmath-cycle.service` must make authenticated
provider calls and complete their actual native cycle. Neither a
credential-presence check nor the isolated regression is sufficient.
Preserve active work, use no additional driver, change no timer or
production command, and disclose no credentials.
