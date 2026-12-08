#!/bin/sh
# Rex に「このペインのエージェントは再起動後にこのコマンドで再開できる」と伝える。
# Program Resume Protocol (OSC 7577) の報告を、エージェントのプロセスがいる端末へ書き込む。
# Rex はプロセスの終了を見て約 2 秒後に記録を消すので、終了時の報告は送らない。
# サーバーの再起動やクラッシュでは記録が残り、次の起動でそのペインに再開コマンドが打たれる。
#
#   rex-resume-report.sh hook       Codex の SessionStart フックから呼ぶ。stdin にフックの JSON が来る
#   rex-resume-report.sh pid PID    起動中の Claude Code か Codex の記録を、あとから入れる
#
# どんな失敗でも何も出さずに 0 で終わる。フックが失敗してもエージェントを止めないため。

set -u
# ps の出力を単語に分けるとき、* などをファイル名に展開させない
set -f

quit() { exit 0; }

command -v shasum >/dev/null 2>&1 || quit
command -v base64 >/dev/null 2>&1 || quit

b64() { printf '%s' "$1" | base64 | tr -d '\n'; }

# ps の args は空白で区切られるので、空白を含む引数は正しく分けられない。
# Claude Code と Codex のフラグの値に空白が入ることはまずないため、ここではそれで足りるとする
args_of() { ps -o args= -p "$1" 2>/dev/null; }

agent_of() {
  # shellcheck disable=SC2046 # 引数ごとに分けたいので、わざと引用しない
  set -- $(args_of "$1")
  [ $# -gt 0 ] || return 1
  case "${1##*/}" in
    claude) echo claude ;;
    codex) echo codex ;;
    *) return 1 ;;
  esac
}

# フックは sh や bash を挟んで起動されるので、親をたどってエージェント本体を探す
find_agent_pid() {
  p=$$
  while [ -n "$p" ] && [ "$p" -gt 1 ]; do
    if agent_of "$p" >/dev/null; then
      echo "$p"
      return 0
    fi
    p=$(ps -o ppid= -p "$p" 2>/dev/null | tr -d ' ')
  done
  return 1
}

# 再開コマンドの各引数を 1 行ずつ出す。headless の実行や、再開できない起動のしかたは 1 を返す。
# headless の実行(codex exec や claude -p)は同じペインで動いても対話のセッションではないので記録しない
resume_argv() {
  pid=$1 agent=$2 sid=$3
  # shellcheck disable=SC2046 # 引数ごとに分けたいので、わざと引用しない
  set -- $(args_of "$pid")
  shift
  case $agent in
    codex)
      # resume 以外のサブコマンド(exec や review など)は対話のセッションではない
      case "${1:-}" in
        resume) shift; case "${1:-}" in -* | '') ;; *) shift ;; esac ;;
        -* | '') ;;
        *) return 1 ;;
      esac
      printf '%s\n' codex resume "$sid"
      # フラグはそのまま渡し、Rex のルールに残すか捨てるかを決めさせる
      for a in "$@"; do
        case $a in
          --last) ;;
          *) printf '%s\n' "$a" ;;
        esac
      done
      ;;
    claude)
      printf '%s\n' claude --resume "$sid"
      # セッションを選ぶフラグは --resume に置き換える。ほかのフラグは Rex のルールが残すか捨てるかを決める
      skip=
      for a in "$@"; do
        if [ -n "$skip" ]; then skip=; continue; fi
        case $a in
          -p | --print) return 1 ;;
          -r | --resume) skip=1 ;;
          -c | --continue | --resume=*) ;;
          *) printf '%s\n' "$a" ;;
        esac
      done
      ;;
  esac
}

# 対象のプロセスの環境から変数を読む。pid モードでは別のペインのトークンが要るため
env_of() {
  ps eww -o command= -p "$1" 2>/dev/null | tr ' ' '\n' | sed -n "s/^$2=//p" | head -n 1
}

report() {
  pid=$1 sid=$2 token=$3 cwd=$4
  agent=$(agent_of "$pid") || quit
  [ -n "$token" ] || quit
  printf '%s' "$sid" | grep -Eq '^[0-9a-f-]{36}$' || quit

  tty=$(ps -o tty= -p "$pid" 2>/dev/null | tr -d ' ')
  case $tty in '' | '??') quit ;; esac
  [ -w "/dev/$tty" ] || quit

  argv=
  resume_argv "$pid" "$agent" "$sid" > "${TMPDIR:-/tmp}/rex-resume.$$" || { rm -f "${TMPDIR:-/tmp}/rex-resume.$$"; quit; }
  while IFS= read -r a; do
    argv="${argv:+$argv,}$(b64 "$a")"
  done < "${TMPDIR:-/tmp}/rex-resume.$$"
  rm -f "${TMPDIR:-/tmp}/rex-resume.$$"

  body="pid=$pid:time=$(date +%s):argv=$argv"
  [ -n "$cwd" ] && body="$body:cwd=$(b64 "$cwd")"
  # トークンはコマンドラインに載せず標準入力で渡す。ほかのプロセスから ps で見えないようにするため
  mac=$(printf '%s:%s' "$body" "$token" | shasum -a 256 | cut -c1-64)
  # shellcheck disable=SC1003 # 末尾の \\ は ST の一部で、引用符のエスケープではない
  printf '\033]7577;%s:mac=%s\033\\' "$body" "$mac" > "/dev/$tty" 2>/dev/null
}

case "${1:-}" in
  hook)
    [ -n "${OSC7577_TOKEN:-}" ] || quit
    command -v jq >/dev/null 2>&1 || quit
    input=$(cat)
    sid=$(printf '%s' "$input" | jq -r '.session_id // empty' 2>/dev/null)
    cwd=$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null)
    pid=$(find_agent_pid) || quit
    report "$pid" "$sid" "$OSC7577_TOKEN" "$cwd"
    ;;
  pid)
    pid=${2:-}
    [ -n "$pid" ] || quit
    sid=${3:-}
    if [ -z "$sid" ] && [ "$(agent_of "$pid")" = claude ]; then
      # Claude Code は起動中のセッションを ~/.claude/sessions/<pid>.json に書いている
      sid=$(jq -r '.sessionId // empty' "$HOME/.claude/sessions/$pid.json" 2>/dev/null)
    fi
    cwd=$(lsof -a -p "$pid" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p')
    report "$pid" "$sid" "$(env_of "$pid" OSC7577_TOKEN)" "$cwd"
    ;;
esac
exit 0
