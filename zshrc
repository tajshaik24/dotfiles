# ── Basics ────────────────────────────────────────────────────────────
autoload -U colors && colors
setopt PROMPT_SUBST
export CLICOLOR=1
# BSD ls colors: bold cyan directories (default dark blue is unreadable on dark backgrounds).
# Pairs (fg+bg): dir, symlink, socket, pipe, exec, block, char, setuid, setgid, sticky-other-w, other-w
export LSCOLORS="Gxfxcxdxbxegedabagacad"
alias grep='grep --color=auto --exclude-dir={.bzr,CVS,.git,.hg,.svn}'

# History: keep plenty, and save each command as it's run rather than when the shell
# exits, so a new terminal has it (macOS keeps 1000).
HISTSIZE=60000
SAVEHIST=50000
setopt inc_append_history

# ── Homebrew ──────────────────────────────────────────────────────────
export HOMEBREW_PREFIX="/opt/homebrew"
alias brew="arch -arm64 $HOMEBREW_PREFIX/bin/brew"

# C++ compilation
export LDFLAGS="-L/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/usr/lib -L$HOMEBREW_PREFIX/opt/openssl@3/lib"
export CPPFLAGS="-I/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/usr/include -I$HOMEBREW_PREFIX/opt/openssl@3/include"

# ── PATH (deduplicated; earlier entries win) ──────────────────────────
export GOPATH="$HOME/go"
export NVM_DIR="$HOME/.nvm"

typeset -U path
path=(
  "$HOME/.local/bin"                             # tcomp, Claude Code
  "$HOMEBREW_PREFIX/bin"
  "$HOMEBREW_PREFIX/sbin"
  "$HOMEBREW_PREFIX/opt/openssl@3/bin"
  $path
  "$GOPATH/bin"
)

# ── Startup cache ─────────────────────────────────────────────────────
# cached_eval <name> <file>... -- <command>...
# Sources the command's output from ~/.cache/zsh/<name>.zsh. The command only runs
# again when one of the files changes (path after links, modification time or size).
zmodload -F zsh/stat b:zstat
cached_eval() {
  local cache="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/$1.zsh" key='#' seen='' output file
  local -a info
  shift
  while (( $# )) && [[ $1 != -- ]]; do
    file=${1:A}
    info=()
    zstat -A info "$file" 2>/dev/null
    key+=" $file:${info[10]}:${info[8]}"  # modification time, size
    shift
  done
  shift
  [[ -r $cache ]] && IFS= read -r seen < "$cache"
  if [[ $seen != "$key" ]]; then
    output="$("$@" 2>/dev/null)" && [[ -n $output ]] || return 1
    (umask 077; mkdir -p "${cache:h}" && print -r -- "$key"$'\n'"$output" > "$cache.$$" \
      && mv -f "$cache.$$" "$cache") 2>/dev/null || { eval "$output"; return }
  fi
  source "$cache"
}

# ── Completion ────────────────────────────────────────────────────────
# Plain compinit (tcomp provides the inline suggestions). Do the full check at most once
# a day; compinit leaves an unchanged dump's date alone, so touch it to start a new day.
fpath=("$HOMEBREW_PREFIX/share/zsh/site-functions" $fpath)
autoload -Uz compinit
zcompdump="${ZDOTDIR:-$HOME}/.zcompdump"
zcompdump_recent=($zcompdump(N.mh-24))
if (( $#zcompdump_recent )); then compinit -C -d "$zcompdump"; else compinit -d "$zcompdump"; touch "$zcompdump"; fi
[[ $zcompdump.zwc -nt $zcompdump ]] || zcompile "$zcompdump" 2>/dev/null
unset zcompdump zcompdump_recent
autoload -Uz bashcompinit && bashcompinit  # `complete`, for bash completion scripts

# ── nvm ───────────────────────────────────────────────────────────────
# nvm.sh is slow, so put the default Node on PATH directly and load nvm the first time
# it's used. A default that isn't a version number (lts/*, node) needs nvm to resolve it.
nvm_load() {
  unset -f nvm
  if [ -s "$HOMEBREW_PREFIX/opt/nvm/nvm.sh" ]; then
    source "$HOMEBREW_PREFIX/opt/nvm/nvm.sh" "$@"
    source "$HOMEBREW_PREFIX/opt/nvm/etc/bash_completion.d/nvm"
  else
    source "$NVM_DIR/nvm.sh" "$@"
    [ -s "$NVM_DIR/bash_completion" ] && source "$NVM_DIR/bash_completion"
  fi
}
if [ -s "$HOMEBREW_PREFIX/opt/nvm/nvm.sh" ] || [ -s "$NVM_DIR/nvm.sh" ]; then
  nvm() { nvm_load --no-use; nvm "$@"; }
  _nvm_first_complete() { nvm_load --no-use; (( $+_comps[nvm] )) && [[ $_comps[nvm] != $0 ]] && ${=_comps[nvm]}; }
  compdef _nvm_first_complete nvm

  nvm_node=''
  if [[ -n $NVM_BIN && $NVM_BIN == $NVM_DIR/* && -x $NVM_BIN/node ]]; then
    nvm_node=${NVM_BIN:h}  # keep the version already in use
  elif [[ -z $NVM_ONLY && -r $NVM_DIR/alias/default ]]; then
    nvm_default=${"$(<$NVM_DIR/alias/default)"#v}
    if [[ $nvm_default == <->(|.<->(|.<->)) ]]; then
      nvm_node=($NVM_DIR/versions/node/v$nvm_default(N/) $NVM_DIR/versions/node/v$nvm_default.*(N/nOn))
      nvm_node=${nvm_node[1]}
    fi
  fi
  if [[ -n $nvm_node && -x $nvm_node/bin/node ]]; then
    path=("$nvm_node/bin" $path)
    export NVM_BIN="$nvm_node/bin" NVM_INC="$nvm_node/include/node" NVM_CD_FLAGS=-q
    [[ ":$MANPATH:" == *":$nvm_node/share/man:"* ]] || export MANPATH="$nvm_node/share/man:$MANPATH"
  else
    nvm_load
  fi
  unset nvm_node nvm_default
fi

# ── conda (auto-detected across machines) ─────────────────────────────
conda_bin=${CONDA_EXE:-$commands[conda]}
if [ ! -x "$conda_bin" ]; then
  conda_bin=''
  for conda_base in \
      "$HOMEBREW_PREFIX/Caskroom/miniconda/base" \
      "$HOMEBREW_PREFIX/Caskroom/anaconda/base" \
      "$HOME/miniconda3" \
      "$HOME/anaconda3" \
      "$HOME/.conda" \
      "/usr/local/Caskroom/miniconda/base"; do
    [ -x "$conda_base/bin/conda" ] && conda_bin="$conda_base/bin/conda" && break
  done
fi
# conda's shell hook, with its closing `conda activate base` (a second slow Python run)
# replaced by what that command sets. An environment that's already active stays active.
conda_startup() {
  local hook activate
  hook="$("$1" shell.zsh hook)" || return
  if [[ $hook == *$'\n'"conda activate 'base'"* ]]; then
    activate="$(unset ${(k)parameters[(I)CONDA_*]}; PATH=/usr/bin:/bin "$1" shell.posix activate base)" || return
    activate=${(F)${(f)activate}:#(export PATH=*|PS1=*)}
    hook=${hook/$'\n'"conda activate 'base'"/$'\n'"if [[ -z \$CONDA_PREFIX ]]; then"$'\n'"$activate"$'\n'fi}
    # Skips the hook's own first-run PATH step, which starts two processes.
    hook='export CONDA_SHLVL=${CONDA_SHLVL:-0}'$'\n'$hook
    hook+=$'\n''path=("$CONDA_PREFIX/bin" "$_CONDA_ROOT/condabin" $path)'
  fi
  print -r -- "$hook"
}
if [ -n "$conda_bin" ]; then
  # Homebrew links to condabin/conda; use the same path however conda was found.
  conda_base=${conda_bin:A:h:h}
  [ -x "$conda_base/bin/conda" ] && conda_bin="$conda_base/bin/conda"
  cached_eval conda "$conda_bin" "$conda_base"/conda-meta/{history,state} \
    "$conda_base/.condarc" ~/.condarc ~/.conda/.condarc ~/.config/conda/.condarc \
    -- conda_startup "$conda_bin"
fi
unset conda_bin conda_base
unset -f conda_startup

# Machine-specific settings (gitignored). Loaded before the repo's prompt,
# aliases and plugins so the repo's definitions win on any overlap.
[ -f ~/.zshrc.local ] && source ~/.zshrc.local

# ── Prompt, aliases, git helpers ──────────────────────────────────────
for file in ~/.zsh_prompt/*(N.); do
  [[ $file == *.example ]] || source "$file"
done
unset file

# ── Line editor plugins (keep last) ───────────────────────────────────
# tcomp: inline suggestions. Binary built by install.sh; script sourced from
# the repo so edits apply in new shells.
tcomp_zsh="${${:-$HOME/.zshrc}:A:h}/tcomp/tcomp.zsh"
(( $+commands[tcomp] )) && [ -r "$tcomp_zsh" ] && source "$tcomp_zsh"
unset tcomp_zsh
# Syntax highlighting must be sourced after every other widget is defined.
[ -r "$HOMEBREW_PREFIX/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" ] \
  && source "$HOMEBREW_PREFIX/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"

