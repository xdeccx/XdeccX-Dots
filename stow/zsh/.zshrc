# Portable Zsh configuration

export ZSH="$HOME/.oh-my-zsh"

ZSH_THEME="agnosterzak"

plugins=(
    git
    zsh-autosuggestions
    zsh-syntax-highlighting
)

# Load dnf plugin only on Fedora/RHEL systems
if command -v dnf >/dev/null 2>&1; then
    plugins+=(dnf)
fi

if [ -f "$ZSH/oh-my-zsh.sh" ]; then
    source "$ZSH/oh-my-zsh.sh"
fi

# System summary on interactive shell startup
if command -v fastfetch >/dev/null 2>&1 && [ -f "$HOME/.config/fastfetch/config.jsonc" ]; then
    fastfetch -c "$HOME/.config/fastfetch/config.jsonc"
fi

# FZF key bindings (CTRL+R)
if command -v fzf >/dev/null 2>&1; then
    source <(fzf --zsh 2>/dev/null) || true
fi

HISTFILE="$HOME/.zsh_history"
HISTSIZE=10000
SAVEHIST=10000
setopt appendhistory

# Modern ls aliases (fallback safely if lsd is not installed)
if command -v lsd >/dev/null 2>&1; then
    alias ls='lsd'
    alias l='ls -l'
    alias la='ls -a'
    alias lla='ls -la'
    alias lt='ls --tree'
fi

# User local binaries
export PATH="$HOME/.local/bin:$PATH"
[ -d "$HOME/.npm-global/bin" ] && export PATH="$HOME/.npm-global/bin:$PATH"
