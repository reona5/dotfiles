---
name: to-ticket
description: Post a document from the conversation (仕様, 設計資料, notes) as a collapsed comment on the branch's linked GitHub issue.
disable-model-invocation: true
---

Post a document that crystallised in this conversation — a 仕様 from `/to-spec`,
設計資料, or similar — as a **comment on the branch's linked GitHub issue**.

## 1. Determine what to post

The document is usually the most recent deliverable in the conversation. If it's
ambiguous which one I mean, ask.

## 2. Format the comment body

Docs get long and would make the issue noisy, so keep the **first view simple**: a
short visible header line naming the **activity** that produced this, then the
document collapsed inside one `<details>` block with a plain summary naming the
document type — `仕様`, `設計資料`, etc. No item counts, no English labels, no
decoration.

Never put a custom skill name in the header — `/to-spec`, `/deliver` and friends mean
nothing to the rest of the team. For a document that came out of a grilling session
(the usual case) write `` `/grilling` セッション ``; if it didn't, write a short plain
line saying what it is instead.

```md
`/grilling` セッション

<details>
<summary>仕様</summary>

...document body...

</details>
```

GitHub only renders the markdown inside `<details>` if there is a **blank line
after `<summary>...</summary>`** and before `</details>` — keep those blank lines.

## 3. Confirm and post ✋

Show me the assembled body, then ask a yes/no confirmation before posting, with
**Yes as the recommended default** — use the selection dialog (`AskUserQuestion`, or
`request_decision` in a Claude project thread) and list the "Yes, post to
issue #N" option first, marked `(推奨)`. On **Yes**, write the body to a temp file
and post it:

```sh
<skill-dir>/post-comment.sh <body-file> [issue-number]
```

`<skill-dir>` is the directory holding this SKILL.md.

Report the comment URL it prints. On **No**, leave the document in the
conversation and offer to revise it. Do not post.

If the branch has no resolvable issue number, the script fails with a message —
in that case ask me for the issue number and pass it as the second argument, after the
same confirmation. Branches in cloud threads (`claude/...`) never encode one.
