# ── ble.sh (シンタックスハイライト + 候補表示) ─ 先頭で読み込む ──
[[ $- == *i* ]] && command -v blesh-share >/dev/null && \
  source "$(blesh-share)/ble.sh" --noattach

# Keep user-installed helper commands available in interactive shells.
case ":${PATH:-}:" in
  *":$HOME/.local/bin:"*) ;;
  *) export PATH="$HOME/.local/bin${PATH:+:$PATH}" ;;
esac

# Claude Code (skip permission prompts)
alias ccd='claude --dangerously-skip-permissions'

# ここから下は対話シェルだけ
[[ $- != *i* ]] && return

# ── 博麗神社の見た目 (紅白) ──────────────────────────────
# ls → eza (アイコン付き)
alias ls='eza --icons=auto --group-directories-first'
alias ll='eza -l --icons=auto --group-directories-first --git --time-style=relative'
alias la='eza -la --icons=auto --group-directories-first --git --time-style=relative'
alias tree='eza --tree --icons=auto'

# cat → bat (色付き)
export BAT_THEME="Catppuccin Mocha"
alias cat='bat --paging=never --style=plain'

alias grep='grep --color=auto'
alias diff='diff --color=auto'

# man もカラフルに
export MANPAGER="sh -c 'col -bx | bat -l man -p'"
export MANROFFOPT="-c"

# ── 便利もの ────────────────────────────────────
# fzf: Ctrl-R で履歴検索、Ctrl-T でファイル選択
eval "$(fzf --bash)"

# zoxide: z <ディレクトリ名の一部> でジャンプ
eval "$(zoxide init bash)"

HISTSIZE=10000
HISTCONTROL=ignoreboth:erasedups
shopt -s histappend

# ── プロンプト ──────────────────────────────────
source ~/.config/touhou-theme/init.sh   # テーマ切り替え (theme コマンド)
eval "$(starship init bash)"

# ── ごあいさつ (tmux の中や Claude Code からは出さない) ──
if [[ -z $TMUX && -z $CLAUDECODE && $SHLVL -le 2 ]]; then
  fastfetch
fi


# ── ble.sh 設定 & 起動 (最後) ───────────────────
if [[ ${BLE_VERSION-} ]]; then
  bleopt complete_auto_delay=100
  source ~/.config/touhou-theme/current/shell.sh
  ble-attach
fi
