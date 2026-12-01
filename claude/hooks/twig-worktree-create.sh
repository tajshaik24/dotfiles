#!/bin/bash
# Claude Code WorktreeCreate hook: create worktrees with `git twig new` (APFS CoW),
# while honoring Claude Code's own worktree features:
#   worktree.baseRef ("fresh"|"head"), worktree.sparsePaths, worktree.symlinkDirectories,
#   .worktreeinclude (repo) + ~/.claude/worktreeinclude (global), copied with CoW clones.
# Layout matches Claude Code's default: <repo>/.claude/worktrees/<name>, branch worktree-<name>.
# Only the final worktree path goes to stdout; all other output goes to stderr.
set -euo pipefail
exec 3>&1 1>&2
input=$(cat)
name=$(jq -r '.name // empty' <<<"$input")
cwd=$(jq -r '.cwd // empty' <<<"$input")
# The name becomes a path and a branch: plain names only, so it can't climb out
# of .claude/worktrees (e.g. "../../x").
case $name in
  '' | .* | *[!A-Za-z0-9._-]*) echo "twig hook: unusable worktree name '$name'"; exit 1 ;;
esac

# Main repo root, even if cwd is inside a linked worktree.
common=$(git -C "$cwd" rev-parse --path-format=absolute --git-common-dir)
root=$(git -C "$(dirname "$common")" rev-parse --show-toplevel 2>/dev/null || dirname "$common")
dest="$root/.claude/worktrees/$name"
branch="worktree-$name"
[ -e "$dest" ] && { echo "twig hook: $dest already exists"; exit 1; }

# Effective worktree settings: user -> project -> local (later wins).
settings=()
for f in "$HOME/.claude/settings.json" "$root/.claude/settings.json" "$root/.claude/settings.local.json"; do
  [ -f "$f" ] && settings+=("$f")
done
wt='{}'
[ ${#settings[@]} -gt 0 ] && wt=$(jq -s 'map(.worktree // {}) | add // {}' "${settings[@]}" 2>/dev/null || echo '{}')
baseRef=$(jq -r '.baseRef // "fresh"' <<<"$wt")

# Base revision.
base=HEAD
if [ "$baseRef" != head ]; then
  b=$(git -C "$root" symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null || true)
  [ -n "$b" ] && git -C "$root" rev-parse --verify -q "$b^{commit}" >/dev/null && base=$b
fi

mkdir -p "$root/.claude/worktrees"
sparse=()
while IFS= read -r p; do [ -n "$p" ] && sparse+=("$p"); done < <(jq -r '.sparsePaths // [] | .[]' <<<"$wt")

if [ ${#sparse[@]} -gt 0 ]; then
  # Sparse checkout: Twig delegates these to stock Git anyway, so do it directly.
  git -C "$root" worktree add --no-checkout -b "$branch" "$dest" "$base"
  git -C "$dest" sparse-checkout set --cone "${sparse[@]}"
  git -C "$dest" checkout -q "$branch"
elif git twig --version >/dev/null 2>&1; then
  TWIG_TRACE=1 git -C "$root" twig new -b "$branch" "$dest" "$base"
else
  echo "twig hook: git-twig not found, using git worktree"
  git -C "$root" worktree add -b "$branch" "$dest" "$base"
fi

# symlinkDirectories. A repo's own settings can list these, so only plain paths
# inside the repo are linked: no absolute paths and no ".." (e.g. "../../.ssh").
while IFS= read -r d; do
  case "/$d/" in //* | */../* | */./*) echo "twig hook: skipped symlinkDirectories entry '$d'"; continue ;; esac
  [ -n "$d" ] && [ -e "$root/$d" ] && [ ! -e "$dest/$d" ] || continue
  mkdir -p "$(dirname "$dest/$d")" && ln -s "$root/$d" "$dest/$d" && echo "twig hook: symlinked $d"
done < <(jq -r '.symlinkDirectories // [] | .[]' <<<"$wt")

# .worktreeinclude: copy files that match it AND are gitignored, as CoW clones.
inc=()
[ -f "$root/.worktreeinclude" ] && inc+=(--exclude-from="$root/.worktreeinclude")
[ -f "$HOME/.claude/worktreeinclude" ] && inc+=(--exclude-from="$HOME/.claude/worktreeinclude")
if [ ${#inc[@]} -gt 0 ]; then
  git -C "$root" ls-files -z -o -i --directory "${inc[@]}" \
    | git -C "$root" check-ignore -z --stdin \
    | while IFS= read -r -d '' p; do
        p=${p%/}
        case "$p" in .claude/worktrees|.claude/worktrees/*) continue ;; esac
        [ -e "$dest/$p" ] || [ -L "$dest/$p" ] && continue
        mkdir -p "$(dirname "$dest/$p")"
        cp -cRp "$root/$p" "$dest/$p" 2>/dev/null || cp -Rp "$root/$p" "$dest/$p"
        echo "twig hook: copied $p"
      done || true  # check-ignore exits 1 when nothing matches
fi

echo "$dest" >&3
