---
name: draft-review
description: Draft a pending GitHub PR review in reona5's own review style (shields.io badges, short polite Japanese), from code-review findings or the user's points. Use when asked to write review comments on a PR as a draft.
---

レビューの指摘を、嶋田さん（reona5）の書き方で PR の pending レビューとして下書きする。提出は本人が行うので、作るのは下書きまで。

## 手順

### 1. 指摘を PR のコードで確かめる

指摘の元（`/code-review` の結果やユーザーの指示）は、手元の作業ツリーを読んで書かれていることがある。手元は別のブランチのことが多く、行番号や中身が PR とずれる。

- `gh api repos/<owner>/<repo>/pulls/<n> --jq '{headRefOid: .head.sha, author: .user.login, headRefName: .head.ref}'` で PR の最新コミットと作者を取る。クラウドでは `gh pr` が拒否されるので使わない
- `git fetch origin <headRefName>` のあと、該当ファイルは `git show <headRefOid>:<path>` で読む（作業ツリーは読まない）
- 指摘ごとに、そのコードが PR の最新コミットにあり、PR の変更に関係するかを確かめる。行番号は PR 側に合わせて付け直す
- 仕様や業務の流れ次第で問題かどうかが変わる指摘は、ask にして確かめる形にする
- 最新コミットで再現しない指摘は落とし、落とした理由をユーザーに伝える

指摘がすべて「載せる（行番号は PR 側）」か「落とす（理由あり）」に分かれたら終わり。

### 2. 付ける行が diff の中にあるか確かめる

インラインコメントは diff の hunk の中の行にしか付けられない。

```bash
gh api 'repos/<owner>/<repo>/pulls/<n>/files?per_page=100' \
  --jq '.[] | "\(.filename) \(.status) " + ([.patch // "" | scan("@@ -[0-9,]+ \\+([0-9]+),?([0-9]*)") | "\(.[0])+\(.[1])"] | join(" "))'
```

`開始行+行数` の範囲外の行は、範囲内の近い行（同じ関数の呼び出し側など）に移す。

### 3. 過去のレビューで口調を確かめる

```bash
gh api 'repos/<owner>/<repo>/pulls/comments?per_page=100&sort=created&direction=desc' \
  --jq '.[] | select(.user.login=="reona5") | .body' | head -80
```

下の「書き方」と食い違っていたら、過去のコメントの方に合わせる。

### 4. pending レビューを作る

- 既に reona5 の pending レビューがあると新しく作れない。`gh api repos/<owner>/<repo>/pulls/<n>/reviews --jq '.[] | select(.user.login=="reona5" and .state=="PENDING")'` で確かめ、あればユーザーに伝えて止める
- JSON はスクラッチパッドで組み立てる（日本語と改行を崩さないよう、シェルの文字列ではなくスクリプトで `json.dumps(..., ensure_ascii=False)` する）
- `event` を付けずに POST すると pending になる

```json
{
  "commit_id": "<headRefOid>",
  "body": "@<作者> \nコメントしました！",
  "comments": [
    { "path": "<path>", "line": 169, "side": "RIGHT", "body": "<バッジ>\n<本文>" }
  ]
}
```

```bash
gh api -X POST repos/<owner>/<repo>/pulls/<n>/reviews --input <json> --jq '{id,state,html_url}'
```

`state` が `PENDING` で返れば終わり。ユーザーには、レビューの URL と、コメントごとのバッジ・場所・要点を一覧で返す。

## 書き方

### バッジ

各コメントの 1 行目にバッジ画像だけを置き、2 行目から本文を書く。

| バッジ | 使うとき |
| --- | --- |
| `![must](https://img.shields.io/badge/review-must-critical)` | 直さないとマージできない（データが壊れる、500 になるなど） |
| `![should](https://img.shields.io/badge/review-should-orange)` | 直してほしい |
| `![imo](https://img.shields.io/badge/review-imo-yellowgreen)` | 個人の意見。直すかどうかは作者に任せる |
| `![suggest](https://img.shields.io/badge/review-suggest-yellow)` | 追加や別案の提案 |
| `![ask](https://img.shields.io/badge/review-ask-green)` | 意図や前提を確かめたい |
| `![nits](https://img.shields.io/badge/review-nits-inactive)` | 細かい点 |
| `![fyi](https://img.shields.io/badge/review-fyi-blue)` | 共有だけ |

`/code-review` の重要度はそのまま使わない。業務の流れや仕様の前提に依存する指摘は ask、作者の PR より前からある問題で今回少し広がっただけのものは imo にする。

### 本文

- 短く丁寧に書く。結びは「〜してください」「〜がよさそうです」「〜したいです」
- ask は「〜は意図通りでしょうか？」「〜することはありますか？」と質問にする
- 何が起きるかを具体的に書く（どの入力で、何が返る・何が見えなくなるか）。手順や複数の影響は箇条書きにする
- 同じ問題がほかの箇所にもあるときは、1 つのコメントの末尾に「〜も同様です」と書き、コメントを分けない
- 識別子はバッククォートで囲む。PR やコードへのリンクは本文にそのまま貼る
