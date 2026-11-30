# Agent guide

These dotfiles set up a Mac: zsh, prompt, tmux, vim, tcomp, Rex, Claude Code and Homebrew packages. The repo is public and is installed on work laptops, so it must never contain personal information or secrets.

## Installing on a machine

1. **Homebrew** must be installed first. Its installer needs the user's password, so if `brew` is missing, ask the user to install it from https://brew.sh.
2. **Clone** to `~/Developer/dotfiles` (the `sync_dotfiles` function assumes that path). HTTPS works without a GitHub key: `git clone https://github.com/tajshaik24/dotfiles.git ~/Developer/dotfiles`.
3. **Pick the mode.** Ask the user if you don't know which machine this is:
   - `./install.sh` on a work laptop: links config files, installs `Brewfile` (shell tools, dev tools, everyday apps), builds tcomp, installs Claude Code if missing, sets up Rex.
   - `./install.sh --all` on a personal Mac: also the personal apps in `Brewfile.personal` and Antigravity IDE setup.
4. **Run it non-interactively:** `./install.sh < /dev/null` (or with `--all`). Without a terminal it skips the machine-name question. To set that name, put `export PROMPT_HOSTNAME=...` in `.zsh_prompt/private_keys` (gitignored, mode 600). It takes several minutes; allow a long timeout.
5. **Verify:**
   ```bash
   for f in Brewfile Brewfile.personal antigravity/Brewfile; do brew bundle check --file="$f"; done  # skip the last two without --all
   ls -l ~/.zshrc ~/.zsh_prompt ~/.tmux.conf ~/.vimrc   # links into this repo
   zsh -ic 'type _tcomp_complete && claude --version'
   ```

`install.sh` is safe to re-run and only adds things. If it fails, fix the cause and run it again.

- **`Bottle destination already exists`:** an earlier upgrade was interrupted and the formula may now be missing. Run `brew install <formula>`, then re-run `install.sh`.
- **A cask asks for a password:** stop and ask the user to run `install.sh` in their own terminal.

## Rules

- Never commit `.zsh_prompt/private_keys`, `*.local` files, keys, tokens, hostnames, employer or personal project names. The `*.example` files hold placeholders only.
- `Brewfile` is for every machine, including work laptops. Personal apps go in `Brewfile.personal`.
- Don't uninstall packages missing from the Brewfiles unless the user asks. The README shows how to list them.
- When `install.sh`, `uninstall.sh` or a Brewfile changes what gets set up, update the README's install steps to match.
- tcomp has its own docs and tests: [tcomp/README.md](tcomp/README.md).
