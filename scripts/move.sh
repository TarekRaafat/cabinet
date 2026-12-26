#!/usr/bin/env bash
# Move the workspace to a new folder and update everything that remembers its
# path: Claude Code's per-folder memory and history, its trusted projects,
# Codex's trusted projects, the schedules, and the sessions (git worktree repair). Refused, before
# anything changes, when repos.tsv names a repo by a relative path that leaves the workspace (../app).
# Each agent tool settings file is copied to <file>.bak.<time> before it changes; when that copy is
# refused, the move stops there (stop: could not back up <file>: <reason>, exit 1) and changes nothing more.
#
#   bin/move.sh <new-path> [--dry-run]
#
# Run it from a plain Terminal with every Claude Code, Codex and dev server
# session closed: they hold the old path open and would rewrite the configs.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

OLD="$WS"
NEW="${1:?usage: move.sh <new-path> [--dry-run]}"; NEW="${NEW%/}"
[[ "$NEW" = /* ]] || NEW="$PWD/$NEW"
DRY=0; [[ "${2:-}" == "--dry-run" ]] && DRY=1
run() { if ((DRY)); then echo "  would: $*"; else "$@"; fi; }
die() { echo "stop: $*" >&2; exit 1; }
# backup <file>: a .bak copy beside it before it changes. A refused copy stops the move there, naming the file
# and cp's reason, so nothing after it changes (the workspace has already moved and its schedules are stopped, which the EXIT trap below says).
backup() {
  [[ -f "$1" ]] || return 0
  local b="$1.bak.$(date +%Y%m%d%H%M%S)" err
  if ((DRY)); then run cp -p "$1" "$b"; return 0; fi
  err="$(cp -p "$1" "$b" 2>&1)" || die "could not back up $1: $err"
}

# A workspace inside or beside a project points at it by a path relative to itself:
# moving the workspace alone would break that. Move the project with it by hand.
[[ -z "$LAYOUT_NOTE" ]] || die "$LAYOUT_NOTE. Put back the project's .git, or the folder name cabinet, then move the whole project folder; if this workspace is in no project, set CABINET_LAYOUT to \"new\" in cabinet.env, then run the move again"
case "$CABINET_LAYOUT" in
  inside) die "this workspace is cabinet/ inside a project: move the whole project folder instead, then run cabinet update and cabinet bootstrap in it" ;;
  beside) die "this workspace points at a project beside it (repos.tsv): move both by hand, fix the path in repos.tsv, then run cabinet update and cabinet bootstrap" ;;
esac
# leaves <path>: true when a relative repos.tsv path climbs out of the workspace (a .. past its top),
# which would name a folder that is not there once the workspace moves.
leaves() {
  local depth=0 part
  local -a parts
  case "$1" in /*|"~/"*) return 1 ;; esac
  IFS=/ read -ra parts <<<"$1"
  for part in ${parts[@]+"${parts[@]}"}; do
    case "$part" in ""|.) ;; ..) depth=$((depth - 1)); ((depth >= 0)) || return 0 ;; *) depth=$((depth + 1)) ;; esac
  done
  return 1
}
rows="$(repos 2>/dev/null)"; out_rows=""
while IFS=$'\t' read -r name url files link path; do
  leaves "$path" && out_rows+="  $name ($(printf '%s' "$path" | term_text))"$'\n'
done <<<"$rows"
[[ -z "$out_rows" ]] || die "repos.tsv names these repos by a relative path that leaves the workspace, which would point nowhere after the move:
${out_rows}Move each repo inside the workspace, fix its path in repos.tsv (the 5th column), commit it, then run the move again."
[[ -e "$NEW" ]] && die "$NEW already exists"
[[ -d "$(dirname "$NEW")" ]] || die "$(dirname "$NEW") does not exist"
case "$NEW" in
  "$HOME/Desktop"*|"$HOME/Documents"*|"$HOME/Library/Mobile Documents"*)
    die "iCloud syncs $NEW; syncing .git and node_modules corrupts repos. Pick a folder like ~/dev/$CABINET_SLUG." ;;
esac
open_cwd="$(lsof -a -d cwd -c claude -c codex -c node -c bun -Fn 2>/dev/null | grep "^n$OLD" | head -3 || true)"
[[ -z "$open_cwd" ]] || die "close the sessions still open in the workspace first:
${open_cwd//n\//  /}"

slug() { claude_slug "$1"; }
os="$(slug "$OLD")" ns="$(slug "$NEW")"

echo "== Schedules: stop"
for live in "$SCHED_DIR/$LABEL".*"$SCHED_EXT"; do
  [[ -f "$live" ]] && mine "$live" || continue
  run sched_unload "$(sched_label "$live")"
done

# The workspace and its folders, listed before the move (Claude memory follows them below).
cands=("$OLD")
while IFS= read -r -d '' sub; do cands+=("$sub"); done < <(find "$OLD" -mindepth 1 -maxdepth 3 -type d \( -name .git -o -name node_modules \) -prune -o -type d -print0 2>/dev/null)

rec="$(node "$LIBJS" kit-record "$LOGROOT" "$OLD")"
echo "== Move $OLD -> $NEW"
run mv "$OLD" "$NEW"
# From here the old folder is gone: node reads lib.js at the new path (a dry run keeps the old one, still there),
# and a move that stops for any reason says where the folder is and that its schedules are stopped.
if ! ((DRY)); then
  LIBJS="$NEW/bin/lib.js"
  trap 'if (($?)); then echo "stop: the folder has already moved to $NEW, and its schedules are stopped: run $NEW/bin/bootstrap.sh once the problem above is fixed" >&2; fi' EXIT
  # This machine's record of the kit files is named by the workspace's path: carried as it is, never made again
  # from the workspace's own files.
  [[ ! -f "$rec" ]] || mv -f "$rec" "$(node "$LIBJS" kit-record "$LOGROOT" "$NEW")"
fi

echo "== Sessions"
# git records each session's folder (sessions/<repo>/<name>/) and its repo's .git by absolute path,
# so both ends point at the old folder until git worktree repair is given the new one.
gv="$(git --version | sed -n 's/^git version \([0-9]*\)\.\([0-9]*\).*/\1 \2/p')"
old_git=0; [[ -n "$gv" ]] && (( ${gv% *} < 2 || (${gv% *} == 2 && ${gv#* } < 30) )) && old_git=1
while IFS=$'\t' read -r name url files link path; do
  [[ -n "$name" ]] || continue
  case "$path" in /*) d="$path" ;; "~/"*) d="$HOME/${path#"~/"}" ;; *) d="$NEW/$path" ;; esac
  ((DRY)) && base="$OLD/sessions/$name" || base="$NEW/sessions/$name"
  wts=()
  for s in "$base"/*/; do [[ -f "$s.git" ]] && wts+=("$NEW/sessions/$name/$(basename "$s")"); done
  ((${#wts[@]})) || continue
  if ((old_git)); then
    echo "  git ${gv/ /.} cannot repair moved sessions; with git 2.30 or later run: git -C $(printf '%q' "$d") worktree repair$(printf ' %q' "${wts[@]}")"
  else
    run git -C "$d" worktree repair "${wts[@]}" || echo "  git could not repair the sessions of $name (see above); run: git -C $(printf '%q' "$d") worktree repair$(printf ' %q' "${wts[@]}")"
  fi
done <<<"$rows"

echo "== Claude Code memory and history"
# Claude names a folder's memory after its path, so only folders that really are the
# workspace or inside it move: a sibling such as <workspace>-old keeps its own memory.
for c in "${cands[@]}"; do
  d="$HOME/.claude/projects/$(slug "$c")"
  [[ -d "$d" ]] || continue
  run mv "$d" "$HOME/.claude/projects/$(slug "$NEW${c#"$OLD"}")"
done

echo "== Claude Code trusted projects"
cj="$HOME/.claude.json"
if [[ -f "$cj" ]]; then
  backup "$cj"
  ((DRY)) && echo "  would rename $(json --arg o "$OLD" 'Object.keys($.projects ?? {}).filter((k) => k == $o || k.startsWith($o + "/")).length' "$cj") project entries" || {
    out="$(json --arg o "$OLD" --arg n "$NEW" '({...$, projects: Object.fromEntries(Object.entries($.projects ?? {}).map(([k, v]) =>
      [k == $o || k.startsWith($o + "/") ? $n + k.slice($o.length) : k, v]))})' "$cj")" && printf '%s\n' "$out" > "$cj"; }
fi

echo "== Codex trusted projects"
cx="$HOME/.codex/config.toml"
# Exactly the workspace's path or paths inside it ("OLD" or "OLD/..."), never a sibling like "OLD-old".
if [[ -f "$cx" ]] && grep -qF "\"$OLD" "$cx"; then
  backup "$cx"
  ((DRY)) && echo "  would update $cx" || O="$OLD" N="$NEW" node "$LIBJS" sub "$cx" -- '/"${O}(?=["\/])/g' '"${N}'
fi

echo "== Schedules: reinstall at the new path"
if ((DRY)); then echo "  would run $NEW/bin/bootstrap.sh and $NEW/bin/doctor.sh"; else
  # A problem bootstrap reports must not stop the steps after the move.
  { "$NEW/bin/bootstrap.sh" || echo "bootstrap reported a problem: see above, then rerun $NEW/bin/bootstrap.sh"; } | sed -n '/Schedules/,$p'
  "$NEW/bin/doctor.sh" || true
fi

cat <<EOF

Done. By hand:
- Open new Terminal and editor windows at $NEW (old ones point at a path that is gone).
- Any scheduled task you created inside an app (not a cabinet schedule) that names $OLD: edit it to $NEW.
EOF
