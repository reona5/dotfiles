#!/bin/sh
# 会話で固まったドキュメント（仕様・設計資料など）を、現在ブランチに紐づく
# GitHub issue のコメントとして投稿する。
#
# 使い方: post-comment.sh <body-file> [issue-number]
#   <body-file> … 投稿する Markdown 本文のファイル。
#   [issue-number] … 渡すとブランチ名より優先する。
#
# ブランチ名から issue 番号を推定し（grill 系 skill の resolve-issue.sh と同じ規則）、
# REST API で投稿してコメント URL を標準出力に出す。
# 呼び出し側（skill）が AskUserQuestion で投稿可否を確認済みである前提。

body="$1"
[ -n "$body" ] || { echo "usage: post-comment.sh <body-file> [issue-number]" >&2; exit 2; }
[ -f "$body" ] || { echo "body file not found: $body" >&2; exit 2; }

num="$2"
if [ -z "$num" ]; then
  branch=$(git branch --show-current 2>/dev/null) || { echo "not a git repository" >&2; exit 1; }
  [ -n "$branch" ] || { echo "detached HEAD / branch を特定できません" >&2; exit 1; }

  # クラウドのスレッドのブランチ名は末尾が乱数で、issue 番号ではない。
  case "$branch" in claude/*) echo "issue 番号を引数で渡してください: $branch" >&2; exit 1 ;; esac

  # 2 桁以上の最初の数字列を issue 番号候補にする（resolve-issue.sh と揃える）。
  num=$(printf '%s\n' "$branch" | grep -oE '[0-9]{2,}' | head -n1)
  [ -n "$num" ] || { echo "branch にissue番号が見つかりません: $branch" >&2; exit 1; }
fi

command -v gh >/dev/null 2>&1 || { echo "gh コマンドが見つかりません" >&2; exit 1; }

# クラウドでは GraphQL を使う `gh issue comment` が拒否されるので、REST で投稿する。
gh api --method POST "repos/{owner}/{repo}/issues/$num/comments" -F body=@"$body" --jq .html_url
