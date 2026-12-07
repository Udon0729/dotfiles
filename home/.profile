# Keep user-installed helper commands available in login shells.
export PATH="$HOME/.local/bin${PATH:+:$PATH}"

# ログインシェル (SSH 等) でも ~/.bashrc の見た目・テーマを読み込む
if [ -n "$BASH_VERSION" ] && [ -f "$HOME/.bashrc" ]; then
  . "$HOME/.bashrc"
fi
