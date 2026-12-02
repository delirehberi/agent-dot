{
  "mcpServers": {
    "bitig": {
      "type": "http",
      "url": "${BITIG_MCP_URL}",
      "headers": {
        "Authorization": "Bearer ${BITIG_API_TOKEN}"
      }
    },
    "headroom": {
      "type": "stdio",
      "command": "${HEADROOM_BIN}",
      "args": [
        "mcp",
        "serve"
      ],
      "env": {
        "HTTP_PROXY": "",
        "HTTPS_PROXY": "",
        "ALL_PROXY": "",
        "http_proxy": "",
        "https_proxy": "",
        "all_proxy": ""
      }
    },
    "blender": {
      "type": "stdio",
      "command": "${BLENDER_MCP_UVX_BIN}",
      "args": [
        "blender-mcp"
      ],
      "env": {
        "HTTP_PROXY": "",
        "HTTPS_PROXY": "",
        "ALL_PROXY": "",
        "http_proxy": "",
        "https_proxy": "",
        "all_proxy": ""
      }
    }
  }
}
