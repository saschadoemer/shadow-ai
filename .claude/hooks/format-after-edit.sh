#!/usr/bin/env bash
# PostToolUse on Edit|Write|MultiEdit: format the file Claude just wrote and apply Biome's safe
# fixes (import order), so formatting never costs a turn. It never blocks: lint errors that
# need a decision surface in the stop check (check-before-stop.sh) and in `npm run check`.
set -u
root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
biome="$root/node_modules/.bin/biome"
file="$(node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{try{process.stdout.write(JSON.parse(s).tool_input?.file_path??"")}catch{}})')"
case "$file" in
  *.ts | *.js | *.mjs | *.json) ;;
  *) exit 0 ;;
esac
[ -x "$biome" ] && [ -f "$file" ] || exit 0
"$biome" check --write --no-errors-on-unmatched "$file" >/dev/null 2>&1
exit 0
