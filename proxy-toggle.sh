#!/usr/bin/env bash
# Toggle agent-only HTTP/HTTPS proxy routing across Claude Code, OpenAI Codex,
# Gemini / Antigravity, and Zed while keeping all MCP servers (Bitig, Headroom,
# Figma, Sentry, etc.) and local services (Ollama) off the proxy.
#
# Source this file in ~/.bashrc or ~/.zshrc to use `proxy-on`, `proxy-off`,
# and `proxy-status`, or invoke directly: ./proxy-toggle.sh {on|off|status|apply}

# llm-log listens as a plain-HTTP forward proxy (it MITMs TLS to upstream hosts),
# so the proxy URL scheme must be http:// even for HTTPS traffic.
AGENT_PROXY_DEFAULT_URL="http://127.0.0.1:9922"
AGENT_PROXY_DEFAULT_SCHEME="http"
# llm-log re-signs TLS with its own CA; agents must trust it or every request fails.
AGENT_PROXY_CA_CERT="${HOME}/.llm.log/ca.pem"
AGENT_PROXY_CA_BUNDLE="${HOME}/.llm.log/ca-bundle.pem"
AGENT_PROXY_BASE_NO_PROXY="localhost,127.0.0.1,::1,.local,mcp.figma.com,api.figma.com,.figma.com,mcp.sentry.dev,sentry.io,.sentry.io,.sentry.dev"
AGENT_PROXY_STATE_DIR="${HOME}/.config/agent-dots"
AGENT_PROXY_STATE_FILE="${AGENT_PROXY_STATE_DIR}/proxy.env"
AGENT_PROXY_CODEX_BEGIN="# BEGIN agent-dots proxy"
AGENT_PROXY_CODEX_END="# END agent-dots proxy"

_agent_proxy_resolve_agents_dir() {
  if [[ -n "${AGENTS_DIR:-}" && -d "${AGENTS_DIR}" ]]; then
    printf '%s\n' "${AGENTS_DIR}"
    return 0
  fi
  local src=""
  if [[ -n "${BASH_VERSION:-}" ]]; then
    src="${BASH_SOURCE[0]:-}"
  elif [[ -n "${ZSH_VERSION:-}" ]]; then
    eval 'src="${(%):-%x}"'
  else
    src="${0:-}"
  fi
  if [[ -n "${src}" && -e "${src}" ]]; then
    (cd "$(dirname "${src}")" && pwd)
    return 0
  fi
  printf '%s\n' "${HOME}/.agents"
}

_agent_proxy_is_sourced() {
  if [[ -n "${ZSH_VERSION:-}" ]]; then
    [[ "${ZSH_EVAL_CONTEXT:-}" == *:file* ]]
  elif [[ -n "${BASH_VERSION:-}" ]]; then
    [[ "${BASH_SOURCE[0]:-}" != "${0}" ]]
  else
    return 1
  fi
}

_agent_proxy_extract_host() {
  local raw="${1:-}"
  [[ -n "${raw}" ]] || return 0
  local host="${raw}"
  host="${host#*://}"
  host="${host%%/*}"
  host="${host%%\#*}"
  host="${host%%\?*}"
  host="${host#*@}"
  if [[ "${host}" == \[*\]* ]]; then
    host="${host%%\]*}]"
  else
    host="${host%%:*}"
  fi
  local host_re='^[]A-Za-z0-9._:[-]+$'
  if [[ -n "${host}" && "${host}" =~ ${host_re} ]]; then
    printf '%s\n' "${host}"
  fi
}

_agent_proxy_build_no_proxy() {
  local agents_dir
  agents_dir="$(_agent_proxy_resolve_agents_dir)"
  local secrets_file="${agents_dir}/.env.secrets"
  local raw_items=()
  local item url host

  local IFS_BAK="${IFS}"
  IFS=','
  for item in ${AGENT_PROXY_BASE_NO_PROXY} ${AGENT_EXTRA_NO_PROXY:-}; do
    [[ -n "${item}" ]] && raw_items+=("${item}")
  done
  IFS="${IFS_BAK}"

  # 1. Extract MCP URLs (e.g. BITIG_MCP_URL) from .env.secrets without mutating shell env
  if [[ -f "${secrets_file}" ]]; then
    while IFS= read -r url; do
      host="$(_agent_proxy_extract_host "${url}")"
      [[ -n "${host}" ]] && raw_items+=("${host}")
    done < <(
      grep -E '^(export )?[A-Za-z0-9_]*MCP[A-Za-z0-9_]*_URL=' "${secrets_file}" 2>/dev/null \
        | sed -E 's/^(export )?[A-Za-z0-9_]+=//; s/^["'\'']//; s/["'\'']$//'
    )
  fi

  # 2. Extract HTTP MCP server hosts from rendered Claude and Gemini/Antigravity MCP JSON files
  local json_file
  if command -v jq >/dev/null 2>&1; then
    for json_file in "${HOME}/.gemini/config/mcp_config.json"; do
      [[ -f "${json_file}" ]] || continue
      while IFS= read -r url; do
        host="$(_agent_proxy_extract_host "${url}")"
        [[ -n "${host}" ]] && raw_items+=("${host}")
      done < <(jq -r '.mcpServers // {} | to_entries[]? | .value.url // empty' "${json_file}" 2>/dev/null)
    done
  fi

  # 3. Extract HTTP MCP server hosts from rendered Codex config.toml ([mcp_servers.*] sections only)
  local codex_toml="${HOME}/.codex/config.toml"
  if [[ -f "${codex_toml}" ]]; then
    while IFS= read -r url; do
      host="$(_agent_proxy_extract_host "${url}")"
      [[ -n "${host}" ]] && raw_items+=("${host}")
    done < <(
      awk '
        /^\[mcp_servers\./ { in_mcp = 1; next }
        /^\[/ { in_mcp = 0 }
        in_mcp && /^[[:space:]]*url[[:space:]]*=/ {
          sub(/^[[:space:]]*url[[:space:]]*=[[:space:]]*"/, "")
          sub(/".*$/, "")
          print
        }
      ' "${codex_toml}" 2>/dev/null
    )
  fi

  # Deduplicate while preserving order
  local seen=","
  local out=""
  for item in "${raw_items[@]}"; do
    [[ -n "${item}" ]] || continue
    if [[ "${seen}" != *",${item},"* ]]; then
      seen="${seen}${item},"
      if [[ -z "${out}" ]]; then
        out="${item}"
      else
        out="${out},${item}"
      fi
    fi
  done
  printf '%s\n' "${out}"
}

# Emits a JSON object of CA-trust env vars for the CA files that actually exist
# ("{}" when none), so a missing llm-log install never injects dangling paths.
_agent_proxy_ca_json() {
  local cert="" bundle=""
  [[ -f "${AGENT_PROXY_CA_CERT}" ]] && cert="${AGENT_PROXY_CA_CERT}"
  [[ -f "${AGENT_PROXY_CA_BUNDLE}" ]] && bundle="${AGENT_PROXY_CA_BUNDLE}"
  jq -n --arg cert "${cert}" --arg bundle "${bundle}" '
    (if $cert != "" then {NODE_EXTRA_CA_CERTS: $cert} else {} end)
    + (if $bundle != "" then {SSL_CERT_FILE: $bundle, REQUESTS_CA_BUNDLE: $bundle, CURL_CA_BUNDLE: $bundle} else {} end)
  '
}

_agent_proxy_read_state() {
  local key="${1}"
  [[ -f "${AGENT_PROXY_STATE_FILE}" ]] || return 1
  grep -E "^${key}=" "${AGENT_PROXY_STATE_FILE}" 2>/dev/null \
    | head -n 1 \
    | cut -d'=' -f2-
}

_agent_proxy_update_claude_json() {
  local mode="${1}"
  local proxy_url="${2:-}"
  local no_proxy="${3:-}"
  local claude_file="${HOME}/.claude/settings.json"

  [[ -e "${claude_file}" ]] || return 0
  if [[ -L "${claude_file}" ]]; then
    echo "ℹ️  Skipping ~/.claude/settings.json direct edit (currently a symlink; run 'make deploy' once to materialize it). Shell & Zed ACP wrappers are active."
    return 0
  fi
  if ! command -v jq >/dev/null 2>&1; then
    echo "Error: jq is required to update ${claude_file}." >&2
    return 1
  fi

  local tmp_file
  tmp_file="$(mktemp "${HOME}/.claude/settings.json.tmp.XXXXXX")" || return 1
  chmod 600 "${tmp_file}"

  if [[ "${mode}" == "on" ]]; then
    local ca_json
    ca_json="$(_agent_proxy_ca_json)" || { rm -f "${tmp_file}"; return 1; }
    if ! jq --arg proxy "${proxy_url}" --arg no_proxy "${no_proxy}" --argjson ca "${ca_json}" '
      .env = ((.env // {}) + {
        HTTP_PROXY: $proxy,
        HTTPS_PROXY: $proxy,
        NO_PROXY: $no_proxy,
        http_proxy: $proxy,
        https_proxy: $proxy,
        no_proxy: $no_proxy
      } + $ca)
    ' "${claude_file}" > "${tmp_file}"; then
      rm -f "${tmp_file}"
      return 1
    fi
  else
    # CA vars are removed only when they point at the llm-log CA, so a user's
    # own NODE_EXTRA_CA_CERTS etc. are never touched.
    if ! jq --arg cert "${AGENT_PROXY_CA_CERT}" --arg bundle "${AGENT_PROXY_CA_BUNDLE}" '
      if (.env | type) == "object" then
        .env |= del(.HTTP_PROXY, .HTTPS_PROXY, .NO_PROXY, .http_proxy, .https_proxy, .no_proxy)
        | .env |= with_entries(select(.value != $cert and .value != $bundle))
      else . end
    ' "${claude_file}" > "${tmp_file}"; then
      rm -f "${tmp_file}"
      return 1
    fi
  fi

  mv -f "${tmp_file}" "${claude_file}"
}

_agent_proxy_update_codex_env() {
  local mode="${1}"
  local proxy_url="${2:-}"
  local no_proxy="${3:-}"
  local codex_dir="${HOME}/.codex"
  local codex_env="${codex_dir}/.env"

  mkdir -p "${codex_dir}"
  local tmp_file
  tmp_file="$(mktemp "${codex_dir}/.env.tmp.XXXXXX")" || return 1
  chmod 600 "${tmp_file}"

  if [[ -f "${codex_env}" ]]; then
    awk -v b="${AGENT_PROXY_CODEX_BEGIN}" -v e="${AGENT_PROXY_CODEX_END}" '
      $0 == b { skip = 1; next }
      $0 == e { skip = 0; next }
      !skip { print }
    ' "${codex_env}" > "${tmp_file}"
  fi

  if [[ "${mode}" == "on" ]]; then
    {
      printf '%s\n' "${AGENT_PROXY_CODEX_BEGIN}"
      printf 'HTTP_PROXY="%s"\n' "${proxy_url}"
      printf 'HTTPS_PROXY="%s"\n' "${proxy_url}"
      printf 'NO_PROXY="%s"\n' "${no_proxy}"
      printf 'http_proxy="%s"\n' "${proxy_url}"
      printf 'https_proxy="%s"\n' "${proxy_url}"
      printf 'no_proxy="%s"\n' "${no_proxy}"
      if [[ -f "${AGENT_PROXY_CA_CERT}" ]]; then
        printf 'NODE_EXTRA_CA_CERTS="%s"\n' "${AGENT_PROXY_CA_CERT}"
      fi
      if [[ -f "${AGENT_PROXY_CA_BUNDLE}" ]]; then
        printf 'SSL_CERT_FILE="%s"\n' "${AGENT_PROXY_CA_BUNDLE}"
        printf 'REQUESTS_CA_BUNDLE="%s"\n' "${AGENT_PROXY_CA_BUNDLE}"
        printf 'CURL_CA_BUNDLE="%s"\n' "${AGENT_PROXY_CA_BUNDLE}"
      fi
      printf '%s\n' "${AGENT_PROXY_CODEX_END}"
    } >> "${tmp_file}"
  fi

  if [[ -s "${tmp_file}" ]] && grep -q '[^[:space:]]' "${tmp_file}"; then
    mv -f "${tmp_file}" "${codex_env}"
  else
    rm -f "${tmp_file}" "${codex_env}"
  fi
}

_agent_proxy_update_zed_json() {
  local mode="${1}"
  local proxy_url="${2:-}"
  local no_proxy="${3:-}"
  local zed_file="${HOME}/.config/zed/settings.json"

  [[ -f "${zed_file}" && ! -L "${zed_file}" ]] || return 0
  if ! command -v jq >/dev/null 2>&1; then
    echo "Error: jq is required to update ${zed_file}." >&2
    return 1
  fi

  local tmp_file
  tmp_file="$(mktemp "${HOME}/.config/zed/settings.json.tmp.XXXXXX")" || return 1
  chmod 600 "${tmp_file}"

  # Preserve leading JSONC // header lines
  grep -E '^[[:space:]]*//' "${zed_file}" > "${tmp_file}" 2>/dev/null || true

  if [[ "${mode}" == "on" ]]; then
    local ca_json
    ca_json="$(_agent_proxy_ca_json)" || { rm -f "${tmp_file}"; return 1; }
    if ! sed '/^[[:space:]]*\/\//d' "${zed_file}" | jq --arg proxy "${proxy_url}" --arg no_proxy "${no_proxy}" --argjson ca "${ca_json}" '
      .proxy = $proxy
      | if (.agent_servers | type) == "object" then
          .agent_servers |= with_entries(
            .value.env = ((.value.env // {}) + {
              HTTP_PROXY: $proxy,
              HTTPS_PROXY: $proxy,
              NO_PROXY: $no_proxy,
              http_proxy: $proxy,
              https_proxy: $proxy,
              no_proxy: $no_proxy
            } + $ca)
          )
        else . end
    ' >> "${tmp_file}"; then
      rm -f "${tmp_file}"
      return 1
    fi
  else
    if ! sed '/^[[:space:]]*\/\//d' "${zed_file}" | jq --arg cert "${AGENT_PROXY_CA_CERT}" --arg bundle "${AGENT_PROXY_CA_BUNDLE}" '
      .proxy = ""
      | if (.agent_servers | type) == "object" then
          .agent_servers |= with_entries(
            if (.value.env | type) == "object" then
              .value.env |= del(.HTTP_PROXY, .HTTPS_PROXY, .NO_PROXY, .http_proxy, .https_proxy, .no_proxy)
              | .value.env |= with_entries(select(.value != $cert and .value != $bundle))
              | if (.value.env | length) == 0 then del(.value.env) else . end
            else . end
          )
        else . end
    ' >> "${tmp_file}"; then
      rm -f "${tmp_file}"
      return 1
    fi
  fi

  mv -f "${tmp_file}" "${zed_file}"
}

_agent_proxy_validate_url() {
  local candidate="${1:-}"
  if [[ -z "${candidate}" ]]; then
    return 1
  fi
  if [[ "${candidate}" != *"://"* ]]; then
    candidate="${AGENT_PROXY_DEFAULT_SCHEME}://${candidate}"
  fi
  local url_re='^(http|https|socks5|socks5h)://[]A-Za-z0-9._:@%+[~-]+(:[0-9]{1,5})?/?$'
  if [[ ! "${candidate}" =~ ${url_re} ]]; then
    echo "Error: Invalid proxy URL '${candidate}'. Expected e.g. http://127.0.0.1:9922" >&2
    return 1
  fi
  printf '%s\n' "${candidate%/}"
}

proxy-on() {
  local raw_url="${1:-${AGENT_PROXY_URL:-${AGENT_PROXY_DEFAULT_URL}}}"
  local proxy_url
  proxy_url="$(_agent_proxy_validate_url "${raw_url}")" || return 1

  local no_proxy
  no_proxy="$(_agent_proxy_build_no_proxy)"

  mkdir -p "${AGENT_PROXY_STATE_DIR}"
  chmod 700 "${AGENT_PROXY_STATE_DIR}"
  local tmp_state
  tmp_state="$(mktemp "${AGENT_PROXY_STATE_DIR}/proxy.env.tmp.XXXXXX")" || return 1
  chmod 600 "${tmp_state}"
  {
    printf 'AGENT_PROXY_ENABLED=true\n'
    printf 'AGENT_PROXY_URL=%s\n' "${proxy_url}"
    printf 'AGENT_NO_PROXY=%s\n' "${no_proxy}"
  } > "${tmp_state}"
  mv -f "${tmp_state}" "${AGENT_PROXY_STATE_FILE}"

  _agent_proxy_update_claude_json "on" "${proxy_url}" "${no_proxy}" || return 1
  _agent_proxy_update_codex_env "on" "${proxy_url}" "${no_proxy}" || return 1
  _agent_proxy_update_zed_json "on" "${proxy_url}" "${no_proxy}" || return 1

  echo "🌐 Agent proxy ENABLED -> ${proxy_url} (Claude, Codex, Antigravity, Zed)."
  echo "   Bypassing proxy (MCPs & local): ${no_proxy}"
}

proxy-off() {
  rm -f "${AGENT_PROXY_STATE_FILE}"
  _agent_proxy_update_claude_json "off" || return 1
  _agent_proxy_update_codex_env "off" || return 1
  _agent_proxy_update_zed_json "off" || return 1
  echo "🔌 Agent proxy DISABLED across Claude, Codex, Antigravity, and Zed."
}

proxy-status() {
  local enabled
  enabled="$(_agent_proxy_read_state "AGENT_PROXY_ENABLED" || true)"
  if [[ "${enabled}" == "true" ]]; then
    local proxy_url no_proxy
    proxy_url="$(_agent_proxy_read_state "AGENT_PROXY_URL" || true)"
    no_proxy="$(_agent_proxy_read_state "AGENT_NO_PROXY" || true)"
    echo "🌐 Agent proxy: ENABLED"
    echo "   Proxy URL : ${proxy_url}"
    echo "   NO_PROXY  : ${no_proxy}"
  else
    echo "🔌 Agent proxy: DISABLED"
  fi
}

_agent_proxy_reapply_if_enabled() {
  local enabled
  enabled="$(_agent_proxy_read_state "AGENT_PROXY_ENABLED" || true)"
  [[ "${enabled}" == "true" ]] || return 0
  local proxy_url
  proxy_url="$(_agent_proxy_read_state "AGENT_PROXY_URL" || true)"
  [[ -n "${proxy_url}" ]] || return 0
  local no_proxy
  no_proxy="$(_agent_proxy_build_no_proxy)"
  _agent_proxy_update_claude_json "on" "${proxy_url}" "${no_proxy}"
  _agent_proxy_update_codex_env "on" "${proxy_url}" "${no_proxy}"
  _agent_proxy_update_zed_json "on" "${proxy_url}" "${no_proxy}"
}

_agent_run_with_proxy() {
  local tool_bin="${1}"
  shift
  local enabled
  enabled="$(_agent_proxy_read_state "AGENT_PROXY_ENABLED" || true)"
  if [[ "${enabled}" == "true" ]]; then
    local proxy_url no_proxy
    proxy_url="$(_agent_proxy_read_state "AGENT_PROXY_URL" || true)"
    no_proxy="$(_agent_proxy_read_state "AGENT_NO_PROXY" || true)"
    if [[ -n "${proxy_url}" ]]; then
      # CA vars are passed as env(1) assignments so only the child process sees them.
      local ca_env=()
      [[ -f "${AGENT_PROXY_CA_CERT}" ]] && ca_env+=("NODE_EXTRA_CA_CERTS=${AGENT_PROXY_CA_CERT}")
      if [[ -f "${AGENT_PROXY_CA_BUNDLE}" ]]; then
        ca_env+=("SSL_CERT_FILE=${AGENT_PROXY_CA_BUNDLE}" "REQUESTS_CA_BUNDLE=${AGENT_PROXY_CA_BUNDLE}" "CURL_CA_BUNDLE=${AGENT_PROXY_CA_BUNDLE}")
      fi
      HTTP_PROXY="${proxy_url}" \
      HTTPS_PROXY="${proxy_url}" \
      NO_PROXY="${no_proxy}" \
      http_proxy="${proxy_url}" \
      https_proxy="${proxy_url}" \
      no_proxy="${no_proxy}" \
      command env "${ca_env[@]}" "${tool_bin}" "$@"
      return $?
    fi
  fi
  command "${tool_bin}" "$@"
}

_agent_run_zed_with_no_proxy() {
  local enabled
  enabled="$(_agent_proxy_read_state "AGENT_PROXY_ENABLED" || true)"
  if [[ "${enabled}" == "true" ]]; then
    local no_proxy
    no_proxy="$(_agent_proxy_read_state "AGENT_NO_PROXY" || true)"
    NO_PROXY="${no_proxy}" no_proxy="${no_proxy}" command zed "$@"
    return $?
  fi
  command zed "$@"
}

if _agent_proxy_is_sourced; then
  claude()      { _agent_run_with_proxy claude "$@"; }
  codex()       { _agent_run_with_proxy codex "$@"; }
  agy()         { _agent_run_with_proxy agy "$@"; }
  gemini()      { _agent_run_with_proxy gemini "$@"; }
  antigravity() { _agent_run_with_proxy antigravity "$@"; }
  zed()         { _agent_run_zed_with_no_proxy "$@"; }
else
  case "${1:-status}" in
    on)     shift; proxy-on "$@" ;;
    off)    proxy-off ;;
    status) proxy-status ;;
    apply)  _agent_proxy_reapply_if_enabled ;;
    *)      echo "Usage: ${0} {on [proxy_url]|off|status|apply} (or source this file for proxy-on / proxy-off / proxy-status)" >&2; exit 1 ;;
  esac
fi
