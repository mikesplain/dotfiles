# Mike Splain's Nix Dotfiles

[![Nix Test](https://github.com/mikesplain/dotfiles/actions/workflows/nix-test.yaml/badge.svg)](https://github.com/mikesplain/dotfiles/actions/workflows/nix-test.yaml)

Opinionated `nix-darwin` and Home Manager configuration for bringing a clean macOS install up to a reproducible workstation in one rebuild.

## Quick Start

1. Install Nix on macOS (if it is not already installed):

   ```bash
   sh <(curl -L https://nixos.org/nix/install)
   ```

2. Clone the dotfiles and enter the repository:

   ```bash
   git clone https://github.com/mikesplain/dotfiles.git ~/.dotfiles
   cd ~/.dotfiles
   ```

3. Perform the first system activation with the public flake target that matches your machine:

   ```bash
   nix run nix-darwin/master#darwin-rebuild --extra-experimental-features "nix-command flakes" -- switch --flake .#darwin-arm64
   ```

   Use `darwin-arm64` for Apple Silicon machines and `darwin-x86_64` for Intel machines.

4. Describe the machine and any private settings in the untracked `local.d/` directory:

   ```bash
   cp -R local.d.example local.d
   $EDITOR local.d/machine.nix
   ```

   See [Machine-Local Configuration](#machine-local-configuration).

5. For day-to-day updates after the initial activation, `switch` builds the `local` target from `local.d/`:

   ```bash
   switch                # this machine, from local.d/
   switch darwin-arm64   # a public target, still applying local.d/ modules
   ```

6. Drop into the development shell whenever you need project tooling (`nixfmt`, `prettier`, git hooks, etc.):

   ```bash
   nix develop
   ```

For first-time setups, `./bootstrap.sh` installs basic prerequisites before the Nix rebuild, while the flake handles all macOS and user configuration on subsequent runs.

## Project Layout

```
flake.nix             # Single entry point wiring hosts, Home Manager, and shared inputs
flake.lock            # Pinned flake inputs
darwin/               # macOS (nix-darwin) modules
  default.nix         # Base host configuration
  homebrew.nix        # Brew taps/casks (kept OS-specific)
home/                 # Home Manager modules (per-user programs, services, dotfiles)
  default.nix         # Aggregates user-level modules
  git.nix             # Git config: gh HTTPS auth, per-org identity and SSH signing
  programs.nix        # CLI and application enablement
  shell.nix           # Shell environment (zsh, completions)
  tmux.nix            # Tmux defaults and theme
local.d.example/       # Template for the untracked, machine-local local.d/
templates/            # Reusable text assets (k9s config)
scripts/              # One-off maintenance scripts
devshell.nix          # Development shell definition for contributors
bootstrap.sh          # Convenience script for bootstrapping fresh machines
```

## Everyday Commands

- `switch [target]` — Apply configuration changes using a private local default or an explicit public target.
- `darwin-rebuild switch --flake .#darwin-arm64` — Apply the Apple Silicon configuration explicitly.
- `darwin-rebuild switch --flake .#darwin-x86_64` — Apply the Intel configuration explicitly.
- `nix develop` — Enter the dev shell with formatters and pre-commit hooks configured.
- `pre-commit run --all-files` — Lint and format Nix and text assets to match CI.
- `nix flake update` — Refresh inputs and rewrite `flake.lock` when bumping dependencies.

## Rex

Run `switch` to install `rex-app` through Homebrew and have Home Manager link
[`home/rex/init.lua`](home/rex/init.lua) to `~/.config/rex/init.lua`. On first
activation, Home Manager backs up an existing regular file as `init.lua.backup`.
For later edits, change the repository copy, run `switch`, and run
`rex config reload` on the machine running the Rex server.

Home Manager also applies Rex preferences for appearance, terminal text size,
copy on select, smooth scrolling, toolbar visibility, and agent session naming.
Quit and reopen the Rex app after `switch` to load these preferences.

## Machine-Local Configuration

Anything private (machine names, work accounts, emails, keys) lives in
`local.d/`, which is gitignored. It is wired in as the `local` flake input:
the tracked `local.d.example/` is the default, and `switch` overrides it with
`--override-input local path:~/.dotfiles/local.d`.

```text
local.d/
  machine.nix        # { system, username, hostname? } for the `local` target
  home/*.nix         # Home Manager modules, loaded in name order
  darwin/*.nix       # nix-darwin modules, loaded in name order
```

Modules can set anything, plus the `dotfiles.*` options in `home/options.nix`
(extra GitHub accounts, commit identities, 1Password SSH agent items). See
`local.d.example/home/20-work.nix.example`. Keep a copy of `local.d/` somewhere
safe; it is not in git.

## GitHub Authentication and Signing

Git talks to GitHub over HTTPS using tokens stored by the GitHub CLI. Log in
with `gh auth login` once per account. The default account is set in
`home/git.nix`; organizations that need another account are mapped in
`dotfiles.github.organizationAccounts`, so the active `gh` account does not
matter.

Commits are signed with SSH keys held in 1Password (`op-ssh-sign`). Each
identity in `dotfiles.git.identities` has an email, a public signing key and
the organizations that use it. To rotate a key, replace it in 1Password, update
`signingKey`, and upload the new public key with
`gh ssh-key add --type signing` on each account that uses it.

Convert older SSH or alias remotes with `scripts/migrate-git-remotes.sh`
(dry run) and then `scripts/migrate-git-remotes.sh --apply`.

## Validation & Testing

- Run `switch` or `darwin-rebuild switch --flake .#<public-target>` after edits to confirm the macOS build succeeds.
- Use `nix flake check` to evaluate Home Manager modules on both `aarch64-darwin` and `x86_64-darwin`.
- Source the interactive shell with `zsh -vc "source ~/.zshrc"` to ensure the login environment stays clean.

## Troubleshooting

### Reinstall mount error

If you hit a mount error while reinstalling Nix, ensure `/sbin` is on your `PATH`:

```bash
export PATH="/sbin:${PATH}"
sh <(curl -L https://nixos.org/nix/install)
```

## Uninstallation

```bash
# Ensure nixpkgs is configured
nix-channel --add https://nixos.org/channels/nixpkgs-unstable
nix-channel --update

# Remove the nix-darwin configuration (may require multiple runs)
nix --extra-experimental-features "nix-command flakes" run nix-darwin#darwin-uninstaller

# Uninstall Nix itself
/nix/nix-installer uninstall

# Troubleshoot any disk access issues
/usr/sbin/diskutil
/bin/launchctl
```
