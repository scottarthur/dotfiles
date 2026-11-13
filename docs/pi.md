# Pi Configuration

Configuration for the [Pi](https://pi.dev) terminal-based agentic coding tool (`@earendil-works/pi-coding-agent`).

Stowed from `pi/.pi/agent/settings.json` to `~/.pi/agent/settings.json`.

## Configuration Options

- `defaultProvider`: Default LLM provider (e.g. `anthropic`, `openai`, `google`, `groq`, `ollama`).
- `defaultModel`: Default model identifier (e.g. `claude-3-7-sonnet`, `gpt-4o`, `gemini-2.5-pro`).
- `defaultThinkingLevel`: Default reasoning/thinking level (`none`, `low`, `medium`, `high`).
- `enabledModels`: Array of models available in the interactive switcher (`Ctrl+L` or `/model`).
- `steeringMode`: `immediate` to interrupt current tools when typing feedback.
- `followUpMode`: `queue` to queue messages to run after current generation.
- `theme`: UI color theme (e.g. `dark`, `light`).

## Authentication

Run `pi` and type `/login` to authenticate interactively, or set environment variables in `~/.zshrc.local`:

```bash
export ANTHROPIC_API_KEY="sk-ant-..."
export OPENAI_API_KEY="sk-..."
export GEMINI_API_KEY="..."
```
