#!/usr/bin/env bash
# Install these dotfiles: link config files into $HOME, install the Homebrew
# packages in Brewfile, build tcomp, install Claude Code if missing, and set up
# its Twig worktree and cargo-gc hooks. Safe
# to run repeatedly, on a personal Mac or a work laptop.
set -euo pipefail

if [ $# -gt 0 ]; then
  echo "Usage: $0" >&2
  exit 2
fi

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="$HOME/dotfiles_backup_$(date +%Y%m%d_%H%M%S)"
TCOMP_DIR="$HOME/.config/tcomp"

# Move a real (non-symlink) file aside before it is replaced by a link.
backup() {
  if [ -e "$1" ] && [ ! -L "$1" ]; then
    mkdir -p "$BACKUP_DIR"
    mv "$1" "$BACKUP_DIR/"
    echo "📦 Backed up $1 to $BACKUP_DIR"
  fi
}

# link <path in repo> <target>; -n replaces an existing directory link
# instead of creating a link inside it.
link() {
  backup "$2"
  ln -sfn "$DOTFILES_DIR/$1" "$2"
}

# Homebrew: native arm64 even when this script runs under Rosetta.
if [ -x /opt/homebrew/bin/brew ]; then
  brew() { arch -arm64 /opt/homebrew/bin/brew "$@"; }
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [ -x /usr/local/bin/brew ]; then
  eval "$(/usr/local/bin/brew shellenv)"
else
  echo "❌ Homebrew is required. Install it from https://brew.sh, then re-run $0" >&2
  exit 1
fi

echo "🔗 Linking config files..."
link zshrc ~/.zshrc
link .zsh_prompt ~/.zsh_prompt
link tmux.conf ~/.tmux.conf
link vimrc ~/.vimrc
# private_keys is gitignored; keep one from a replaced ~/.zsh_prompt directory.
if [ -f "$BACKUP_DIR/.zsh_prompt/private_keys" ] && [ ! -f "$DOTFILES_DIR/.zsh_prompt/private_keys" ]; then
  cp "$BACKUP_DIR/.zsh_prompt/private_keys" "$DOTFILES_DIR/.zsh_prompt/private_keys"
  chmod 600 "$DOTFILES_DIR/.zsh_prompt/private_keys"
  echo "🔐 Kept your existing private_keys"
fi

echo "📦 Installing Homebrew packages..."
# Homebrew won't load formulae from third-party taps until each is trusted.
# Trust exactly the user/tap/formula entries listed in the Brewfile.
# Taps hosted at a custom URL (tap "user/name", "url") are added first.
sed -n 's/^tap "\([^"]*\)", *"\([^"]*\)".*/\1 \2/p' "$DOTFILES_DIR/Brewfile" |
  while read -r tap url; do
    brew tap "$tap" "$url" >/dev/null
  done
sed -n 's/^brew "\([^"/]*\/[^"/]*\/[^"]*\)".*/\1/p' "$DOTFILES_DIR/Brewfile" |
  while read -r formula; do
    brew tap "${formula%/*}" >/dev/null
    brew trust --formula "$formula" >/dev/null
  done
brew bundle --quiet --file="$DOTFILES_DIR/Brewfile"

# Antigravity IDE, if installed (it isn't in the Brewfile): `code` opens it,
# settings are linked from antigravity/, and brew installs its extensions.
ide_cli="/Applications/Antigravity IDE.app/Contents/Resources/app/bin/antigravity-ide"
ide_user="$HOME/Library/Application Support/Antigravity IDE/User"
# True if every extension in antigravity/Brewfile is installed. The CLI often
# crashes on exit after printing the full list, so its exit status is ignored.
ide_extensions_installed() {
  local installed
  installed="$("$ide_cli" --list-extensions 2>/dev/null || true)"
  sed -n 's/^vscode "\([^"]*\)".*/\1/p' "$DOTFILES_DIR/antigravity/Brewfile" |
    while read -r ext; do
      grep -qixF "$ext" <<<"$installed" || return 1
    done
}
# Skip when `code`, settings.json and the extensions are already in place.
if [ -x "$ide_cli" ] &&
  [ "$HOMEBREW_PREFIX/bin/code" -ef "$ide_cli" ] &&
  [ "$ide_user/settings.json" -ef "$DOTFILES_DIR/antigravity/settings.json" ] &&
  ide_extensions_installed; then
  echo "🪐 Antigravity IDE is already set up"
elif [ -x "$ide_cli" ]; then
  echo "🪐 Setting up Antigravity IDE..."
  ln -sf "$ide_cli" "$HOMEBREW_PREFIX/bin/code"
  mkdir -p "$ide_user"
  link antigravity/settings.json "$ide_user/settings.json"
  # The IDE's CLI sometimes crashes on exit (V8 fatal error), which fails the
  # bundle, so retry before giving up.
  for try in 1 2 3; do
    brew bundle --quiet --file="$DOTFILES_DIR/antigravity/Brewfile" && break
    [ "$try" = 3 ] && echo "⚠️  Some Antigravity IDE extensions failed; re-run install.sh" >&2
  done
fi

echo "🦀 Building tcomp..."
cargo install --quiet --locked --force --path "$DOTFILES_DIR/tcomp" --root "$HOME/.local"
mkdir -p "$TCOMP_DIR"
link tcomp/abbr.tsv "$TCOMP_DIR/abbr.tsv"
if [ ! -f "$TCOMP_DIR/commands.txt" ]; then
  echo "⚙️  Indexing commands for tcomp (one time)..."
  "$HOME/.local/bin/tcomp" setup --shell zsh
fi

# Claude Code, if it isn't installed: Anthropic's installer, which keeps it
# updated (the Homebrew cask lags behind).
if ! command -v claude >/dev/null 2>&1 && [ ! -x "$HOME/.local/bin/claude" ]; then
  echo "🤖 Installing Claude Code..."
  curl -fsSL https://claude.ai/install.sh | bash >/dev/null
fi

# Rex's own agent integration: a skill, plus a Claude Code hook through which
# Rex resumes Claude chats after a restart (Rex > Session Restore).
if command -v rex >/dev/null 2>&1; then
  echo "🔁 Setting up Rex for agents..."
  rex skill setup --agent claude >/dev/null
fi

# Claude Code worktrees through Twig (git-twig, from the Brewfile): every
# worktree Claude Code creates (--worktree, EnterWorktree, agent isolation) is
# a copy-on-write clone. The hooks honor worktree.baseRef, sparsePaths,
# symlinkDirectories and .worktreeinclude, and stash uncommitted work before
# removal. ~/.claude/worktreeinclude lists what to copy in every repo.
echo "🌿 Setting up Twig worktrees for Claude Code..."
if ! git twig --version >/dev/null 2>&1; then
  echo "❌ git-twig is missing after brew bundle. Run: brew install leostera/git-twig/git-twig" >&2
  exit 1
fi
mkdir -p ~/.claude/hooks ~/.claude/logs
link claude/hooks/twig-worktree-create.sh ~/.claude/hooks/twig-worktree-create.sh
link claude/hooks/twig-worktree-remove.sh ~/.claude/hooks/twig-worktree-remove.sh
link claude/worktreeinclude ~/.claude/worktreeinclude

# Cargo through cargo-gc (from the Brewfile), so target/ stays near the size of
# a clean build: a global CLAUDE.md rule, plus a hook that turns away a plain
# `cargo build`/`test`/`clippy`/... and hands back the `cargo gc` form.
echo "🦀 Setting up cargo-gc for Claude Code..."
link claude/hooks/cargo-gc-rewrite.py ~/.claude/hooks/cargo-gc-rewrite.py
rules=~/.claude/CLAUDE.md
if ! grep -qs 'cargo gc' "$rules"; then
  if [ -s "$rules" ]; then echo >> "$rules"; else echo '# Global rules' > "$rules"; fi
  echo 'Run Cargo through cargo gc: `cargo gc build`, `cargo gc test`, `cargo gc clippy`, and so on.' >> "$rules"
  echo "  ✓ Added the cargo gc rule to $rules"
fi

# Keeps git-twig and cargo-gc upgraded and their skills current, at most once a
# day, from a SessionStart hook. Run now to write both skills.
link claude/hooks/refresh-agent-tools.sh ~/.claude/hooks/refresh-agent-tools.sh
~/.claude/hooks/refresh-agent-tools.sh --force >> ~/.claude/logs/refresh-agent-tools.log 2>&1 ||
  echo "⚠️  Couldn't refresh the git-twig and cargo-gc skills; see ~/.claude/logs/refresh-agent-tools.log" >&2

# Merge the hooks into settings.json, keeping everything else in it. Earlier
# copies of ours are dropped first, so re-running doesn't add duplicates.
settings=~/.claude/settings.json
[ -s "$settings" ] || echo '{}' > "$settings"
jq 'def without($name): (. // []) | map(.hooks |= map(select(.command | contains($name) | not))) | map(select(.hooks != []));
  .hooks.WorktreeCreate = [{"hooks": [{"type": "command", "command": "~/.claude/hooks/twig-worktree-create.sh", "timeout": 300}]}]
  | .hooks.WorktreeRemove = [{"hooks": [{"type": "command", "command": "~/.claude/hooks/twig-worktree-remove.sh", "timeout": 120}]}]
  | .hooks.PreToolUse = (.hooks.PreToolUse | without("cargo-gc-rewrite"))
      + [{"matcher": "Bash", "hooks": [{"type": "command", "command": "~/.claude/hooks/cargo-gc-rewrite.py", "timeout": 10}]}]
  | .hooks.SessionStart = (.hooks.SessionStart | without("refresh-agent-tools"))
      + [{"hooks": [{"type": "command", "command": "nohup \"$HOME/.claude/hooks/refresh-agent-tools.sh\" </dev/null >>\"$HOME/.claude/logs/refresh-agent-tools.log\" 2>&1 &", "timeout": 5}]}]' \
  "$settings" > "$settings.tmp"
if cmp -s "$settings" "$settings.tmp"; then
  rm "$settings.tmp"
else
  cp "$settings" "$settings.bak"
  mv "$settings.tmp" "$settings"
  echo "  ✓ Added worktree, cargo-gc and refresh hooks to $settings (previous copy: $settings.bak)"
fi

# Optional machine name for the prompt, stored in the gitignored private_keys.
if [ -t 0 ]; then
  read -r -p "🏷  Machine name for the prompt (blank to skip): " prompt_name || prompt_name=""
  if [ -n "$prompt_name" ]; then
    keys="$DOTFILES_DIR/.zsh_prompt/private_keys"
    touch "$keys" && chmod 600 "$keys"
    grep -v '^export PROMPT_HOSTNAME=' "$keys" > "$keys.tmp" || true
    printf 'export PROMPT_HOSTNAME=%q\n' "$prompt_name" >> "$keys.tmp"
    mv "$keys.tmp" "$keys"
    echo "✅ Prompt will show: $prompt_name"
  fi
fi

echo "✅ Done. Open a new terminal (or run: exec zsh)."
