# Installed by install.sh on every Mac, including work laptops: what the shell
# setup (zshrc, tmux.conf, tcomp) needs, dev tools, and a few apps. Other apps
# are installed by hand.
# List anything installed that isn't here:
#   cat Brewfile antigravity/Brewfile | brew bundle cleanup --file=-

# Shell
brew "rust"                       # builds tcomp from ./tcomp
brew "zsh-syntax-highlighting"
brew "fzf"                        # gcb abbreviation: pick a branch to check out
brew "tmux"                       # tmux.conf; tcomp's end-to-end test
brew "jq"                         # JSON on the command line
brew "direnv"                     # per-directory env (hooked in ~/.zshrc.local)
cask "font-jetbrains-mono"        # terminal font

# Dev tools
brew "go"                         # GOPATH set in zshrc
brew "nvm"                        # Node versions
brew "uv"                         # Python versions and packages for projects
brew "openssl@3"                  # build flags in zshrc (LDFLAGS/CPPFLAGS)
brew "poppler"                    # PDF tools: pdftotext, pdftoppm
tap "leostera/git-twig", "https://github.com/leostera/git-twig"
brew "leostera/git-twig/git-twig" # copy-on-write git worktrees (Claude Code worktree hooks)
tap "leostera/cargo-gc", "https://github.com/leostera/cargo-gc"
brew "leostera/cargo-gc/cargo-gc" # keeps Cargo's target/ small (Claude Code runs cargo through it)

# Everyday tools and apps
brew "gh"                         # GitHub CLI
brew "awscli"                     # AWS CLI
brew "mole"                       # clean up and optimize the Mac
cask "1password"
cask "1password-cli"
cask "miniconda"                  # conda, auto-detected by zshrc
cask "notion-calendar"
cask "orbstack"                   # Docker and Linux VMs
