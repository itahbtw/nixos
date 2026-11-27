_: {
  # Home Manager feature writing the OpenCode config (`~/.config/opencode/opencode.json`).
  # browse MCP server: drives the user's real Chromium browser (including
  # Helium) through its extension. Binary is managed by `browse install`.
  flake.modules.homeManager.opencode-providers =
    { config, ... }:
    {
      xdg.configFile."opencode/opencode.json" = {
        text = builtins.toJSON {
          "$schema" = "https://opencode.ai/config.json";
          mcp.servers.browse = {
            type = "local";
            command = [
              "${config.home.homeDirectory}/.local/bin/browse"
              "mcp"
            ];
          };
        };
        force = true;
      };
    };
}
