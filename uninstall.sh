#!/usr/bin/env bash
# Remove what install.sh set up: links and the tcomp binary. Leaves Homebrew
# packages, Claude Code, ~/.config/tcomp (history), and the repo itself
# untouched.
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Remove a link only if it points into this repo.
unlink_if_ours() {
  if [ -L "$1" ] && [[ "$(readlink "$1")" == "$DOTFILES_DIR"/* ]]; then
    rm "$1"
    echo "  ✓ Removed $1"
  fi
}

echo "🗑️  Uninstalling dotfiles..."
unlink_if_ours ~/.zshrc
unlink_if_ours ~/.zsh_prompt
unlink_if_ours ~/.tmux.conf
unlink_if_ours ~/.vimrc
unlink_if_ours ~/.config/tcomp/abbr.tsv
unlink_if_ours ~/Library/"Application Support/Antigravity IDE/User/settings.json"
unlink_if_ours ~/.claude/hooks/twig-worktree-create.sh
unlink_if_ours ~/.claude/hooks/twig-worktree-remove.sh
unlink_if_ours ~/.claude/worktreeinclude
unlink_if_ours ~/.claude/hooks/cargo-gc-rewrite.py
unlink_if_ours ~/.claude/hooks/refresh-agent-tools.sh
# Without their scripts our hooks would fail, so drop them too, leaving other
# tools' hooks (such as Rex's) in place.
settings=~/.claude/settings.json
ours='twig-worktree-|cargo-gc-rewrite|refresh-agent-tools'
if [ -f "$settings" ] && jq -e --arg ours "$ours" '[.hooks[]?[]?.hooks[]?.command | test($ours)] | any' "$settings" >/dev/null 2>&1; then
  cp "$settings" "$settings.bak"
  jq --arg ours "$ours" '.hooks |= (map_values(map(.hooks |= map(select(.command | test($ours) | not)))
        | map(select(.hooks != []))) | with_entries(select(.value != [])))
      | if .hooks == {} then del(.hooks) else . end' "$settings.bak" > "$settings"
  echo "  ✓ Removed worktree, cargo-gc and refresh hooks from $settings"
fi
if [ -x ~/.local/bin/tcomp ]; then
  rm ~/.local/bin/tcomp
  echo "  ✓ Removed ~/.local/bin/tcomp"
fi

echo "✅ Uninstalled. Backups from install.sh are in ~/dotfiles_backup_*."
