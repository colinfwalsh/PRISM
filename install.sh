#!/usr/bin/env bash
#
# PRISM installer. Run ./install.sh --help for the options.
#
# It keeps a list of what it installed (.prism-manifest) in each place. That is how a later
# run knows what to replace and what to remove. A file that is not an unchanged PRISM file is
# never overwritten or deleted: it is left alone, or moved to ~/.prism/set-aside first.
#
# Works with the bash 3.2 that macOS ships.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

CLAUDE_HOME="${CLAUDE_HOME:-$HOME/.claude}"
CODEX_SKILLS="${CODEX_SKILLS:-$HOME/.agents/skills}"
ANTIGRAVITY_SKILLS="${ANTIGRAVITY_SKILLS:-$HOME/.gemini/config/skills}"
PRISM_HOME="${PRISM_HOME:-$HOME/.prism}"

MANIFEST=".prism-manifest"
STAMP="$(date +%Y%m%d-%H%M%S)"

# Everything earlier versions copied into Claude Code, before there was a manifest.
EARLIER_FILES="
commands/create_handoff.md commands/create_plan.md commands/diff_review.md
commands/implement_plan.md commands/iterate_plan.md commands/local_review.md
commands/quick_loop.md commands/research_codebase.md commands/resume_handoff.md
commands/validate_plan.md
agents/architecture-agent.md agents/codebase-locator.md agents/codebase-pattern-finder.md
agents/diff-review-agent.md agents/thoughts-analyzer.md agents/thoughts-locator.md
agents/utility-agent.md agents/web-search-researcher.md
skills/rlm-recursive-context/SKILL.md
"

DRY_RUN=0
ASSUME_YES=0

# ── Output ───────────────────────────────────────────────────────────────────

if [ -t 1 ]; then
  BOLD=$'\033[1m'; DIM=$'\033[2m'; RESET=$'\033[0m'
  RED=$'\033[38;5;203m'; ORANGE=$'\033[38;5;215m'; YELLOW=$'\033[38;5;221m'
  GREEN=$'\033[38;5;120m'; BLUE=$'\033[38;5;75m'; PURPLE=$'\033[38;5;141m'
else
  BOLD=''; DIM=''; RESET=''
  RED=''; ORANGE=''; YELLOW=''; GREEN=''; BLUE=''; PURPLE=''
fi

say()  { printf '%s\n' "$*"; }
note() { printf '  %s\n' "$*"; }
warn() { printf '  %s! %s%s\n' "$YELLOW" "$*" "$RESET"; }
die()  { printf '%s%s%s\n' "$RED" "$*" "$RESET" >&2; exit 1; }

print_logo() {
  printf "\n"
  printf "${BOLD}${PURPLE}██████╗ ██████╗ ██╗███████╗███╗   ███╗${RESET}      ╱│\n"
  printf "${BOLD}${PURPLE}██╔══██╗██╔══██╗██║██╔════╝████╗ ████║${RESET}     ╱ │  ${RED}━━━━━${RESET} Plan\n"
  printf "${BOLD}${PURPLE}██████╔╝██████╔╝██║███████╗██╔████╔██║${RESET}    ╱  │ ${ORANGE}━━━━━━${RESET} Research\n"
  printf "${BOLD}${PURPLE}██╔═══╝ ██╔══██╗██║╚════██║██║╚██╔╝██║${RESET}   ╱   │${YELLOW}━━━━━━━${RESET} Implement\n"
  printf "${BOLD}${PURPLE}██║     ██║  ██║██║███████║██║ ╚═╝ ██║${RESET}  ╱    │ ${GREEN}━━━━━━${RESET} Synthesize\n"
  printf "${BOLD}${PURPLE}╚═╝     ╚═╝  ╚═╝╚═╝╚══════╝╚═╝     ╚═╝${RESET} ╱_____│  ${BLUE}━━━━━${RESET} Maintain\n"
  printf "\n"
}

print_help() {
  cat <<EOF
Installs PRISM's skills and agents into your coding tools.

  ./install.sh                  the tools found on this computer, after asking
  ./install.sh --claude         Claude Code    $CLAUDE_HOME
  ./install.sh --codex          Codex          $CODEX_SKILLS
  ./install.sh --antigravity    Antigravity    $ANTIGRAVITY_SKILLS
  ./install.sh --to <folder>    any other tool that reads SKILL.md folders

  --uninstall        remove what PRISM installed
  --clean-backups    remove the .bak copies that earlier versions left in Claude Code
  --dry-run          show what would happen and change nothing
  --yes              don't ask

Options can be combined. CLAUDE_HOME, CODEX_SKILLS, ANTIGRAVITY_SKILLS and PRISM_HOME
change the folders.
EOF
}

confirm() {
  [ "$DRY_RUN" = 1 ] && return 0
  [ "$ASSUME_YES" = 1 ] && return 0
  [ -t 0 ] || die "Nobody is here to ask. Name the tools, or add --yes."
  printf '%s [Y/n] ' "$1"
  local answer
  read -r answer
  case "$answer" in ''|y|Y|yes|Yes) return 0 ;; *) return 1 ;; esac
}

run() { [ "$DRY_RUN" = 1 ] || "$@"; }
done_or_would() { # past-tense verb, file
  if [ "$DRY_RUN" = 1 ]; then note "would be $1: $2"; else note "$1 $2"; fi
}

# ── Whose file is it? ────────────────────────────────────────────────────────

hash_of() { git hash-object --no-filters -- "$1" 2>/dev/null || shasum "$1" | cut -d' ' -f1; }

# True when the file is exactly what PRISM installed, in this version or any earlier one.
is_ours() { # file root rel
  local hash
  hash="$(hash_of "$1")"
  if [ -f "$2/$MANIFEST" ] && grep -qxF "$hash $3" "$2/$MANIFEST"; then return 0; fi
  git -C "$SCRIPT_DIR" cat-file -e "$hash^{blob}" 2>/dev/null
}

# True when a file or folder holds nothing but unchanged PRISM files, so nothing of yours is lost.
only_our_files() {
  local file
  while IFS= read -r file; do
    is_ours "$file" "$CLAUDE_HOME" "-" || return 1
  done < <(find "$1" -type f)
}

# ── Install ──────────────────────────────────────────────────────────────────

# Prints "source<TAB>destination" for every file a target gets.
files_for() { # claude|skills root
  local file name
  for file in "$SCRIPT_DIR"/skills/*/SKILL.md; do
    name="$(basename "$(dirname "$file")")"
    if [ "$1" = claude ]; then
      printf '%s\tskills/%s/SKILL.md\n' "$file" "$name"
    else
      printf '%s\t%s/SKILL.md\n' "$file" "$name"
    fi
  done
  if [ "$1" = claude ]; then
    for file in "$SCRIPT_DIR"/agents/*.md; do
      printf '%s\tagents/%s\n' "$file" "$(basename "$file")"
    done
  fi
}

remove_file() { # root rel
  if [ -L "$1/$2" ] || [ -L "$(dirname "$1/$2")" ]; then
    warn "$2 is a link, left alone"
  elif is_ours "$1/$2" "$1" "$2"; then
    run rm -f "$1/$2"
    # A skill has a folder of its own. Never remove the shared folders above it.
    case "$2" in */SKILL.md) run rmdir "$(dirname "$1/$2")" 2>/dev/null || true ;; esac
    done_or_would removed "$2"
  else
    warn "$2 was changed by you, left alone"
  fi
}

install_into() { # label claude|skills root
  local label="$1" kind="$2" root="$3" new src rel dest hash aside
  local same=0 written=0
  case "$root" in /*) ;; *) root="$PWD/$root" ;; esac
  new="$(mktemp)"
  say ""
  say "${BOLD}$label${RESET} ${DIM}$root${RESET}"

  while IFS=$'\t' read -r src rel; do
    dest="$root/$rel"
    if [ -L "$dest" ] || [ -L "$(dirname "$dest")" ]; then
      warn "$rel is a link, left alone"
      continue
    fi
    printf '%s %s\n' "$(hash_of "$src")" "$rel" >> "$new"
    if [ -f "$dest" ] && cmp -s "$src" "$dest"; then
      same=$((same + 1))
      continue
    fi
    if [ -e "$dest" ] && ! is_ours "$dest" "$root" "$rel"; then
      aside="$PRISM_HOME/set-aside/$STAMP$root/$rel"
      run mkdir -p "$(dirname "$aside")"
      run mv "$dest" "$aside"
      warn "$rel was not PRISM's or was changed by you. Your copy: $aside"
    fi
    run mkdir -p "$(dirname "$dest")"
    run cp "$src" "$dest"
    written=$((written + 1))
    done_or_would installed "$rel"
  done < <(files_for "$kind" "$root")

  # What an earlier version installed and this one doesn't have.
  {
    [ ! -f "$root/$MANIFEST" ] || cut -d' ' -f2- "$root/$MANIFEST"
    [ "$kind" != claude ] || printf '%s\n' $EARLIER_FILES
  } | sort -u | while read -r rel; do
    [ -e "$root/$rel" ] || continue
    cut -d' ' -f2- "$new" | grep -qxF "$rel" || remove_file "$root" "$rel"
  done

  [ "$kind" != claude ] || remove_review_tool

  [ "$DRY_RUN" = 1 ] || { mkdir -p "$root"; cp "$new" "$root/$MANIFEST"; }
  rm -f "$new"
  if [ "$DRY_RUN" = 1 ]; then
    say "$written to install, $same already up to date"
  else
    say "${GREEN}✓${RESET} $written installed, $same already up to date"
  fi
}

uninstall_from() { # label root
  local rel
  say ""
  say "${BOLD}$1${RESET} ${DIM}$2${RESET}"
  if [ ! -f "$2/$MANIFEST" ]; then
    note "nothing installed by this version"
    return 0
  fi
  while read -r rel; do
    [ ! -e "$2/$rel" ] || remove_file "$2" "$rel"
  done < <(cut -d' ' -f2- "$2/$MANIFEST")
  run rm -f "$2/$MANIFEST"
}

# ── The browser review tool ──────────────────────────────────────────────────
# Earlier versions installed one in Claude Code, with a notification hook. PRISM no longer has it.

remove_review_hook() {
  node - "$CLAUDE_HOME/settings.json" <<'JS'
const { readFileSync, writeFileSync } = require("node:fs");
const file = process.argv[2];
let settings;
try {
  settings = JSON.parse(readFileSync(file, "utf8"));
} catch (error) {
  process.exit(error.code === "ENOENT" ? 0 : 1);
}
const entries = settings?.hooks?.Notification;
if (!Array.isArray(entries)) process.exit(0);

const isOurs = (hook) => String(hook?.command).includes("diff-review/server/notify-hook.mjs");
const kept = entries.flatMap((entry) => {
  if (!Array.isArray(entry?.hooks) || !entry.hooks.some(isOurs)) return [entry];
  const hooks = entry.hooks.filter((hook) => !isOurs(hook));
  return hooks.length ? [{ ...entry, hooks }] : [];
});
if (JSON.stringify(kept) === JSON.stringify(entries)) process.exit(0);

if (kept.length) settings.hooks.Notification = kept;
else delete settings.hooks.Notification;
if (!Object.keys(settings.hooks).length) delete settings.hooks;
writeFileSync(file, JSON.stringify(settings, null, 2) + "\n");
JS
}

remove_review_tool() {
  local tool="$CLAUDE_HOME/diff-review" entry name aside
  [ -d "$tool" ] && [ ! -L "$tool" ] || return 0
  if [ "$DRY_RUN" = 0 ] && ! remove_review_hook 2>/dev/null; then
    warn "diff-review stays: its notification hook could not be removed from settings.json"
    return 0
  fi
  done_or_would removed "the notification hook of diff-review"
  while IFS= read -r entry; do
    name="$(basename "$entry")"
    case "$name" in
      dist|dist.bak.*|.session.json) ;; # made by PRISM's tool, so not in the repository
      *)
        if ! only_our_files "$entry"; then
          aside="$PRISM_HOME/set-aside/$STAMP$tool"
          run mkdir -p "$aside"
          run mv "$entry" "$aside/$name"
          warn "diff-review/$name is not an unchanged PRISM file. Your copy: $aside/$name"
          continue
        fi
        ;;
    esac
    run rm -rf "$entry"
  done < <(find "$tool" -mindepth 1 -maxdepth 1)
  run rmdir "$tool"
  done_or_would removed diff-review
}

# ── Copies left by earlier versions ──────────────────────────────────────────

list_backups() {
  local dir
  for dir in commands agents skills; do
    [ ! -d "$CLAUDE_HOME/$dir" ] || find "$CLAUDE_HOME/$dir" -mindepth 1 -maxdepth 1 \
      -name '*.bak.[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]'
  done
}

clean_backups() {
  local entry ours keep
  ours="$(mktemp)"; keep="$(mktemp)"
  say ""
  say "${BOLD}Copies left by earlier versions${RESET} ${DIM}$CLAUDE_HOME${RESET}"
  while IFS= read -r entry; do
    if only_our_files "$entry"; then
      printf '%s\n' "$entry" >> "$ours"
    else
      printf '%s\n' "$entry" >> "$keep"
    fi
  done < <(list_backups)

  note "$(wc -l < "$ours" | tr -d ' ') are unchanged PRISM files and can go"
  if [ -s "$keep" ]; then
    warn "$(wc -l < "$keep" | tr -d ' ') hold something else and stay:"
    while IFS= read -r entry; do note "${entry#"$CLAUDE_HOME"/}"; done < "$keep"
  fi
  if [ -s "$ours" ] && [ "$DRY_RUN" = 0 ] && confirm "Delete them?"; then
    while IFS= read -r entry; do rm -rf "$entry"; done < "$ours"
    say "${GREEN}✓${RESET} deleted"
  fi
  rm -f "$ours" "$keep"
}

# ── Main ─────────────────────────────────────────────────────────────────────

main() {
  local claude=0 codex=0 antigravity=0 to='' uninstall=0 clean=0 count

  while [ $# -gt 0 ]; do
    case "$1" in
      --claude)        claude=1 ;;
      --codex)         codex=1 ;;
      --antigravity)   antigravity=1 ;;
      --to)            [ $# -gt 1 ] || die "--to needs a folder"; to="$2"; shift ;;
      --uninstall)     uninstall=1 ;;
      --clean-backups) clean=1 ;;
      --dry-run)       DRY_RUN=1 ;;
      --yes|-y)        ASSUME_YES=1 ;;
      --help|-h)       print_help; exit 0 ;;
      *)               die "Unknown option: $1. Try --help." ;;
    esac
    shift
  done

  [ "$DRY_RUN" = 0 ] || say "Dry run: nothing will change."

  # Cleaning up is its own job. It installs something only if you also name a tool.
  if [ "$clean" = 1 ] && [ "$claude$codex$antigravity$to" = 000 ]; then
    clean_backups
    return 0
  fi

  if [ "$claude$codex$antigravity$to" = 000 ]; then
    print_logo
    [ ! -d "$CLAUDE_HOME" ] || claude=1
    if [ -d "$HOME/.codex" ] || command -v codex >/dev/null 2>&1; then codex=1; fi
    if [ -d "$(dirname "$ANTIGRAVITY_SKILLS")" ]; then antigravity=1; fi
    [ "$claude$codex$antigravity" != 000 ] || die "No supported tool found. Use --to <folder>."
    say "Found on this computer:"
    [ "$claude" = 0 ]      || note "Claude Code  $CLAUDE_HOME"
    [ "$codex" = 0 ]       || note "Codex        $CODEX_SKILLS"
    [ "$antigravity" = 0 ] || note "Antigravity  $ANTIGRAVITY_SKILLS"
    confirm "Continue?" || exit 0
  fi

  if [ "$uninstall" = 1 ]; then
    [ "$claude" = 0 ]      || uninstall_from "Claude Code" "$CLAUDE_HOME"
    [ "$codex" = 0 ]       || uninstall_from "Codex" "$CODEX_SKILLS"
    [ "$antigravity" = 0 ] || uninstall_from "Antigravity" "$ANTIGRAVITY_SKILLS"
    [ -z "$to" ]           || uninstall_from "Folder" "$to"
    return 0
  fi

  [ "$claude" = 0 ]           || install_into "Claude Code" claude "$CLAUDE_HOME"
  [ "$codex" = 0 ]            || install_into "Codex" skills "$CODEX_SKILLS"
  [ "$antigravity" = 0 ]      || install_into "Antigravity" skills "$ANTIGRAVITY_SKILLS"
  [ -z "$to" ]                || install_into "Folder" skills "$to"

  if [ "$clean" = 1 ]; then
    clean_backups
  elif [ "$claude" = 1 ]; then
    count="$(list_backups | wc -l | tr -d ' ')"
    [ "$count" = 0 ] || { say ""; warn "Earlier versions left $count .bak copies here. ./install.sh --clean-backups removes them."; }
  fi

  [ "$DRY_RUN" = 1 ] || { say ""; say "Start a new session in each tool to see the changes."; }
}

main "$@"
