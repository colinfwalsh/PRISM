#!/usr/bin/env bash
#
# Checks the skills and the installer. Uses temporary folders only: your own tools are not touched.

set -uo pipefail
cd "$(dirname "$0")" || exit 1

T="$(mktemp -d)" || exit 1
trap 'rm -rf "$T"' EXIT
failed=0

check() { # description command...
  local what="$1"; shift
  if "$@" >/dev/null 2>&1; then
    printf 'ok    %s\n' "$what"
  else
    printf 'FAIL  %s\n' "$what"
    failed=1
  fi
}
not() { ! "$@"; }

# Every path the installer can write to is inside $T.
install() {
  HOME="$T/home" CLAUDE_HOME="$T/claude" CODEX_SKILLS="$T/codex/skills" \
    ANTIGRAVITY_SKILLS="$T/antigravity/skills" PRISM_HOME="$T/prism" \
    /bin/bash ./install.sh "$@" > "$T/out" 2>&1 < /dev/null
}
fresh() { (cd "$T" && rm -rf home claude codex antigravity prism to elsewhere); mkdir -p "$T/home"; }
snapshot() { (cd "$T" && find claude codex antigravity prism -type f -exec shasum {} + 2>/dev/null | sort); }

# ── Skills and agents ────────────────────────────────────────────────────────

section() { awk -v h="## $2" '$0 == h {on=1} on && /^## / && $0 != h {on=0} on' "$1"; }
same_section() { # heading files...
  local heading="$1" first="$2" file
  shift
  [ -n "$(section "$first" "$heading")" ] || return 1
  for file in "$@"; do
    [ "$(section "$file" "$heading")" = "$(section "$first" "$heading")" ] || return 1
  done
}

for file in skills/*/SKILL.md; do
  name="$(basename "$(dirname "$file")")"
  check "$name: the name matches its folder" grep -qx "name: $name" "$file"
  check "$name: the name fits the Agent Skills format" grep -qxE '[a-z0-9]+(-[a-z0-9]+)*' <<< "$name"
  check "$name: only a name and a description" test "$(awk '/^---$/ {n++; next} n == 1' "$file" | cut -d: -f1 | tr '\n' ' ')" = "name description "
  check "$name: the description fits in 1024 characters" test "$(grep '^description: ' "$file" | wc -c)" -lt 1024
done
for file in agents/*.md; do
  check "$(basename "$file" .md): the name matches its file" grep -qx "name: $(basename "$file" .md)" "$file"
done
check "every skill says the same about where documents go" \
  same_section "Where documents go" skills/{create-plan,implement-plan,validate-plan,wrap}/SKILL.md
check "every skill says the same about working alone" \
  same_section "If nobody is there to answer" skills/{create-plan,implement-plan}/SKILL.md

# ── A first install ──────────────────────────────────────────────────────────

fresh
install --claude --codex --antigravity --to "$T/to"
check "installs without errors" test $? = 0
for name in create-plan implement-plan validate-plan create-handoff wrap; do
  for root in claude/skills codex/skills antigravity/skills to; do
    check "$name is in $root" cmp "skills/$name/SKILL.md" "$T/$root/$name/SKILL.md"
  done
done
check "agents go to Claude Code" test -f "$T/claude/agents/coder-agent.md"
check "agents go nowhere else" not test -e "$T/codex/skills/agents"

before="$(snapshot)"
install --claude --codex --antigravity
check "a second install changes nothing" test "$before" = "$(snapshot)"
check "a second install says so" grep -q "0 installed" "$T/out"

# ── Your own files ───────────────────────────────────────────────────────────

fresh
mkdir -p "$T/claude/skills/wrap" "$T/claude/skills/mine" "$T/codex/skills/wrap"
echo "my claude wrap" > "$T/claude/skills/wrap/SKILL.md"
echo "my codex wrap" > "$T/codex/skills/wrap/SKILL.md"
echo "mine" > "$T/claude/skills/mine/SKILL.md"
install --claude --codex
check "a file of yours with the same name is kept" grep -rqx "my claude wrap" "$T/prism/set-aside"
check "also when two tools have one" grep -rqx "my codex wrap" "$T/prism/set-aside"
check "PRISM's file is in its place" cmp skills/wrap/SKILL.md "$T/claude/skills/wrap/SKILL.md"
check "your other skills are left alone" grep -qx "mine" "$T/claude/skills/mine/SKILL.md"

echo "changed" >> "$T/claude/skills/create-plan/SKILL.md"
install --claude --uninstall
check "uninstall removes PRISM's files" not test -e "$T/claude/skills/wrap"
check "uninstall keeps a file you changed" grep -qx "changed" "$T/claude/skills/create-plan/SKILL.md"
check "uninstall keeps your other skills" test -f "$T/claude/skills/mine/SKILL.md"
check "uninstall touches only the tool you name" test -f "$T/codex/skills/create-plan/SKILL.md"

fresh
mkdir -p "$T/elsewhere" "$T/claude/skills"
echo "linked" > "$T/elsewhere/SKILL.md"
ln -s "$T/elsewhere" "$T/claude/skills/wrap"
install --claude
check "a linked skill is left alone" grep -qx "linked" "$T/elsewhere/SKILL.md"

# ── Coming from a version without a manifest (the last one was 8f81407) ──────

old() { mkdir -p "$(dirname "$T/claude/$2")"; git show "8f81407:$1" > "$T/claude/$2"; }
if git cat-file -e 8f81407 2>/dev/null; then
  fresh
  old commands/create_plan.md commands/create_plan.md
  old commands/iterate_plan.md commands/iterate_plan.md
  old agents/codebase-analyzer.md agents/codebase-analyzer.md
  old skills/rlm-recursive-context/SKILL.md skills/rlm-recursive-context/SKILL.md
  old commands/create_plan.md commands/create_plan.md.bak.20260628-214229
  old skills/rlm-recursive-context/SKILL.md skills/rlm-recursive-context.bak.20260628-214229/SKILL.md
  echo "my change" >> "$T/claude/commands/iterate_plan.md"
  echo "mine" > "$T/claude/commands/mine.md"
  echo "mine" > "$T/claude/commands/mine.md.bak.20260628-214229"

  before="$(snapshot)"
  install --claude --clean-backups --dry-run
  check "a dry run changes nothing" test "$before" = "$(snapshot)"

  install --claude
  check "old commands go" not test -e "$T/claude/commands/create_plan.md"
  check "old skills go, with their folder" not test -e "$T/claude/skills/rlm-recursive-context"
  check "agents are replaced" cmp agents/codebase-analyzer.md "$T/claude/agents/codebase-analyzer.md"
  check "an old command you changed stays" grep -qx "my change" "$T/claude/commands/iterate_plan.md"
  check "your own command stays" test -f "$T/claude/commands/mine.md"
  check "no new .bak copies" test "$(find "$T/claude" -name '*.bak.*' | wc -l)" -eq 3

  install --clean-backups
  check "backups are not deleted without a yes" test "$(find "$T/claude" -name '*.bak.*' | wc -l)" -eq 3
  install --clean-backups --yes
  check "backups of PRISM's files go" test "$(find "$T/claude" -name '*.bak.*' | wc -l)" -eq 1
  check "a backup of your file stays" test -f "$T/claude/commands/mine.md.bak.20260628-214229"

  # The browser review tool, which PRISM no longer has.
  review_tool() {
    fresh
    old diff-review/server/cli.mjs diff-review/server/cli.mjs
    mkdir -p "$T/claude/diff-review/dist" "$T/claude/diff-review/server.bak.20260628-214229"
    echo "built" > "$T/claude/diff-review/dist/index.html"
    echo "mine" > "$T/claude/diff-review/server.bak.20260628-214229/server.mjs"
  }
  hook='{"type":"command","command":"node \"/x/diff-review/server/notify-hook.mjs\""}'
  review_tool
  echo '{"model":"m","hooks":{"Notification":[{"hooks":['"$hook"']},{"hooks":[{"command":"mine"}]}],"Stop":[1]}}' \
    > "$T/claude/settings.json"
  install --claude
  check "the review tool goes" not test -e "$T/claude/diff-review"
  check "what wasn't PRISM's in it is kept" grep -rqx "mine" "$T/prism/set-aside"
  check "its hook goes and every other setting stays" test \
    "$(node -p "JSON.stringify(JSON.parse(fs.readFileSync('$T/claude/settings.json')))")" = \
    '{"model":"m","hooks":{"Notification":[{"hooks":[{"command":"mine"}]}],"Stop":[1]}}'
  review_tool
  echo '{ broken' > "$T/claude/settings.json"
  install --claude
  check "settings that can't be read are left alone" grep -qx "{ broken" "$T/claude/settings.json"
  check "and then the tool stays too" test -f "$T/claude/diff-review/server/cli.mjs"
else
  echo "skip  coming from an older version (this copy has no history)"
fi

# ── Mistakes ─────────────────────────────────────────────────────────────────

fresh
install --nonsense
check "an unknown option is an error" test $? != 0
mkdir -p "$T/claude"
install
check "without a tool and without a person it stops" test $? != 0
check "and installs nothing" not test -e "$T/claude/skills"

echo
if [ "$failed" = 0 ]; then echo "All checks passed."; else echo "Some checks failed."; fi
exit "$failed"
