#!/usr/bin/env bash
# Send one text file to Gemini 4 through cursor-agent and save the review.
# Usage: gemini.sh <file> [-m model] [-p prompt.md] [-o out.md]
set -euo pipefail

here=$(cd "$(dirname "$0")/.." && pwd)
file=$1; shift
model=gemini-4-neon-medium
prompt=$here/prompt-article.md
out=${TMPDIR:-/tmp}/$(basename "${file%.*}").gemini.md
while getopts "m:p:o:" opt; do
  case $opt in
    m) model=$OPTARG ;;
    p) prompt=$OPTARG ;;
    o) out=$OPTARG ;;
    *) exit 2 ;;
  esac
done

# An empty working directory keeps the agent from reading neighbouring files,
# which it otherwise does on its own and bills for.
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# HTML comments hold private working notes in drafts, so they never leave the machine.
body=$(python3 -c 'import re,sys; print(re.sub(r"<!--.*?-->", "", open(sys.argv[1]).read(), flags=re.S).strip())' "$file")

# Long input must go through stdin: passing it as an argument makes cursor-agent exit 137.
cd "$work"
{ cat "$prompt"; printf '\n%s\n' "$body"; } |
  cursor-agent -p --trust --mode ask --model "$model" > "$out"
echo "$out"
