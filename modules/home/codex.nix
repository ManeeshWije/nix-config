_: {
  flake.homeModules.codexConfig = {dfRoot, ...}: {
    home.file.".codex/config.toml".source = dfRoot + /codex/config.toml;
  };
}
