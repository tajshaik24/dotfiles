#!/bin/bash
# Claude Code WorktreeRemove hook. Never loses work:
#  - uncommitted/untracked changes are saved to `git stash` first (shared by all worktrees),
#  - the worktree is then removed with `git twig remove` (never forced),
#  - the worktree-<name> branch is deleted only if fully merged; otherwise it's kept.
set -euo pipefail
exec 1>&2
path=$(jq -er '.worktree_path')
[ -d "$path" ] || exit 0
common=$(git -C "$path" rev-parse --path-format=absolute --git-common-dir)
repo=$(dirname "$common")
branch=$(git -C "$path" symbolic-ref -q --short HEAD 2>/dev/null || true)

# Drop symlinks the create hook made for worktree.symlinkDirectories (untracked links
# pointing back into the main checkout). Only the links are removed, never their targets.
git -C "$path" ls-files -z -o --directory | while IFS= read -r -d '' p; do
  p=${p%/}
  if [ -L "$path/$p" ]; then
    case "$(readlink "$path/$p")" in "$repo"/*) rm -- "$path/$p" ;; esac
  fi
done

if [ -n "$(git -C "$path" status --porcelain --untracked-files=all)" ]; then
  msg="claude worktree $(basename "$path") (${branch:-detached}) $(date '+%Y-%m-%d %H:%M')"
  git -C "$path" stash push -q -u -m "$msg"
  echo "twig hook: saved uncommitted work to stash: \"$msg\" (see: git stash list)"
fi

if git twig --version >/dev/null 2>&1; then
  git -C "$repo" twig remove "$path"
else
  git -C "$repo" worktree remove "$path"
fi

case "$branch" in
  worktree-*) git -C "$repo" branch -q -d "$branch" 2>/dev/null \
                || echo "twig hook: kept branch $branch (has unmerged commits)" ;;
esac
