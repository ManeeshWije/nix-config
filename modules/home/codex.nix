_: {
  flake.homeModules.codexConfig = {pkgs, ...}: {
    home.file.".codex/config.toml".source =
      (pkgs.formats.toml {}).generate "config.toml" {
        tui = {
          vim_mode_default = true;
          keymap.global.open_agents = ["<" "shift-<"];
        };
      };
  };
}
