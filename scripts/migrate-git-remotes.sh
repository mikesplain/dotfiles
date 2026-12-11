#!/usr/bin/env bash
# Convert GitHub remotes that use SSH or the retired host aliases
# (github-personal, github-work, github-managed, personalgit, workgit,
# workgit_managed) to https://github.com/ so `gh` tokens authenticate them.
#
# Usage: scripts/migrate-git-remotes.sh [--apply] [DIR...]
# Without --apply it only prints the changes. DIR defaults to $HOME.
set -euo pipefail

apply=0
if [[ "${1:-}" == "--apply" ]]; then
  apply=1
  shift
fi
[[ $# -gt 0 ]] || set -- "$HOME"

alias_re='github-personal|github-work|github-managed|personalgit|workgit_managed|workgit|github\.com'

to_https() {
  sed -E \
    -e "s#^ssh://git@(${alias_re})(:[0-9]+)?/#https://github.com/#" \
    -e "s#^git@(${alias_re}):#https://github.com/#" \
    -e "s#^(github-personal|github-work|github-managed|personalgit|workgit_managed|workgit):#https://github.com/#" \
    <<<"$1"
}

find "$@" -maxdepth 6 -name .git \
  -not -path '*/node_modules/*' -not -path '*/Library/*' -not -path '*/.cache/*' \
  -prune 2>/dev/null |
  while IFS= read -r gitpath; do
    repo=$(dirname "$gitpath")
    # Linked worktrees share their main repository's remotes.
    [[ -f "$gitpath" ]] && continue
    git -C "$repo" config --get-regexp '^remote\..*\.(push)?url$' 2>/dev/null |
      while read -r key url; do
        new=$(to_https "$url")
        [[ "$new" == "$url" ]] && continue
        echo "$repo: $key $url -> $new"
        if ((apply)); then
          git -C "$repo" config --replace-all "$key" "$new" "^$(printf '%s' "$url" | sed 's/[.[\*^$/]/\\&/g')\$"
        fi
      done
  done
