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
      "Library/Application Support/k9s/config.yaml".text =
        lib.replaceStrings [ "@HOME@" ] [ config.home.homeDirectory ]
          (builtins.readFile ../templates/k9s.config.yaml);
      "Library/Application Support/k9s/hotkeys.yaml".source = ../templates/k9s.hotkeys.yaml;

      # Keys served by the 1Password SSH agent (Private vault). GitHub
      # authentication uses `gh` tokens over HTTPS; git signing keys are listed
      # so op-ssh-sign can use them (see home/git.nix).
      ".config/1Password/ssh/agent.toml".text = lib.concatMapStrings (item: ''
        [[ssh-keys]]
        item = "${item}"
        vault = "Private"

      '') config.dotfiles.onePassword.sshKeys;
    };
  };

  # Personal SSH keys follow the git signing keys listed in home/git.nix.
  dotfiles.onePassword.sshKeys = lib.mkAfter [
    "Personal SSH Key"
    "Proxmox VM SSH Key"
  ];

  imports = [
    ./options.nix
    ./shell.nix
    ./tmux.nix
    ./programs.nix
    ./git.nix
    ./neovim.nix
  ];
}
