# agent-dots (`~/.agents`)

Unified multi-agent dotfiles, operating directives, language-specific engineering standards, skills, and editor/CLI configuration templates for **Claude Code**, **OpenAI Codex**, and **Google Gemini / Antigravity**.

## Overview

`agent-dots` maintains a single source of truth (`AGENTS.md`, `languages.d/`, `devops.d/`, `skills/`, and tool templates) inside `~/.agents` and synchronizes rule references, skill symlinks, and secret-interpolated configurations across all local AI coding agents.

### Supported Tools & Targets

- **Claude Code:**
  - `~/.claude/CLAUDE.md` (one-line file importing `~/.agents/AGENTS.md`)
  - `~/.claude/settings.json` (copied from `claude/settings.json` with `chmod 600`)
  - `~/.claude.json` `mcpServers` (merged from `claude/mcp.servers.json.tpl` by `manage.sh`; other keys untouched)
  - `~/.claude/skills/<skill>` -> `~/.agents/skills/<skill>`
- **OpenAI Codex:**
  - `~/.codex/AGENTS.md` -> `~/.agents/AGENTS.md`
  - `~/.codex/config.toml` (rendered from `codex/config.toml.tpl` with `chmod 600`)
  - `~/.codex/skills/<skill>` -> `~/.agents/skills/<skill>`
- **Gemini / Antigravity:**
  - `~/.gemini/GEMINI.md` (one-line file importing `~/.agents/AGENTS.md`)
  - `~/.gemini/config/mcp_config.json` (rendered from `gemini/mcp_config.json.tpl` with `chmod 600`)
  - `~/.gemini/config/skills/<skill>` -> `~/.agents/skills/<skill>`
  - `~/.gemini/skills/<skill>` -> `~/.agents/skills/<skill>`

## Repository Structure

```text
~/.agents/
├── AGENTS.md                 # Core operating directives, execution rules, and hygiene rules
├── Makefile                  # Standard build, verification, and deployment targets
├── manage.sh                 # Symlink synchronization, template rendering, and secret/path checks
├── figma-toggle.sh           # Shell helper (figma-on / figma-off) to toggle Figma MCPs & plugins
├── proxy-toggle.sh           # Shell helper (proxy-on / proxy-off / proxy-status) for agent-only proxy routing
├── .env.secrets.example      # Template for local environment variables and MCP credentials
├── claude/
│   ├── mcp.servers.json.tpl  # Claude Code MCP servers, merged into ~/.claude.json by manage.sh
│   └── settings.json         # Claude Code CLI preferences and permissions
├── codex/
│   └── config.toml.tpl       # OpenAI Codex configuration template (including local Ollama profile)
├── cursor/
│   └── mcp.json.tpl          # Cursor MCP servers, merged into ~/.cursor/mcp.json by manage.sh
├── devops.d/
│   └── cloudflare.md         # Cloudflare Workers & edge runtime directives
├── gemini/
│   └── mcp_config.json.tpl   # Gemini / Antigravity MCP server configuration template
├── languages.d/
│   ├── haskell.md            # Haskell functional architecture and safety directives
│   ├── nodejs.md             # Node.js / TypeScript backend and stream/event-loop directives
│   ├── php.md                # PHP 8+ / Symfony strict typing and Clean Architecture directives
│   └── python.md             # Python typing, async resource management, and design directives
├── skills/
│   ├── bitig-planning/       # Local, untracked link to the Bitig task tracking skill
│   ├── find-skills/          # Skill discovery helper
│   ├── graphify/             # Codebase & corpus knowledge graph builder and query skill
│   ├── hallmark/             # Anti-AI-slop frontend design & audit skill
│   ├── microsoft-foundry/    # Azure AI Foundry skill suite
│   ├── shopify/              # Shopify developer surfaces skill
│   └── ucp/                  # Universal Commerce Protocol CLI skill
```

## Prerequisites

- `bash` (4.0+)
- `gettext` (`envsubst` binary for rendering `.tpl` files)
- `jq` and `ripgrep` (`rg`) for running `make check` / `make dev`

## Quick Start

1. **Clone the repository into `~/.agents`:**

   ```bash
   git clone https://github.com/delirehberi/agent-dots.git ~/.agents
   cd ~/.agents
   ```

2. **Configure your local environment secrets:**

   ```bash
   cp .env.secrets.example .env.secrets
   chmod 600 .env.secrets
   ```

   Edit `.env.secrets` with your credentials and paths:
   - `BITIG_MCP_URL`: Your Bitig MCP endpoint URL
   - `BITIG_API_TOKEN`: Your Bitig API bearer token
   - `HEADROOM_BIN`: Path to your `headroom` CLI binary for stdio MCP server
   - `BLENDER_MCP_UVX_BIN`: Path to your `uvx` binary used to launch the Blender MCP server (`blender-mcp`). Blender must be running with the MCP add-on server started.

   The `bitig-planning` skill ships with Bitig, not with this repository. Link it from your Bitig checkout:

   ```bash
   ln -s /path/to/bitig/skills/bitig-planning skills/bitig-planning
   ```

3. **Validate and deploy:**

   ```bash
   make dev
   make deploy
   ```

## Usage (`Makefile` & `manage.sh`)

All operations are encapsulated in the `Makefile`:

- `make dev` — Validate script syntax, verify JSON validity, ensure no hardcoded personal paths or domains leak into tracked files, and display symlink/git status.
- `make deploy` (or `make sync`) — Write the rule references, link skills, copy `claude/settings.json`, and render the Codex, Gemini, Claude MCP, and Cursor MCP templates using `.env.secrets`. Grok Build has no template of its own: it [loads the Claude and Cursor MCP configs](https://docs.grok.com/build/features/mcp-servers) by default.
- `make status` — Inspect the installed targets in `$HOME` and `git status` of `~/.agents`.
- `make check` — Run static checks (`bash -n`, `jq`, personal-path scan, and template variable coverage).

### Token Hygiene: Toggling Figma MCP (`figma-toggle.sh`)

Figma MCP servers and plugins are disabled by default to prevent unnecessary context/token consumption during non-UI sessions.

Source `figma-toggle.sh` in your `~/.zshrc` or `~/.bashrc`:

```bash
source ~/.agents/figma-toggle.sh
```

Then toggle Figma integrations on demand (or invoke `./figma-toggle.sh {on|off}` directly):

- `figma-on` — Enables Figma plugins/MCPs across Claude Code, OpenAI Codex, and Antigravity, and schedules a 45-minute desktop notification reminder.
- `figma-off` — Disables Figma plugins/MCPs and locks down plugin directories across Claude Code, OpenAI Codex, and Antigravity to restore token savings.

### Agent-Only Proxy Routing (`proxy-toggle.sh`)

Route agent model traffic through a local proxy (default `http://127.0.0.1:9922`, the plain-HTTP `llm-log` listener) across Claude Code, OpenAI Codex, and Gemini / Antigravity while keeping all MCP servers (Bitig, Headroom, Figma, Sentry) and local Ollama traffic off the proxy.

Source `proxy-toggle.sh` in your `~/.zshrc` or `~/.bashrc`:

```bash
source ~/.agents/proxy-toggle.sh
```

Then toggle proxy routing on demand (or invoke `./proxy-toggle.sh {on|off|status}` directly):

- `proxy-on [proxy_url]` — Enables proxy routing for agents (defaults to `http://127.0.0.1:9922`; pass an `https://` URL only if your listener really terminates TLS), populates `NO_PROXY` with local and MCP hostnames, and exports the `llm-log` CA (`NODE_EXTRA_CA_CERTS`, `SSL_CERT_FILE`, `REQUESTS_CA_BUNDLE`, `CURL_CA_BUNDLE`) when `~/.llm.log/ca.pem` / `ca-bundle.pem` exist.
- `proxy-off` — Disables proxy routing across all agents and cleans up runtime proxy state.
- `proxy-status` — Displays whether agent proxy routing is active, the proxy URL, and bypassed `NO_PROXY` hosts.

## Customizing Directives

- **Global Rules:** Edit `AGENTS.md` to adjust planning workflows, token hygiene rules, or git policies.
- **Language Stack Rules:** Add `<language>.md` under `languages.d/` or `devops.d/` and reference the trigger condition in `AGENTS.md`.
- **CLI Templates:** Edit `codex/config.toml.tpl` or the MCP templates using `${VAR_NAME}` placeholders, add any new variable names to `.env.secrets.example` and `.env.secrets`, and run `make deploy`.

## License

Released under the [MIT License](LICENSE).
