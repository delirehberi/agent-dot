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
    },
    "colab-mcp": {
      "type": "stdio",
      "command": "${COLAB_MCP_UVX_BIN}",
      "args": [
        "git+https://github.com/googlecolab/colab-mcp@b85ab6ec5206e06fdd289ff4ff3f9c4ee767b422"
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
