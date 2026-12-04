#!/usr/bin/env bash
# Stop: when code is uncommitted, run the typecheck and Biome before the turn ends. A failure
# sends Claude back with the errors (exit 2). Spec-only work and a clean tree cost nothing.
# Unit tests, build and container stay with `npm run check` (CLAUDE.md §4).
set -u
root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
cd "$root" || exit 0
input="$(cat)"
# A second stop after this hook already blocked once: let it through, never loop.
active="$(printf '%s' "$input" | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{try{process.stdout.write(String(JSON.parse(s).stop_hook_active===true))}catch{process.stdout.write("false")}})')"
[ "$active" = true ] && exit 0
[ -d node_modules ] || exit 0
changed="$(git status --porcelain -- src tests tools '*.ts' '*.json' 2>/dev/null)"
[ -n "$changed" ] || exit 0
out="$(npm run --silent typecheck 2>&1 && npx --no-install biome check . 2>&1)" || {
  printf 'The stop check failed (typecheck or Biome) on uncommitted code:\n%s\n' \
    "$(printf '%s\n' "$out" | tail -n 40)" >&2
  exit 2
}
exit 0
