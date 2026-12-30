model = "gpt-5.5"
model_reasoning_effort = "low"

[plugins."canva@openai-curated"]
enabled = false

[plugins."figma@openai-curated"]
enabled = false

[features]
memories = false

[memories]
generate_memories = false
use_memories = false

# Define local Ollama provider (uses Ollama's built-in /v1/responses compatibility)
[model_providers.local_ollama]
name = "Local Ollama"
base_url = "http://localhost:11434/v1"
wire_api = "responses"

# Optional profile if you ever run `codex --profile local` in terminal
[profiles.local]
model_provider = "local_ollama"
model = "qwen2.5-coder:3b"

[mcp_servers.bitig]
url = "${BITIG_MCP_URL}"
http_headers = { Authorization = "Bearer ${BITIG_API_TOKEN}" }

[mcp_servers.headroom]
command = "${HEADROOM_BIN}"
args = ["mcp", "serve"]
env = { HTTP_PROXY = "", HTTPS_PROXY = "", ALL_PROXY = "", http_proxy = "", https_proxy = "", all_proxy = "" }

[mcp_servers.blender]
command = "${BLENDER_MCP_UVX_BIN}"
args = ["blender-mcp"]
env = { HTTP_PROXY = "", HTTPS_PROXY = "", ALL_PROXY = "", http_proxy = "", https_proxy = "", all_proxy = "" }

[mcp_servers.colab-mcp]
command = "${COLAB_MCP_UVX_BIN}"
args = ["git+https://github.com/googlecolab/colab-mcp@b85ab6ec5206e06fdd289ff4ff3f9c4ee767b422"]
startup_timeout_sec = 60
env = { HTTP_PROXY = "", HTTPS_PROXY = "", ALL_PROXY = "", http_proxy = "", https_proxy = "", all_proxy = "" }
