{
  inputs,
  pkgs,
  lib,
  ...
}:
let
  # GitHub accounts. Repositories authenticate over HTTPS with tokens from the
  # GitHub CLI (`gh auth login` once per account); the credential username
  # selects which account's token is used.
  personalAccount = "mikesplain";
  managedAccount = "msplain_cisco";

  # Git credential helper that returns the stored `gh` token for the requested
  # username. `gh auth git-credential` only serves the active account, which
  # would push to every organization as whichever account was switched to last.
  ghCredential = pkgs.writeShellScript "git-credential-gh-account" ''
    [ "$1" = get ] || exit 0
    user=${personalAccount}
    while IFS='=' read -r key value; do
      [ -z "$key" ] && break
      [ "$key" = username ] && user="$value"
    done
    PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
    token=$(gh auth token --hostname github.com --user "$user" 2>/dev/null) || exit 0
    printf 'username=%s\npassword=%s\n' "$user" "$token"
  '';

  # Commits are signed with SSH keys held in 1Password. Public keys only; the
  # private halves never leave the 1Password agent.
  signingKeys = {
    personal = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGvzmRdlx7fXEkn/ItH+xiwQc2jv/wkOJFLCOzPjzbLH";
    work = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIN6W4zbb1kZzQOu1ih0nySzLebb2EUp+XpV0a1lkNRiC";
  };

  identity = email: key: {
    user = {
      inherit email;
      signingkey = "key::${key}";
    };
    commit.gpgsign = true;
  };

  # includeIf matches stored remote URLs before insteadOf rewrites them, so
  # cover the HTTPS form and pasted SSH forms of each organization.
  githubIncludes =
    contents: organizations:
    lib.concatMap (
      organization:
      map
        (prefix: {
          condition = "hasconfig:remote.*.url:${prefix}${organization}/**";
          inherit contents;
        })
        [
          "https://github.com/"
          "git@github.com:"
          "ssh://git@github.com/"
        ]
    ) organizations;
in
{
  programs.git = {
    enable = true;
    lfs.enable = true;
    signing.format = null;

    settings = {
      user = {
        name = "Mike Splain";
        email = "mike.splain@gmail.com";
      };

      alias = {
        # Print the name of the current upstream tracking branch.
        upstream = "!git config --get branch.$(git current-branch).remote || echo origin";
        # Cherry-pick a commit with your signature.
        sign = "cherry-pick --signoff";
        # Create a pull request on GitHub using the `gh` command.
        pull-request = "!gh pr create -w";
        # Push the current branch upstream to origin using the same branch
        # name for the remote branch.
        upstream-current-branch = "!git push --set-upstream origin $(git current-branch)";
        # Upstream the current branch to origin and create a pull request
        # on GitHub.
        upstream-and-pull-request = "!git upstream-current-branch && git pull-request";
        # Push the current branch and set it as the default upstream branch.
        push-and-set-upstream = "push --set-upstream";
        # Show the commit log with a prettier, clearer history.
        pretty-one-line-log = "log --graph --oneline --decorate";
        # Checkout the main branch and update it.
        pull-main = "!git checkout main && git pull";
        # Shortcut to above
        main = "!git pull-main";
        # Checkout the master branch and update it.
        pull-master = "!git checkout master && git pull";
        # Shortcut to above
        master = "!git pull-master";
        # Checkout the develop branch and update it.
        pull-develop = "!git checkout develop && git pull";
        # Shortcut to above
        develop = "!git pull-develop";
        # Create a new branch by checking out another branch.
        checkout-as-new-branch = "checkout -b";
        # Print the name of the current branch.
        current-branch = "symbolic-ref --short HEAD";

        ## Shortened 'New' Commands
        work-in-progress = "commit -a -m 'WIP'";
        wip = "!git work-in-progress";
        pr = "!git upstream-and-pull-request";
        up = "!git upstream-current-branch";
        l = "!git pretty-one-line-log || true";
        b = "!git checkout-as-new-branch";

        ## Shortened Existing Commands
        p = "pull";
        s = "status --short --branch";
      };

      github.user = ("mike.splain@gmail.com");
      gist.browse = true;
      push = {
        default = "simple";
        autoSetupRemote = true;
      };
      fetch.prune = "1";
      rerere.enabled = true;
      core = {
        mergeoptions = "--no-edit";
        editor = "nvim";
        pager = "hunk pager";
      };
      pager = {
        blame = "hunk pager";
        diff = "hunk pager";
        log = "hunk pager";
        show = "hunk pager";
      };
      help.autocorrect = 1;
      diff.colorMoved = "default";
      merge.conflictstyle = "diff3";
      # mergetool = {
      #   prompt = false;
      #   keepBackup = false;
      #   keepTemporaries = false;
      # };
      apply.whitespace = "fix";
      rebase = {
        autosquash = true;
        autoStash = true;
      };
      hub.protocol = "https";
      # All GitHub traffic uses HTTPS so `gh` tokens authenticate it. Pasted SSH
      # URLs are rewritten; scripts/migrate-git-remotes.sh converts old remotes.
      url."https://github.com/".insteadOf = [
        "git@github.com:"
        "ssh://git@github.com/"
      ];
      credential = {
        "https://github.com" = {
          # Reset inherited helpers (osxkeychain) so stale tokens are never used.
          helper = [
            ""
            "${ghCredential}"
          ];
          username = personalAccount;
        };
        "https://gist.github.com" = {
          helper = [
            ""
            "${ghCredential}"
          ];
          username = personalAccount;
        };
        "https://github.com/cisco-aispg".username = managedAccount;
      };
      gpg = {
        format = "ssh";
        ssh.program =
          if pkgs.stdenv.isDarwin then
            "/Applications/1Password.app/Contents/MacOS/op-ssh-sign"
          else
            "/opt/1Password/op-ssh-sign";
      };
      commit.verbose = true;
      pull.rebase = true;

      color = {
        ui = true;
        "diff-highlight" = {
          oldNormal = "red bold";
          oldHighlight = "red bold 52";
          newNormal = "green bold";
          newHighlight = "green bold 22";
        };

        diff = {
          meta = "11";
          frag = "magenta bold";
          func = "146 bold";
          commit = "yellow bold";
          old = "red bold";
          new = "green bold";
          whitespace = "red reverse";
        };
      };
    };

    ignores = [
      "*.rej"
      "*.swp"
      "*~"
      ".DS_Store"
    ];

    includes = [
      { path = "~/.additional_gitconfig"; }
    ]
    ++ githubIncludes (identity "mike.splain@gmail.com" signingKeys.personal) [
      personalAccount
      "kubernetes"
      "homebrew"
    ]
    ++ githubIncludes (identity "msplain@cisco.com" signingKeys.work) [
      "RobustIntelligence"
      "cisco-sbg"
      "cisco-aispg"
    ];
  };

  xdg.configFile."hunk/config.toml".text = ''
    theme = "graphite"
    mode = "auto"
    exclude_untracked = false
    line_numbers = true
    wrap_lines = false
  '';

  # gitui is now installed via Homebrew (see darwin/homebrew.nix)
}
