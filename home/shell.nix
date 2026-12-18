{ pkgs, ... }:
{
  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
    autocd = true;

    shellAliases = {
      ls = "eza -g";
      l = "eza -la";
      la = "l";
      ll = "l";
      cp = "cp -rv";
      mkdir = "mkdir -vp";
      df = "df -H";
      rm = "rm -iv";
      mv = "mv -iv";
      k = "kubectl";
      x = "kubectx";
      kx = "kubectx";
      kns = "kubens";
      tmux = "command tmux new-session -A -s main";
      ktmux = "command tmux new-session -d 'watch kubectl get nodes -L kops.k8s.io/instancegroup,node.kubernetes.io/instance-type' && command tmux split-window -h 'watch kubectl get pods --all-namespaces --sort-by {.metadata.namespace}' && command tmux split-window -v -t 1 && command tmux -2 attach-session -d";
      reload_tmux = "command tmux source-file $HOME/.config/tmux/tmux.conf";
      clear_dns_cache = "dscacheutil -flushcache && sudo killall -HUP mDNSResponder";
      gut = "git";
      cat = "bat";
      grep = "grep --color=auto";
      "..." = "../..";
      "...." = "../../..";
      "....." = "../../../..";
      "......" = "../../../../..";
      "......." = "../../../../../..";
      "cd ..." = "../..";
      "cd ...." = "../../..";
      "cd ....." = "../../../..";
      "cd ......" = "../../../../..";
      "cd ......." = "../../../../../..";
      "dot" = "cd $HOME/.dotfiles";
      "dotfiles" = "dot";
      update_flake_from_pr = "__flake_update_merge";
      c = "code .";
      # MCP credentials are loaded by codex-mcp-session-env, not by the CLI shell.
      codex = "command codex --yolo";
      cline = "set -a; source $HOME/.config/codex/.env; set +a; command npx kanban";
      opencode = "GITHUB_PAT_TOKEN=$(gh auth token) command opencode";
      o = "opencode";
    };

    sessionVariables = {
      SHELL = "${pkgs.zsh}/bin/zsh";
      LESS = "-R";
    };

    #ADD .TOOLVERSIONS SYSTEM TO THIS FILE!!!

    initContent = ''
            eval $(/run/current-system/sw/bin/brew shellenv)
            PATH="$(brew --prefix)/opt/python@3.14/libexec/bin:$PATH"

            # Explicitly set LESS variable
            export LESS="-R"

            autoload -U select-word-style
            select-word-style bash

            help() {
              cat <<'EOF'
      Custom commands (.dotfiles)

      High-level
        help                    Show this list
        dot, dotfiles           cd $HOME/.dotfiles
        switch [target]         darwin-rebuild switch --flake .#<target>
        update_flake_from_pr    Approve + merge latest successful flake update PR and pull
        c                       code .
        cline                   npx kanban with Codex env
        clear_dns_cache         Flush macOS DNS cache

      Git
        gut                     git
        __flake_update_merge    (internal) Merge latest successful flake update PR

      Navigation
        ...                     ../..
        ....                    ../../..
        .....                   ../../../..
        ......                  ../../../../..
        .......                 ../../../../../..
        cd ...                  ../..
        cd ....                 ../../..
        cd .....                ../../../..
        cd ......               ../../../../..
        cd .......              ../../../../../..

      Listing & file ops
        ls                      eza -g
        l, la, ll               eza -la
        cat                     bat
        grep                    grep --color=auto
        cp                      cp -rv
        mv                      mv -iv
        rm                      rm -iv
        mkdir                   mkdir -vp
        df                      df -H

      Kubernetes
        k                       kubectl
        x, kx                   kubectx
        kns                     kubens
        ktmux                   tmux layout for cluster watches
        enable_k9s_node_shell   Enable nodeShell in k9s configs

      Terminal
        clear-screen-and-scrollback  Clear screen + scrollback (Ctrl+L)

      Tmux
        tmux                    Create or attach to the main session
        command tmux <args>     Run other tmux commands without the alias
        C-b w                   Open window selector
        reload_tmux             Reload ~/.config/tmux/tmux.conf

      Utilities (Home Manager + Flake)
        bat, coreutils, curl, direnv, eza, fd, fzf, git, hunk, jq, kubectx,
        nixfmt, ripgrep, starship, tree, wget, zoxide
      EOF
            }

             # Case-insensitive completion (matches both ways)
             zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'

            bindkey "\e[1;3D" backward-word     # ⌥←
            bindkey "\e[1;3C" forward-word      # ⌥→
            bindkey "^[[1;9D" beginning-of-line # cmd+←
            bindkey "^[[1;9C" end-of-line       # cmd+→
            bindkey "^[[3~" delete-char         # delete key
            bindkey "^[[3;3~" delete-word        # delete key

            export SSH_AUTH_SOCK=~/Library/Group\ Containers/2BUA8C4S2C.com.1password/t/agent.sock

            eval "$(mise activate zsh)"

            # Switch to the current flake. With no target, uses the machine-local
            # configuration in ~/.dotfiles/local.d (see local.d.example/).
            switch() {
              local repo_dir="$HOME/.dotfiles"
              local target="''${1:-local}"
              local -a flags=()
              if [[ -d "$repo_dir/local.d" ]]; then
                flags+=(--override-input local "path:$repo_dir/local.d")
              elif [[ "$target" == local ]]; then
                echo "No $repo_dir/local.d; copy local.d.example or pass a target like 'switch darwin-arm64'." >&2
                return 1
              fi
              sudo darwin-rebuild switch --flake "$repo_dir#''${target}" "''${flags[@]}"
            }

            # Approve + merge latest successful flake update PR and pull locally.
            __flake_update_merge() {
              local workflow="flake-update.yaml"
              local repo_dir="$HOME/.dotfiles"
              local pr_arg="$1"

              if [[ ! -d "$repo_dir/.git" ]]; then
                echo "dotfiles repo not found at $repo_dir" >&2
                return 1
              fi

              if ! command -v gh >/dev/null 2>&1; then
                echo "gh CLI is not available" >&2
                return 1
              fi

              (
                cd "$repo_dir" || exit 1
                export GH_REPO=mikesplain/dotfiles

                if ! gh auth switch --user mikesplain; then
                  echo "Failed to switch gh auth to mikesplain" >&2
                  exit 1
                fi

                local run_fields
                if ! run_fields=$(gh run list --workflow "$workflow" --limit 1 --json status,conclusion,headBranch,url --jq 'if length == 0 then "" else .[0] | "\(.status)\t\(.conclusion)\t\(.headBranch)\t\(.url)" end'); then
                  echo "Failed to list runs for $workflow" >&2
                  exit 1
                fi
                if [[ -z "$run_fields" ]]; then
                  echo "No runs found for $workflow" >&2
                  exit 1
                fi

                local run_status run_conclusion run_branch run_url
                IFS=$'\t' read -r run_status run_conclusion run_branch run_url <<< "$run_fields"

                if [[ "$run_status" != "completed" || "$run_conclusion" != "success" ]]; then
                  echo "Latest run is not successful: $run_status/$run_conclusion ($run_url)" >&2
                  exit 1
                fi

                local default_branch
                default_branch=$(git symbolic-ref refs/remotes/origin/HEAD 2>/dev/null | sed 's@^refs/remotes/origin/@@')
                if [[ -z "$default_branch" ]]; then
                  default_branch="main"
                fi

                local pr_fields=""
                if [[ -n "$pr_arg" ]]; then
                  if [[ "$pr_arg" == <-> ]]; then
                    if ! pr_fields=$(gh pr view "$pr_arg" --json number,url,state --jq 'select(.state == "OPEN") | "\(.number)\t\(.url)"'); then
                      echo "Failed to read PR $pr_arg" >&2
                      exit 1
                    fi
                  else
                    if ! pr_fields=$(gh pr list --state open --head "$pr_arg" --json number,url,isCrossRepository --jq 'map(select(.isCrossRepository == false)) | .[0] | select(. != null) | "\(.number)\t\(.url)"'); then
                      echo "Failed to list PRs for branch $pr_arg" >&2
                      exit 1
                    fi
                  fi
                  if [[ -z "$pr_fields" ]]; then
                    echo "No open PR found for selector $pr_arg" >&2
                    exit 1
                  fi
                elif [[ "$run_branch" != "$default_branch" ]]; then
                  if ! pr_fields=$(gh pr list --state open --head "$run_branch" --json number,url,isCrossRepository --jq 'map(select(.isCrossRepository == false)) | .[0] | select(. != null) | "\(.number)\t\(.url)"'); then
                    echo "Failed to list PRs for branch $run_branch" >&2
                    exit 1
                  fi
                fi

                local pr_number pr_url
                if [[ -n "$pr_fields" ]]; then
                  IFS=$'\t' read -r pr_number pr_url <<< "$pr_fields"
                else
                  local pr_list
                  if ! pr_list=$(gh pr list --state open --limit 50 --json number,url,title,headRefName,isCrossRepository --jq '.[] | select(.isCrossRepository == false) | "\(.number)\t\(.url)\t\(.title)\t\(.headRefName)"'); then
                    echo "Failed to list open PRs" >&2
                    exit 1
                  fi
                  if [[ -z "$pr_list" ]]; then
                    echo "No open PRs from $GH_REPO found" >&2
                    exit 1
                  fi

                  local -a candidates candidate_urls candidate_titles candidate_heads
                  local pr_number_item pr_url_item pr_title_item pr_head_item
                  while IFS=$'\t' read -r pr_number_item pr_url_item pr_title_item pr_head_item; do
                    local files
                    if ! files=$(gh pr view "$pr_number_item" --json files --jq '.files[].path'); then
                      echo "Failed to read files for PR $pr_number_item" >&2
                      exit 1
                    fi
                    if echo "$files" | grep -Fxq "flake.lock"; then
                      candidates+=("$pr_number_item")
                      candidate_urls+=("$pr_url_item")
                      candidate_titles+=("$pr_title_item")
                      candidate_heads+=("$pr_head_item")
                    fi
                  done <<< "$pr_list"

                  local candidate_count=$#candidates
                  if [[ "$candidate_count" -eq 0 ]]; then
                    echo "No open PRs updating flake.lock found" >&2
                    exit 1
                  fi
                  if [[ "$candidate_count" -gt 1 ]]; then
                    echo "Multiple open PRs update flake.lock; pass a PR number to merge:" >&2
                    local i=1
                    while [[ "$i" -le "$candidate_count" ]]; do
                      echo "#$candidates[$i] $candidate_titles[$i] ($candidate_heads[$i]) $candidate_urls[$i]" >&2
                      i=$((i + 1))
                    done
                    exit 1
                  fi

                  pr_number=$candidates[1]
                  pr_url=$candidate_urls[1]
                fi

                if [[ -z "$pr_number" ]]; then
                  echo "No open PR matched the flake update criteria" >&2
                  exit 1
                fi

                local pr_checks pr_head total_checks failing_checks
                if ! pr_checks=$(gh pr view "$pr_number" --json state,isCrossRepository,headRefOid,statusCheckRollup --jq '
                  select(.state == "OPEN" and .isCrossRepository == false)
                  | select((.headRefOid // "") != "")
                  | [
                      .headRefOid,
                      (.statusCheckRollup | length),
                      (.statusCheckRollup | map(select(.status != "COMPLETED" or .conclusion != "SUCCESS")) | length)
                    ]
                  | @tsv
                '); then
                  echo "Failed to verify PR source and checks for $pr_url" >&2
                  exit 1
                fi
                if [[ -z "$pr_checks" ]]; then
                  echo "Only open PRs from a branch in $GH_REPO can be merged: $pr_url" >&2
                  exit 1
                fi
                IFS=$'\t' read -r pr_head total_checks failing_checks <<< "$pr_checks"
                if [[ "$total_checks" -eq 0 ]]; then
                  echo "No status checks found for PR $pr_url" >&2
                  exit 1
                fi

                if [[ "$failing_checks" -ne 0 ]]; then
                  echo "PR checks are not all green for $pr_url" >&2
                  exit 1
                fi

                gh api --method POST "repos/$GH_REPO/pulls/$pr_number/reviews" \
                  -f event=APPROVE -f commit_id="$pr_head" --silent || exit 1

                local pr_state pr_automerge
                if ! pr_state=$(gh pr view "$pr_number" --json state --jq '.state'); then
                  echo "Failed to read PR state for $pr_url" >&2
                  exit 1
                fi
                if [[ "$pr_state" == "MERGED" ]]; then
                  git pull --ff-only || exit 1
                  exit 0
                fi

                if ! pr_automerge=$(gh pr view "$pr_number" --json autoMergeRequest --jq 'if .autoMergeRequest == null then "" else "enabled" end'); then
                  echo "Failed to read auto-merge state for $pr_url" >&2
                  exit 1
                fi
                if [[ -n "$pr_automerge" ]]; then
                  local attempt=0
                  while [[ "$attempt" -lt 10 ]]; do
                    if ! pr_state=$(gh pr view "$pr_number" --json state --jq '.state'); then
                      echo "Failed to read PR state for $pr_url" >&2
                      exit 1
                    fi
                    if [[ "$pr_state" == "MERGED" ]]; then
                      git pull --ff-only || exit 1
                      exit 0
                    fi
                    sleep 3
                    attempt=$((attempt + 1))
                  done
                fi

                gh pr merge "$pr_number" --merge --match-head-commit "$pr_head" || exit 1
                git pull --ff-only || exit 1
              )
            }

            # Flip k9s nodeShell flags to true across stored cluster configs
            enable_k9s_node_shell() {
              local cluster_dir="$HOME/Library/Application Support/k9s/clusters"
              if [[ ! -d "$cluster_dir" ]]; then
                echo "k9s cluster directory not found: $cluster_dir" >&2
                return 1
              fi

              local -i updates=0
              while IFS= read -r -d $'\0' file; do
                # Skip binary files to avoid mangling them
                if LC_ALL=C grep -qI "" "$file" && LC_ALL=C grep -q "nodeShell:[[:space:]]*false" "$file"; then
                  local tmp_file
                  if tmp_file=$(mktemp); then
                    if LC_ALL=C sed -E 's/nodeShell:[[:space:]]*false/nodeShell: true/g' "$file" > "$tmp_file"; then
                      if cat "$tmp_file" > "$file"; then
                        printf 'Updated %s\n' "$file"
                        updates=$((updates + 1))
                      else
                        printf 'Failed to write %s\n' "$file" >&2
                      fi
                    else
                      printf 'Failed to update %s\n' "$file" >&2
                    fi
                    rm -f "$tmp_file"
                  else
                    printf 'Failed to create temp file for %s\n' "$file" >&2
                  fi
                fi
              done < <(find "$cluster_dir" -type f -print0)

              if [[ $updates -eq 0 ]]; then
                printf 'No nodeShell flags needed changes in %s\n' "$cluster_dir"
              else
                printf 'Updated %d file(s)\n' "$updates"
              fi
            }

            # Clear the screen and scrollback buffer
            function clear-screen-and-scrollback() {
              builtin echoti civis >"$TTY"
              builtin print -rn -- $'\e[H\e[2J' >"$TTY"
              builtin zle .reset-prompt
              builtin zle -R
              builtin print -rn -- $'\e[3J' >"$TTY"
              builtin echoti cnorm >"$TTY"
            }
            zle -N clear-screen-and-scrollback
            bindkey '^L' clear-screen-and-scrollback

    '';
  };

  # Add other CLI tools
  programs.fzf = {
    enable = true;
    enableZshIntegration = true;
    defaultCommand = "rg --files --hidden --follow";
    defaultOptions = [ "-m --bind ctrl-a:select-all,ctrl-d:deselect-all" ];
  };

  programs.eza.enable = true;
  programs.bash.enable = true;
  programs.bat = {
    enable = true;
    config.theme = "TwoDark";
  };

  programs.zoxide = {
    enable = true;
    enableZshIntegration = true;
  };

  programs.direnv = {
    enable = true;
    enableZshIntegration = true;
    nix-direnv.enable = true;
  };

  programs.starship = {
    enable = true;
    enableZshIntegration = true;
    settings = {
      kubernetes = {
        disabled = false;
        contexts = [
          {
            context_pattern = "arn:aws:eks:(?P<region>[\\w-]+):.*\\/(?P<cluster>[\\w-]+)";
            context_alias = "eks/$region/$cluster";
          }
        ];
      };
    };
  };
}
