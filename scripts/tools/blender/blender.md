# Blender MCP

Use Blender MCP only when the user explicitly requests it. Codex launches the
upstream [MCP for Blender](https://pypi.org/project/mcp-for-blender/) server over
stdio. The server talks to the Blender add-on on `127.0.0.1:9876`. That port
speaks the add-on's socket protocol, not HTTP.

## Local setup

Install `mcp-for-blender` in the Python environment Codex will use and enable
the matching add-on in Blender. Leave **Auto-Start Server** off. Configure
`blender` in your local Codex `config.toml`, not in the repository:

```toml
[mcp_servers.blender]
enabled = false
command = "python"
args = ["-m", "blender_mcp", "--host", "127.0.0.1", "--port", "9876"]
env = { BLENDER_MCP_DISABLE_TELEMETRY = "1" }
tool_timeout_sec = 200
```

Use an absolute Python executable path locally if Codex resolves a different
interpreter. `codex mcp get blender` should show stdio and disabled by default.

## Working session

1. In Blender's 3D Viewport, open the sidebar with **N** and choose **MCP for
   Blender → Connect to MCP server**. Confirm the panel shows localhost:9876.
2. Enable `blender` for the requested session only. For the CLI, launch
   `codex -c mcp_servers.blender.enabled=true`. If tools aren't available in
   the current chat, use a temporary stdio MCP client with the configured
   command, arguments, and environment rather than enabling Blender globally.
3. Call `get_addon_status` to check the Blender version and protocol match.
   Tool discovery alone does not confirm a live connection.
4. Inspect the scene with `get_scene_info` and `look`. Use `execute_blender_code`
   for focused, rerunnable Python changes. Verify the result visually and with
   `get_scene_info` using `fields=["details", "topology"]` for meshes.
5. When finished, disconnect any connection you started and restore the prior
   enabled state. Leave an existing user connection as you found it.
