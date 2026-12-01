#!/bin/sh
# Keeps git-twig and cargo-gc current, and the Claude Code skills that teach them in step with the installed
# versions. Started in the background by a SessionStart hook in ~/.claude/settings.json; does the work at most
# once a day. Run it with --force to refresh now. Log: ~/.claude/logs/refresh-agent-tools.log
set -u
PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
state="$HOME/.claude/state"
skills="$HOME/.claude/skills"
mkdir -p "$state" "$HOME/.claude/logs"
stamp="$state/refresh-agent-tools.stamp"
lock="$state/refresh-agent-tools.lock"

if [ "${1:-}" != --force ] && [ -f "$stamp" ] && [ -z "$(find "$stamp" -mmin +1440)" ]; then exit 0; fi
# One run at a time across sessions; a lock older than an hour is from a run that died.
if [ -d "$lock" ] && [ -n "$(find "$lock" -maxdepth 0 -mmin +60)" ]; then rmdir "$lock"; fi
mkdir "$lock" 2>/dev/null || exit 0
trap 'rmdir "$lock"' EXIT

echo "== $(date '+%Y-%m-%d %H:%M:%S')"

formulae="leostera/git-twig/git-twig leostera/cargo-gc/cargo-gc"
if command -v brew >/dev/null; then
    brew update --quiet >/dev/null 2>&1 || echo "brew update failed; upgrading from what it already knows"
    # shellcheck disable=SC2086
    outdated=$(brew outdated --quiet $formulae 2>/dev/null)
    if [ -n "$outdated" ]; then
        echo "upgrading: $outdated"
        # shellcheck disable=SC2086
        HOMEBREW_NO_AUTO_UPDATE=1 brew upgrade $outdated || echo "brew upgrade failed"
    fi
fi

# Replaces a skill only with complete new contents, so a failed fetch never leaves a broken one.
install_skill() { # name, file with the new SKILL.md
    if [ -s "$2" ] && head -1 "$2" | grep -q '^---$'; then
        mkdir -p "$skills/$1"
        if ! cmp -s "$2" "$skills/$1/SKILL.md"; then echo "updated the $1 skill"; fi
        mv "$2" "$skills/$1/SKILL.md"
    else
        echo "kept the old $1 skill: no usable new one"
        rm -f "$2"
    fi
}

if git twig --version >/dev/null 2>&1; then
    echo "$(git twig --version)"
    git twig skill > "$state/git-twig.SKILL.md" 2>/dev/null
    install_skill git-twig "$state/git-twig.SKILL.md"
fi

if cargo gc --version >/dev/null 2>&1; then
    echo "$(cargo gc --version)"
    # cargo-gc ships no skill command; its llms.txt carries the usage guide under "## Use".
    if llms=$(curl -fsSL --max-time 30 https://cargo-gc.leostera.dev/llms.txt) && use=$(printf '%s\n' "$llms" | sed -n '/^# cargo gc$/,$p') && [ -n "$use" ]; then
        {
            printf -- '---\nname: cargo-gc\ndescription: Run Cargo commands through cargo gc so target/ stays near the size of a clean build, and free space in Rust build directories. Use whenever running cargo build/test/clippy/check/run or when a target/ dir is too big.\n---\n\n'
            printf '%s\n' "$use"
        } > "$state/cargo-gc.SKILL.md"
    fi
    install_skill cargo-gc "$state/cargo-gc.SKILL.md"
fi

touch "$stamp"
