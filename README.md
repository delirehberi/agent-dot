# agent-dots (`~/.agents`)

One source of rules, skills and MCP configuration for **Claude Code**, **OpenAI Codex**, **Google Gemini / Antigravity** and **Cursor**. Edit it here, then run `make deploy` to apply it to every agent.

| Tool | Rules | Config and MCP servers | Skills |
| --- | --- | --- | --- |
| Claude Code | `~/.claude/CLAUDE.md` (imports `AGENTS.md`) | `~/.claude/settings.json` (copy), `~/.claude.json` (only `mcpServers` merged) | `~/.claude/skills/` |
| Codex | `~/.codex/AGENTS.md` (symlink) | `~/.codex/config.toml` | `~/.codex/skills/` |
| Gemini / Antigravity | `~/.gemini/GEMINI.md` (imports `AGENTS.md`) | `~/.gemini/config/mcp_config.json` | `~/.gemini/skills/`, `~/.gemini/config/skills/` |
| Cursor | none | `~/.cursor/mcp.json` (only `mcpServers` merged) | none |

Grok Build needs no setup: it [loads the Claude and Cursor MCP configs](https://docs.grok.com/build/features/mcp-servers) by default.

## Quick Start

Requirements: `bash` 4+, `envsubst` (from `gettext`), `jq`, and `rg` (ripgrep). Start Claude Code once first, so that `~/.claude.json` exists.

```bash
git clone https://github.com/delirehberi/agent-dot.git ~/.agents
cd ~/.agents
cp .env.secrets.example .env.secrets
chmod 600 .env.secrets
# Fill in .env.secrets; each variable is described in the file
make check
make deploy
```

> `make deploy` overwrites `~/.claude/CLAUDE.md`, `~/.claude/settings.json`, `~/.codex/config.toml`, `~/.gemini/GEMINI.md` and `~/.gemini/config/mcp_config.json`. Back up anything you want to keep.

The optional `bitig-planning` skill ships with Bitig, not with this repository. To use it, link it from your Bitig checkout before deploying:

```bash
ln -s /path/to/bitig/skills/bitig-planning skills/bitig-planning
```

## Commands

- `make deploy` (or `make sync`): write rule files, link skills and render config templates.
- `make check`: check shell syntax, JSON, hardcoded personal paths and template variables.
- `make status`: list installed targets and show `git status`.
- `make dev`: `check` followed by `status`. Run it after the first deploy.

## Toggles

To get the shell commands, add these to `~/.bashrc` or `~/.zshrc`:

```bash
source ~/.agents/figma-toggle.sh
source ~/.agents/proxy-toggle.sh
```

**Figma** is off by default to save tokens.

- `figma-on`: enable the Figma plugins and set a desktop reminder for 45 minutes later.
- `figma-off`: disable them again.

**Proxy** routes agent model traffic through a local proxy, keeping MCP servers and local services off it.

- `proxy-on [url]`: enable (default `http://127.0.0.1:9922`).
- `proxy-off`: disable.
- `proxy-status`: show the current state.

## Layout

```text
~/.agents/
├── AGENTS.md           # Global agent rules
├── languages.d/        # Per-language rules
├── devops.d/           # Platform rules (Cloudflare)
├── skills/             # Skills linked into each agent
├── claude/             # Claude Code settings and MCP template
├── codex/              # Codex config template
├── gemini/             # Gemini / Antigravity MCP template
├── cursor/             # Cursor MCP template
├── manage.sh           # Deploy, status and check logic (run via make)
├── figma-toggle.sh
└── proxy-toggle.sh
```

## Customizing

- **Global rules:** edit `AGENTS.md`.
- **Language or platform rules:** see [CONTRIBUTING.md](CONTRIBUTING.md).
- **Templates:** use `${VAR_NAME}` placeholders, add new variables to `.env.secrets.example` and `.env.secrets`, then run `make deploy`.

## License

[MIT](LICENSE)
