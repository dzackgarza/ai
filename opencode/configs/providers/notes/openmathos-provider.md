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
keys from its startup environment, not from each attached client. If the
server is started without the key, the provider rejects calls even when the
client's shell has a valid key. A restart from a direnv-enabled shell was
only a temporary remedy: another client can start the next server without it.

**Required installation and startup contract.** The existing OpenCode
configuration installation (`just install`, specifically its
`_link-opencode-home` recipe) must synchronize `OPENMATH_OS_API_KEY` from the
authorized home direnv environment into OpenCode's native private
`~/.config/opencode/service.json` environment map. OpenCode's native
auto-start uses that map regardless of the initiating client's environment
([2.5.1 service configuration](https://github.com/anomalyco/opencode/blob/d98c6c183c72d0f9aa66108721b2a27c04936df2/packages/cli/src/services/service-config.ts),
[launcher](https://github.com/anomalyco/opencode/blob/d98c6c183c72d0f9aa66108721b2a27c04936df2/packages/client/src/service-contender.ts)).
Keep `~/.envrc` as the authoritative secret source. Update only that
environment entry in the Git-ignored, mode-0600 native file, atomically;
preserve unrelated fields, including the service password. Do not put the
key in command arguments, logs, tracked configuration or the timer. The
native setter takes a literal argument and stops the running service, so
the installer updates the native file without invoking that setter.

If the home direnv file exists, evaluate it with the caller's provider
variable unset; fail without changing the native config if authorization
or evaluation fails. An authorized file with no key removes only the
managed environment entry. An installation with no home direnv file does
not provision the key or require an OpenMath account. Refresh the existing
configuration after changing the key; the change applies at the next
natural service start. Do not restart an active service to apply it.

**Acceptance.** The existing `just test-opencode-service-credentials`
regression must pass unchanged: an ordinary OpenCode client with no
credential in its environment auto-starts its service and completes an
authenticated HTTP provider call, preserving unrelated service settings.
On rack, deployment is not verified until the actual shared daemon
starts afresh with the authorized key and the unchanged
`openmath-cycle.timer` / flock-guarded `openmath-cycle.service` makes
authenticated calls and completes its original native cycle. Preserve
active work if a fresh start cannot safely occur. Do not add a driver
or alter the timer or production command.
