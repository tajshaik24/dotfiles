#!/usr/bin/python3 -I
"""PreToolUse hook for Bash: turns away `cargo <build-ish command>` and hands back the `cargo gc` form to run.

It denies rather than rewriting in place: an approved rewrite would skip auto mode's review of the whole command
line, and an unapproved one is denied by auto mode anyway. The retried command is reviewed as usual.

Only commands that write to the build directory are turned away, and only when cargo-gc is installed and the
subcommand follows `cargo` directly (optionally after a +toolchain, which cargo gc takes in the same place).
Anything else, or anything unexpected (bad input, an error here), passes through untouched.
"""
import json
import re
import shutil
import sys

SUBCOMMANDS = r"(?:build|b|check|c|test|t|clippy|run|r|bench|doc|nextest|fix|rustc|rustdoc)"
# `cargo` where a command starts: line start, after ; & | ( or a shell keyword, or after env assignments.
CARGO = re.compile(
    r"(?P<lead>(?:^|[;&|(\n]|\b(?:then|do|else|exec|time|nice|command)\b)[ \t]*(?:[A-Za-z_][A-Za-z0-9_]*=\S*[ \t]+)*)"
    r"cargo(?P<tc>[ \t]+\+\S+)?(?P<sub>[ \t]+" + SUBCOMMANDS + r")(?=[ \t;&|)\n]|$)"
)


def rewrite(command: str) -> str:
    return CARGO.sub(lambda m: f"{m['lead']}cargo gc{m['tc'] or ''}{m['sub']}", command)


def main() -> None:
    try:
        event = json.load(sys.stdin)
        tool_input = event.get("tool_input") or {}
        command = tool_input.get("command")
        if not isinstance(command, str) or "cargo" not in command:
            return
        if not shutil.which("cargo-gc"):
            return
        new = rewrite(command)
        if new == command:
            return
        json.dump(
            {
                "hookSpecificOutput": {
                    "hookEventName": "PreToolUse",
                    "permissionDecision": "deny",
                    "permissionDecisionReason": "Cargo runs through cargo gc on this machine (see ~/.claude/CLAUDE.md), "
                    "so its build directory stays small. Run this instead, unchanged otherwise:\n" + new,
                }
            },
            sys.stdout,
        )
    except Exception:
        return


if __name__ == "__main__":
    if sys.argv[1:] == ["--test"]:
        cases = {
            "cargo build": "cargo gc build",
            "cargo test --release -p x": "cargo gc test --release -p x",
            "cd cli && cargo clippy --all-targets -- -D warnings": "cd cli && cargo gc clippy --all-targets -- -D warnings",
            "cargo +nightly build": "cargo gc +nightly build",
            "RUST_LOG=debug cargo run -- --flag": "RUST_LOG=debug cargo gc run -- --flag",
            "cargo nextest run; cargo t": "cargo gc nextest run; cargo gc t",
            "cargo gc build": "cargo gc build",
            "cargo install foo": "cargo install foo",
            "cargo --version": "cargo --version",
            "cargo add serde": "cargo add serde",
            "scripts/cargo test": "scripts/cargo test",
            "echo cargo build": "echo cargo build",
            "cargo builder": "cargo builder",
            "time cargo check": "time cargo gc check",
            "(cargo doc)": "(cargo gc doc)",
        }
        bad = [(c, rewrite(c), want) for c, want in cases.items() if rewrite(c) != want]
        for c, got, want in bad:
            print(f"FAIL {c!r}: got {got!r}, want {want!r}")
        print("ok" if not bad else f"{len(bad)} failed")
        sys.exit(1 if bad else 0)
    main()
