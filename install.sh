#!/usr/bin/env bash
# Install these dotfiles: link config files into $HOME, install Homebrew
# packages, build tcomp, and install Claude Code if missing. Safe to run
# repeatedly.
#   ./install.sh        essentials and dev tools (Brewfile); fine for a work laptop
#   ./install.sh --all  also personal apps (Brewfile.personal)
set -euo pipefail

BREWFILES=(Brewfile)
ALL=false
case "${1:-}" in
  "") ;;
  --all) BREWFILES+=(Brewfile.personal); ALL=true ;;
  *) echo "Usage: $0 [--all]" >&2; exit 2 ;;
esac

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

for brewfile in "${BREWFILES[@]}"; do
  echo "📦 Installing Homebrew packages from $brewfile..."
  # Homebrew won't load formulae from third-party taps until each is trusted.
  # Trust exactly the user/tap/formula entries listed in the Brewfile.
  sed -n 's/^brew "\([^"/]*\/[^"/]*\/[^"]*\)".*/\1/p' "$DOTFILES_DIR/$brewfile" |
    while read -r formula; do
      brew tap "${formula%/*}" >/dev/null
      brew trust --formula "$formula" >/dev/null
    done
  brew bundle --quiet --file="$DOTFILES_DIR/$brewfile"
done

# Antigravity IDE (cask "antigravity-ide" in Brewfile.personal), --all only:
# `code` opens it, settings are linked from antigravity/, and brew installs
# its extensions.
if $ALL && command -v antigravity-ide >/dev/null 2>&1; then
  echo "🪐 Setting up Antigravity IDE..."
  ln -sf "$HOMEBREW_PREFIX/bin/antigravity-ide" "$HOMEBREW_PREFIX/bin/code"
  ide_user="$HOME/Library/Application Support/Antigravity IDE/User"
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
