_: {
  flake.homeModules.codexConfig = {dfRoot, ...}: {
    xdg.configFile."codex" = {
      source = dfRoot + /codex;
      recursive = true;
    };
  };
}
