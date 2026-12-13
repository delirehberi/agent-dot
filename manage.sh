#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AGENTS_DIR="${AGENTS_DIR:-${SCRIPT_DIR}}"
SECRETS_FILE="${AGENTS_DIR}/.env.secrets"
CLAUDE_USER_CONFIG="${HOME}/.claude.json"
CURSOR_MCP_CONFIG="${HOME}/.cursor/mcp.json"

require_secrets() {
  if [[ ! -f "${SECRETS_FILE}" ]]; then
    echo "Error: ${SECRETS_FILE} not found." >&2
    echo "Copy ${AGENTS_DIR}/.env.secrets.example to ${SECRETS_FILE} and configure your values." >&2
    exit 1
  fi
}

load_secrets() {
  require_secrets
  set -a
  # shellcheck disable=SC1090
  source "${SECRETS_FILE}"
  set +a
}

get_secrets_vars() {
  require_secrets
  grep -E "^(export )?[A-Za-z_][A-Za-z0-9_]*=" "${SECRETS_FILE}" \
    | sed -E "s/^(export )?([A-Za-z_][A-Za-z0-9_]*)=.*/\$\2/" \
    | tr -d "\r" \
    | tr "\n" " "
}

merge_mcp_servers() {
  local vars="$1" template="$2" config="$3"
  local rendered merged

  rendered="$(mktemp)"
  merged="$(mktemp "${config}.XXXXXX")"
  # Remove the temp files on return, whether or not the merge succeeded.
  # shellcheck disable=SC2064
  trap "rm -f '${rendered}' '${merged}'" RETURN

  envsubst "${vars}" < "${template}" > "${rendered}"
  # Add or replace the template's servers; keep any other user-scope servers and all non-MCP keys.
  jq --slurpfile servers "${rendered}" \
    '.mcpServers = ((.mcpServers // {}) + $servers[0].mcpServers)' \
    "${config}" > "${merged}"
  chmod 600 "${merged}"
  mv "${merged}" "${config}"
}

# Writes a one-line file that imports AGENTS.md. The old target is removed first:
# redirecting into a leftover symlink would overwrite AGENTS.md itself.
write_agents_import() {
  local target="$1"
  rm -f "${target}"
  printf '@%s\n' "${AGENTS_DIR}/AGENTS.md" > "${target}"
}

sync_configs() {
  local vars
  load_secrets
  vars="$(get_secrets_vars)"

  mkdir -p \
    "${HOME}/.claude" \
    "${HOME}/.claude/skills" \
    "${HOME}/.codex" \
    "${HOME}/.codex/skills" \
    "${HOME}/.cursor" \
    "${HOME}/.gemini" \
    "${HOME}/.gemini/config" \
    "${HOME}/.gemini/config/skills" \
    "${HOME}/.gemini/skills"

  # Earlier versions also linked ~/AGENTS.md, which made agents load the rules twice.
  if [[ -L "${HOME}/AGENTS.md" && "$(readlink "${HOME}/AGENTS.md")" == "${AGENTS_DIR}/AGENTS.md" ]]; then
    rm -f "${HOME}/AGENTS.md"
  fi
  write_agents_import "${HOME}/.claude/CLAUDE.md"
  write_agents_import "${HOME}/.gemini/GEMINI.md"
  # Codex has no import syntax, so it keeps a symlink.
  ln -sfn "${AGENTS_DIR}/AGENTS.md" "${HOME}/.codex/AGENTS.md"
  rm -f "${HOME}/.claude/settings.json"
  if [[ -L "${HOME}/.claude/agents" ]]; then
    rm -f "${HOME}/.claude/agents"
  fi
  cp "${AGENTS_DIR}/claude/settings.json" "${HOME}/.claude/settings.json"
  chmod 600 "${HOME}/.claude/settings.json"

  local skill_path skill_name
  for skill_path in "${AGENTS_DIR}/skills"/*; do
    [[ -d "${skill_path}" ]] || continue
    skill_name="$(basename "${skill_path}")"
    ln -sfn "${skill_path}" "${HOME}/.claude/skills/${skill_name}"
    ln -sfn "${skill_path}" "${HOME}/.codex/skills/${skill_name}"
    ln -sfn "${skill_path}" "${HOME}/.gemini/config/skills/${skill_name}"
    ln -sfn "${skill_path}" "${HOME}/.gemini/skills/${skill_name}"
  done

  if [[ -f "${AGENTS_DIR}/codex/config.toml.tpl" ]]; then
    envsubst "${vars}" < "${AGENTS_DIR}/codex/config.toml.tpl" > "${HOME}/.codex/config.toml"
    chmod 600 "${HOME}/.codex/config.toml"
  fi

  if [[ -f "${AGENTS_DIR}/gemini/mcp_config.json.tpl" ]]; then
    envsubst "${vars}" < "${AGENTS_DIR}/gemini/mcp_config.json.tpl" > "${HOME}/.gemini/config/mcp_config.json"
    chmod 600 "${HOME}/.gemini/config/mcp_config.json"
  fi

  if [[ -f "${AGENTS_DIR}/claude/mcp.servers.json.tpl" ]]; then
    if [[ ! -f "${CLAUDE_USER_CONFIG}" ]]; then
      echo "Error: ${CLAUDE_USER_CONFIG} not found. Start Claude Code once to create it, then re-run sync." >&2
      return 1
    fi
    merge_mcp_servers "${vars}" "${AGENTS_DIR}/claude/mcp.servers.json.tpl" "${CLAUDE_USER_CONFIG}"
  fi

  if [[ -f "${AGENTS_DIR}/cursor/mcp.json.tpl" ]]; then
    if [[ ! -f "${CURSOR_MCP_CONFIG}" ]]; then
      (umask 077 && echo '{}' > "${CURSOR_MCP_CONFIG}")
    fi
    merge_mcp_servers "${vars}" "${AGENTS_DIR}/cursor/mcp.json.tpl" "${CURSOR_MCP_CONFIG}"
  fi

  if [[ -x "${AGENTS_DIR}/proxy-toggle.sh" ]]; then
    "${AGENTS_DIR}/proxy-toggle.sh" apply
  fi
  echo "==> Synced symlinks and rendered templates from ${AGENTS_DIR}"
}

status_configs() {
  local targets=(
    "${HOME}/.claude/CLAUDE.md"
    "${HOME}/.codex/AGENTS.md"
    "${HOME}/.gemini/GEMINI.md"
    "${HOME}/.claude/settings.json"
    "${CLAUDE_USER_CONFIG}"
    "${HOME}/.codex/config.toml"
    "${HOME}/.gemini/config/mcp_config.json"
    "${CURSOR_MCP_CONFIG}"
  )
  local skill_path skill_name
  for skill_path in "${AGENTS_DIR}/skills"/*; do
    [[ -d "${skill_path}" ]] || continue
    skill_name="$(basename "${skill_path}")"
    targets+=(
      "${HOME}/.claude/skills/${skill_name}"
      "${HOME}/.codex/skills/${skill_name}"
      "${HOME}/.gemini/config/skills/${skill_name}"
      "${HOME}/.gemini/skills/${skill_name}"
    )
  done
  ls -la "${targets[@]}"
  echo ""
  git -C "${AGENTS_DIR}" status -s
}

check_configs() {
  echo "==> Validating shell script syntax..."
  bash -n "${AGENTS_DIR}/manage.sh"
  bash -n "${AGENTS_DIR}/figma-toggle.sh"
  bash -n "${AGENTS_DIR}/proxy-toggle.sh"

  echo "==> Validating JSON files and templates..."
  jq empty \
    "${AGENTS_DIR}/claude/settings.json" \
    "${AGENTS_DIR}/claude/mcp.servers.json.tpl" \
    "${AGENTS_DIR}/cursor/mcp.json.tpl" \
    "${AGENTS_DIR}/gemini/mcp_config.json.tpl"

  echo "==> Checking tracked/template files for hardcoded personal paths or domains..."
  if rg -n --hidden --glob '!.env.secrets' --glob '!.git/**' '(/home/[a-zA-Z0-9_-]+|bitig\.emre\.xyz)' "${AGENTS_DIR}"; then
    echo "Error: Found hardcoded personal path or domain in repository files." >&2
    exit 1
  fi
  # rg does not follow symlinks, so tracked link targets are checked separately.
  local mode link
  while read -r mode _ _ link; do
    if [[ "${mode}" == "120000" && "$(readlink "${AGENTS_DIR}/${link}")" == /* ]]; then
      echo "Error: Tracked symlink ${link} has an absolute target." >&2
      exit 1
    fi
  done < <(git -C "${AGENTS_DIR}" ls-files -s)

  echo "==> Verifying .env.secrets.example keys..."
  local tpl_vars
  tpl_vars="$(rg -o '\$\{[A-Za-z_][A-Za-z0-9_]*\}' "${AGENTS_DIR}/codex" "${AGENTS_DIR}/gemini" "${AGENTS_DIR}/claude" "${AGENTS_DIR}/cursor" 2>/dev/null | sed -E 's/.*\$\{([A-Za-z_][A-Za-z0-9_]*)\}/\1/' | sort -u)"
  for var in ${tpl_vars}; do
    if ! grep -qE "^export ${var}=" "${AGENTS_DIR}/.env.secrets.example"; then
      echo "Error: Template variable \${${var}} is missing from .env.secrets.example" >&2
      exit 1
    fi
  done

  if [[ -f "${SECRETS_FILE}" ]]; then
    echo "==> Verifying .env.secrets values for template variables..."
    load_secrets
    for var in ${tpl_vars}; do
      if [[ -z "${!var:-}" ]]; then
        echo "Error: Template variable \${${var}} is unset or empty in ${SECRETS_FILE}" >&2
        exit 1
      fi
    done
  fi

  echo "==> All checks passed."
}

case "${1:-sync}" in
  sync)   sync_configs ;;
  status) status_configs ;;
  check)  check_configs ;;
  *)      echo "Usage: ./manage.sh {sync|status|check}" && exit 1 ;;
esac
