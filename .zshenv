# zmodload zsh/zprof && zprof

#
# Defines environment variables.
#

export LANG=en_US.UTF-8
export EDITOR=nvim
export VISUAL=nvim
export XDG_CONFIG_HOME=$HOME/.config
export XDG_CACHE_HOME=$HOME/.cache
export XDG_DATA_HOME=$HOME/.local/share
export STARSHIP_CONFIG=$HOME/.zsh/starship/config.toml
export GPG_TTY=$TTY # commit signing ($TTY は zsh 組み込みでプロセス起動不要)
export PNPM_HOME=$HOME/.config/pnpm/5/node_modules/.bin
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PNPM_HOME:$PATH"
export PATH="$HOME/.local/share/mise/shims:$PATH"
export PATH="$HOME/.bin.local:$PATH"
# rex CLI のディレクトリを PATH に通す。Rex のペイン内では Rex が REX_BIN_DIR で渡すが、
# Claude Desktop など Rex の外で起動したシェルでは空なので、同じ場所を既定値にする。
# アプリ本体に同梱の rex ではなくこちらを使うのは、動いているサーバーと版を揃えるため
_rex_bin_dir="${REX_BIN_DIR:-$HOME/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS}"
[[ -x "$_rex_bin_dir/rex" ]] && export PATH="$_rex_bin_dir:$PATH"
unset _rex_bin_dir
# Install JSR dependencies for zeno.zsh
export DENO_TLS_CA_STORE=system

# Mac mini は MacBook から herdr 越しに使うので、URL を開く挙動が起きると
# 手元では見えない Mac mini 側の Chrome が立ち上がってしまう。
# ブラウザを開かせず URL を端末に出させる ($HOST は zsh 組み込みでプロセス起動不要)
if [[ ${HOST%%.*} == silen-mac-mini ]]; then
  export BROWSER=echo
fi

[[ -f "$HOME/.cargo/env" ]] && . "$HOME/.cargo/env"

# NVIDIA NOCA は Docker の場所を DOCKER_HOST の絶対パスの unix:// からしか読まず、
# docker context の設定は見ないので、Docker Desktop のソケットを明示する。
# Docker Desktop が無いマシンでは設定しない
[[ -d "$HOME/.docker/run" ]] && export DOCKER_HOST="unix://$HOME/.docker/run/docker.sock"
# NOCA が cosign を探すのは /usr/bin と /usr/local/bin と /opt/homebrew/bin だけで、
# 版を v3.1.3 に合わせるため ~/.local/bin に直接置いた cosign は見つけられない
[[ -x "$HOME/.local/bin/cosign" ]] && export NOCA_COSIGN_BIN="$HOME/.local/bin/cosign"
