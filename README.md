# Claude Code Router

A lightweight (~90 lines) Node.js reverse proxy that routes Claude Code model requests to different providers.

**The problem:** Claude Code Max subscribers use OAuth tokens (`sk-ant-oat-*`) for authentication. Tools like LiteLLM can't forward these tokens to Anthropic — it's a [known limitation](https://github.com/BerriAI/litellm/issues/22398). This means you can't use LiteLLM to route some models to cheaper providers while keeping others on Anthropic.

**The solution:** A zero-dependency Node.js proxy that:
- **Haiku requests** → Routes to [MiniMax M2.7](https://platform.minimax.io) (or any MiniMax model) with MiniMax API key
- **Everything else** → Forwards to Anthropic with ALL original headers intact (OAuth token passes through untouched)

## Why not LiteLLM?

| | LiteLLM | Claude Code Router |
|---|---|---|
| OAuth passthrough | Strips `Authorization` header | Forwards all headers as-is |
| `anthropic-beta` header | [Overwrites on OAuth detection](https://github.com/BerriAI/litellm/issues/22398) | Preserves everything |
| Dependencies | Python + dozens of packages | Zero (just Node.js) |
| Lines of code | ~100K+ | ~90 |
| Startup time | 5-10 seconds | <100ms |
| Memory | ~200MB+ | ~20MB |

## Quick Start

```bash
# 1. Get a MiniMax API key at https://platform.minimax.io
export MINIMAX_API_KEY="your-key-here"

# 2. Start the proxy
node server.mjs

# 3. Point Claude Code at it
export ANTHROPIC_BASE_URL="http://localhost:4000"

# 4. Use Claude Code normally
claude
# /model haiku  → MiniMax M2.7
# /model sonnet → Anthropic (your Max sub)
# /model opus   → Anthropic (your Max sub)
```

## Install (auto-start on terminal open)

```bash
git clone https://github.com/ceoimperiumprojects/claude-code-router.git
cd claude-code-router
chmod +x install.sh
./install.sh
```

This copies `server.mjs` to `~/.claude-proxy/` and adds an auto-start block to your `.bashrc`.

## How It Works

```
Claude Code → localhost:4000 → Router decides:
                                 │
                                 ├─ model starts with "claude-haiku"
                                 │  → Replace model name with MiniMax-M2.7
                                 │  → Replace auth with MiniMax API key
                                 │  → Forward to api.minimax.io/anthropic
                                 │
                                 └─ everything else
                                    → Forward ALL headers (OAuth preserved)
                                    → Forward to api.anthropic.com
```

The proxy handles SSE streaming, preserves all request/response headers, and avoids the ZlibError that occurs when Node.js `fetch()` auto-decompresses responses but forwards the `content-encoding` header.

## Configuration

| Env Variable | Default | Description |
|---|---|---|
| `MINIMAX_API_KEY` | (required) | Your MiniMax API key |
| `PORT` | `4000` | Proxy listen port |
| `MINIMAX_MODEL` | `MiniMax-M2.7` | MiniMax model to use (`MiniMax-M2.7`, `MiniMax-M2.7-highspeed`, `MiniMax-M2.5`, etc.) |

## Known Gotchas

- **Switching models mid-conversation:** If you switch from MiniMax to Anthropic (or vice versa) mid-conversation, you may get `Invalid signature in thinking block` errors. Fix: run `/clear` to start a fresh conversation before switching.
- **First request after startup:** The proxy needs ~1 second to start. The install script handles this with a `sleep 1`.

## Requirements

- Node.js 18+ (uses native `fetch`)
- Claude Code with Max subscription (for OAuth)
- MiniMax API key ([get one here](https://platform.minimax.io))

## License

MIT
