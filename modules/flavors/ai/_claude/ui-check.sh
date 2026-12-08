# Stop hook: if TypeScript files changed, typecheck before Claude hands back.
# PATH (jq, grep, git, tsc) is injected by the nix wrapper in default.nix.
set -uo pipefail
input=$(cat)
# One retry per stop, so Claude is never trapped on types it cannot fix.
[ "$(jq -r '.stop_hook_active // false' <<<"$input")" = true ] && exit 0
cd "$(jq -r '.cwd // empty' <<<"$input")" 2>/dev/null || exit 0
[ -f tsconfig.json ] && [ -d node_modules ] || exit 0
git status --porcelain -- '*.ts' '*.tsx' 2>/dev/null | grep -q . || exit 0
# shortcut: nixpkgs tsc, may differ from the repo's TypeScript version; Vue/Svelte not covered, add vue-tsc/svelte-check if needed
if ! out=$(tsc --noEmit -p . 2>&1); then
  printf 'Typecheck failed, fix before stopping:\n%s\n' "$(head -c 4000 <<<"$out")" >&2
  exit 2
fi
exit 0
