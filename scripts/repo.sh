#!/usr/bin/env bash
# The product repos in repos.tsv (name, clone URL, local-only files, CLAUDE.md link, path).
# cabinet repo add <url> adds one through cabinet config; bootstrap clones it.
#
#   bin/repo.sh list [--json]
#       Every repo: its name, where it lives, whether it is there, its owner in the team table, and
#       its clone URL.
#   bin/repo.sh remove <name> [--dry-run]
#       Take a repo out of the workspace: its row in repos.tsv and in the team table of AGENTS.md.
#       Its folder, its history and local/<name>/ are left as they are.
#   bin/repo.sh snapshot
#       Copy every repo's local-only files and its .git/info/exclude entries into local/<repo>/, so
#       they can be reviewed and committed in the workspace. Reads repos; never changes them.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

# The owning agent of a repo in the team table of AGENTS.md, or TBD.
owner_of() { awk -F'|' -v n="\`$1\`" '/^## / {on = ($0 ~ /^## The team/)} on && NF >= 4 {a = $2; gsub(/^ +| +$/, "", a); if (a == n) {o = $4; gsub(/^ +| +$/, "", o); print o; exit}}' "$WS/AGENTS.md" 2>/dev/null; }

p_list() {
  local json=0 a name url files link path dir
  for a in "$@"; do case "$a" in --json) json=1 ;; *) echo "usage: bin/repo.sh list [--json]" >&2; exit 2 ;; esac; done
  while IFS=$'\t' read -r name url files link path; do
    dir="$(repo_dir "$path")"
    # yes: a repo; nogit: a folder without git (no_git in lib.sh), there but with no git; no: missing.
    printf '%s\t%s\t%s\t%s\t%s\n' "$name" "$dir" "$(if [[ -e "$dir/.git" ]]; then echo yes; elif no_git "$dir" "$url"; then echo nogit; else echo no; fi)" "$(owner_of "$name" || true)" "$url"
  done < <(repos) | if ((json)); then
    json -R '$.map((l) => l.split("\t")).map((r) => ({name: r[0], path: r[1], present: r[2] != "no", git: r[2] == "yes", owner: r[3] == "TBD" ? null : str(r[3]), url: r[4] == "-" ? null : r[4]}))'
  else
    awk -F'\t' 'BEGIN {n = 0} {n++; printf "%-20s %-16s %-8s %s\n", $1, ($4 == "" ? "TBD" : $4), ($3 == "yes" ? "here" : $3 == "nogit" ? "no git" : "missing"), $2} END {if (!n) print "No repos in repos.tsv. Add one: cabinet repo add <git url>"}' | term_text
  fi
}

p_remove() {
  local dry=0 name="" a
  for a in "$@"; do case "$a" in --dry-run) dry=1 ;; -*) echo "usage: bin/repo.sh remove <name> [--dry-run]" >&2; exit 2 ;; *) name="$a" ;; esac; done
  [[ -n "$name" ]] || { echo "usage: bin/repo.sh remove <name> [--dry-run]" >&2; exit 2; }
  grep -qxF -- "$name" < <(repos | cut -f1) || { echo "no repo named $name in repos.tsv (bin/repo.sh list)" >&2; exit 1; }
  if ((dry)); then echo "would remove $name from repos.tsv and the team table of AGENTS.md, and its workflows line from Hard to undo; its folder is left as is"; return 0; fi
  N="$name" node "$LIBJS" drop "$WS/repos.tsv" '/^${N}\t/'
  N="$name" node "$LIBJS" drop "$WS/AGENTS.md" '/^\| `${N}` \|/'
  # The line repo add wrote under "Hard to undo", exactly, so the list never names a repo that is gone.
  N="$name" node "$LIBJS" drop "$WS/AGENTS.md" '/^- `${N}\/\.github\/workflows\/`$/'
  echo "Removed $name from repos.tsv and the team table of AGENTS.md, and its workflows line from Hard to undo. Its folder, history and local/$name/ are left as they are."
  echo "Open handoffs addressed to it are reported by bin/doctor.sh. Commit: git -C \"$WS\" commit -am \"repos: remove $name\""
}

p_snapshot() {
# Copy a local-only file if it exists, otherwise warn. Symlinks are skipped: bootstrap recreates them. A
# symlinked folder on either side (in the repo, or local/ and below it) could take the copy outside both, so
# that file is skipped with a line, and the doctor names it (repos.local-path).
copy_if() {
  local name=$1 f=$2
  if [[ ! -f "$repo/$f" || -L "$repo/$f" ]]; then
    echo "warn: missing $repo/$f"
  elif linked "$repo" "$f" || linked "$WS" "local/$name/$f"; then
    echo "skip $name/$f: a symlink on the way, in the repo or in local/, could take the copy outside them"
  else
    mkdir -p "$WS/local/$name/$(dirname "$f")"
    cp -p "$repo/$f" "$WS/local/$name/$f"
  fi
}

while IFS=$'\t' read -r name url files link path; do
  if why="$(row_refused "$name" "$path" "$url" "$files")"; then echo "$name: $why, not used"; continue; fi
  repo="$(repo_dir "$path")"
  [[ -e "$repo/.git" ]] || no_git "$repo" "$url" || { echo "skip $name: not at $(printf '%s' "$repo" | term_text)"; continue; }
  dest="$WS/local/$name"
  if [[ "${files:--}" != "-" ]]; then
    set -f; fl=($files); set +f   # checked plain paths (repos in lib.sh), never matched against files
    for f in "${fl[@]}"; do copy_if "$name" "$f"; done
  fi
  ex="$repo/.git/info/exclude"
  if [[ -f "$ex" ]] && ! linked "$repo" .git/info/exclude && ! linked "$WS" "local/$name/git-info-exclude" && grep -qvE '^#|^$' "$ex"; then
    mkdir -p "$dest"
    grep -vE '^#|^$' "$ex" > "$dest/git-info-exclude"
  fi
done < <(repos)

echo "Snapshot done. Review and commit: git -C \"$WS\" status"
}

verb="${1:-}"; (($#)) && shift
case "$verb" in
  list) p_list "$@" ;;
  remove) p_remove "$@" ;;
  snapshot) p_snapshot "$@" ;;
  *) echo "usage: bin/repo.sh list [--json] | remove <name> [--dry-run] | snapshot" >&2; exit 2 ;;
esac
