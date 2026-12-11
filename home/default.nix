{
  lib,
  user,
  system,
  config,
  pkgs,
  ...
}:
let
  inherit (lib) mkDefault;
in
{
  programs.home-manager.enable = true;

  home = {
    username = "${user.name}";
    homeDirectory = mkDefault "/home/${user.name}";
    stateVersion = "24.05";

    sessionVariables = {
      PAGER = "less";
      LESS = "-R";
      CLICOLOR = 1;
      EDITOR = "nvim";
    };

    sessionPath = [
      "$HOME/.local/bin"
    ];

    file = {
      "Library/Application Support/k9s/config.yaml".source = ../templates/k9s.config.yaml;
      "Library/Application Support/k9s/hotkeys.yaml".source = ../templates/k9s.hotkeys.yaml;

      # Keys served by the 1Password SSH agent. GitHub authentication uses `gh`
      # tokens over HTTPS; the git signing keys are listed so op-ssh-sign can use
      # them (see home/git.nix).
      ".config/1Password/ssh/agent.toml".text = ''
        # 1Password SSH agent configuration.

        # --- Git signing ---
        [[ssh-keys]]
        item = "Personal Git Signing"
        vault = "Private"

        [[ssh-keys]]
        item = "Cisco Git Signing Key"
        vault = "Private"

        # --- Other SSH keys ---
        [[ssh-keys]]
        item = "Personal SSH Key"
        vault = "Private"

        [[ssh-keys]]
        item = "Proxmox VM SSH Key"
        vault = "Private"
      '';
    };
  };

  imports = [
    ./shell.nix
    ./tmux.nix
    ./programs.nix
    ./git.nix
    ./neovim.nix
  ];
}
