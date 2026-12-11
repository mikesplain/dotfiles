{ lib, ... }:
let
  inherit (lib) mkOption types;
in
{
  # Settings that machine-local modules in local.d/ extend. Public defaults live
  # in the tracked modules; work accounts, emails and keys belong in local.d/.
  options.dotfiles = {
    github = {
      defaultAccount = mkOption {
        type = types.str;
        description = "GitHub CLI account used for github.com unless an organization overrides it.";
      };
      organizationAccounts = mkOption {
        type = types.attrsOf types.str;
        default = { };
        example = {
          my-company = "me_company";
        };
        description = "GitHub CLI account to authenticate with, per organization.";
      };
    };

    git.identities = mkOption {
      default = { };
      description = "Commit identities, selected by the GitHub organization of a repository's remote.";
      type = types.attrsOf (
        types.submodule {
          options = {
            email = mkOption { type = types.str; };
            signingKey = mkOption {
              type = types.str;
              description = "Public SSH signing key held in 1Password, e.g. \"ssh-ed25519 AAAA...\".";
            };
            organizations = mkOption {
              type = types.listOf types.str;
              description = "GitHub organizations or users whose repositories use this identity.";
            };
          };
        }
      );
    };

    onePassword.sshKeys = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "1Password items (in the Private vault) served by the SSH agent.";
    };
  };
}
