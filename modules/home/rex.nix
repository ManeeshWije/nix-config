{inputs, ...}: {
  flake.homeModules.rex = {pkgs, ...}: {
    imports = [inputs.rex.homeManagerModules.default];

    programs.rex.enable = true;

    # Install Rex's SSH terminal-type fallback through Home Manager.
    programs.ssh = {
      enable = true;
      enableDefaultConfig = false;
    };

    # On macOS the Rex app manages its own server.
    services.rex.enable = pkgs.stdenv.hostPlatform.isLinux;
  };
}
