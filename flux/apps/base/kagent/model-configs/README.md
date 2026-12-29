# KAgent ModelConfig Catalog

Every `ModelConfig` in this directory is zero-key: the Agent Substrate mints an actor JWT, and
AgentGateway injects the real provider API key from Vault. No LLM credentials live in `kagent`.

Switching an agent's model is a one-line `spec.modelConfig.name` edit in its `AgentTemplate`
(`../agent-templates/`), as long as the target provider is compatible with that agent's harness.

## ModelConfigs

| ModelConfig Name | Provider | Model ID | Tier | AgentGateway Route |
| --- | --- | --- | --- | --- |
| `opencode-go-deepseek-v4-1-flash` | OpenAI-compatible (OpenCode Go) | `deepseek-v4.1-flash` | Worker | `opencode-go-route` `/opencode-go/v1` |
| `openrouter-deepseek-v4-1-flash-1214` | OpenAI-compatible (OpenRouter) | `deepseek/deepseek-v4.1-flash-1214` | Cheap | `openrouter-route` `/openrouter/v1` |
| `openrouter-claude-sonnet-5-6` | OpenAI-compatible (OpenRouter) | `anthropic/claude-sonnet-5.6` | Mid | `openrouter-route` `/openrouter/v1` |
| `anthropic-claude-haiku-5-5` | Anthropic | `claude-haiku-5-5` | Cheap | `claude-haiku-route` `/anthropic/haiku` |
| `anthropic-claude-sonnet-5-6` | Anthropic | `claude-sonnet-5-6` | Mid | `claude-sonnet-route` `/anthropic/sonnet` |
| `openai-gpt-6-luna` | OpenAI (Responses) | `gpt-6-luna` | Cheap | `openai-route` `/openai/v1` |
| `openai-gpt-6-1-terra` | OpenAI (Responses) | `gpt-6.1-terra` | Mid | `openai-route` `/openai/v1` |
| `gemini-3-8-flash` | Gemini | `gemini-3.8-flash` | Cheap | `gemini-flash-route` `/gemini/flash` |
| `gemini-3-1-pro` | Gemini | `gemini-3.1-pro-preview` | Mid | `gemini-pro-route` `/gemini/pro` |

Tier mirrors the `Cheap tier` / `Mid tier` comments in each manifest; `opencode-go-deepseek-v4-1-flash`
is the single default worker model (no cheap/mid pair) used by `puck-agent`.
All routes hang off AgentGateway's internal listener, `ingress-gateway.ingress.svc.cluster.local:8080`,
and are defined in `../../agentgateway-system/httproute/`.

## Harness compatibility

- `kagent-harness` (`kagent-agent`, `cluster-health-agent`, `platform-agent`): compatible with all 9
  ModelConfigs — any provider works, selected with a 1-line `spec.modelConfig.name` edit in the
  `AgentTemplate`. `platform-agent` is not a GitOps template here, so select its `ModelConfig` in the
  kagent UI (or add its `AgentTemplate` under `../agent-templates/`).
- `puck-harness` (`puck-agent`): compatible with all 9 ModelConfigs via the same 1-line edit; keep the
  worker ModelConfig distinct from `PUCK_REVIEW_MODEL` (`gpt-6.1-terra` in `../harnesses/puck-harness.yaml`)
  so the independent reviewer never grades its own model.
- `claude-harness` (`claude-agent`): Anthropic `ModelConfig`s only — `anthropic-claude-haiku-5-5`,
  `anthropic-claude-sonnet-5-6`.
- `codex-harness` (`codex-agent`): OpenAI Responses `ModelConfig`s only — `openai-gpt-6-luna`,
  `openai-gpt-6-1-terra`.

## Switching an agent's model

Edit `spec.modelConfig.name` in the `AgentTemplate` and let Flux reconcile:

```yaml
spec:
  modelConfig:
    name: anthropic-claude-sonnet-5-6
```
