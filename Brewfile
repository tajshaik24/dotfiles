# Essentials for any Mac, including a work laptop: what the shell setup
# (zshrc, tmux.conf, tcomp) needs, dev tools and everyday apps.
# install.sh always installs this. Personal apps are in Brewfile.personal
# (install.sh --all).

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

# Everyday tools
brew "gh"                         # GitHub CLI
brew "awscli"                     # AWS CLI
brew "mole"                       # clean up and optimize the Mac
cask "1password"
cask "1password-cli"
cask "miniconda"                  # conda, auto-detected by zshrc
cask "notion-calendar"
cask "orbstack"                   # Docker and Linux VMs
