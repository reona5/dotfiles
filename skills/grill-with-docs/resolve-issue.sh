#!/bin/sh
# 現在の git ブランチから GitHub issue 番号を推定し、あれば issue 内容を出力する。
# grill-with-docs が grilling の前に呼ぶ。出力があれば材料に使い、無ければ issue 無しとして進める。
#
# 例: feat/2105-insight-index -> 2105 / fix/1234 -> 1234 / 1234-foo -> 1234
# 数字が無い・issue として解決できない（未認証/非GitHub/PR番号違い等）場合は無出力で終了。

# 使い方: resolve-issue.sh [issue-number]
#   番号を渡すとブランチ名より優先する。

num="$1"
if [ -z "$num" ]; then
  branch=$(git branch --show-current 2>/dev/null) || exit 0
  [ -n "$branch" ] || exit 0

  # クラウドのスレッドのブランチ名は末尾が乱数で、issue 番号ではない。
  case "$branch" in claude/*) exit 0 ;; esac

  # 2 桁以上の最初の数字列を issue 番号候補にする（単発の 1 桁やバージョンの誤検出を避ける）。
  num=$(printf '%s\n' "$branch" | grep -oE '[0-9]{2,}' | head -n1)
fi
[ -n "$num" ] || exit 0

command -v gh >/dev/null 2>&1 || exit 0

# issue を取得（解決できなければ黙って終了 = issue 無し扱い）
# クラウドでは GraphQL を使う `gh issue view` が拒否されるので、REST で取る。
issue=$(gh api "repos/{owner}/{repo}/issues/$num" 2>/dev/null) || exit 0
comments=$(gh api "repos/{owner}/{repo}/issues/$num/comments?per_page=100" 2>/dev/null) || comments='[]'
# REST は PR も issue として返すので、PR は除く。
json=$(printf '%s\n%s' "$issue" "$comments" | jq -s '
  select(.[0].pull_request == null) | .[0] + {comments: .[1]}' 2>/dev/null) || exit 0
[ -n "$json" ] || exit 0

printf '%s' "$json" | jq -r '
  "## Linked issue #\(.number): \(.title)  [\(.state)]",
  "URL: \(.html_url)",
  (if (.labels | length) > 0 then "Labels: " + (.labels | map(.name) | join(", ")) else empty end),
  "",
  (.body // "(no body)"),
  (if (.comments | length) > 0
     then "", "### Comments", (.comments[] | "- @\(.user.login): \(.body)")
     else empty end)
' 2>/dev/null
