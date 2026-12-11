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

4. Optionally set a private default target on each machine so the `switch` shell helper can stay host-agnostic:

   ```bash
   cp darwin/local-flake-target.example darwin/local-flake-target
   $EDITOR darwin/local-flake-target
   ```

5. For day-to-day updates after the initial activation:

   ```bash
   switch
   ```

   You can also continue to use `darwin-rebuild switch --flake .#darwin-arm64` explicitly.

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

## GitHub Authentication and Signing

Git talks to GitHub over HTTPS using tokens stored by the GitHub CLI. Log in
once per account: `gh auth login` as `mikesplain` (personal, `cisco-sbg`,
`RobustIntelligence`) and as `msplain_cisco` (`cisco-aispg`). `home/git.nix`
picks the account per organization, so the active `gh` account does not matter.

Commits are signed with SSH keys held in 1Password (`op-ssh-sign`). The public
keys and the email for each organization live in `home/git.nix`; to rotate a
key, replace it in 1Password, update `signingKeys`, and upload the new public
key with `gh ssh-key add --type signing` on each account that uses it.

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
