#!/usr/bin/env bash
# HANDOFFS.md, the one channel between agents (CABINET.md, "Handoffs").
#
#   bin/handoff.sh add --from <name> --to <name> --changed "..."|--changed-file <file> --needed "..."|--needed-file <file> [--depends-on "..."] [--spec <file> | --small] [--model <tier>] [--way-back "..."|--way-back-file <file>] [--evidence <file or URL>]... "<title>"
#       Append one entry to "## Open" with the next free ID for today (unique across HANDOFFS.md and
#       handoffs/archive-*.md), today's date and the template's lines, then commit it on its own.
#       Each --evidence file is copied to specs/evidence/<ID>/ and linked on the entry's Evidence line,
#       from the workspace root, so it opens from HANDOFFS.md and BRIEF.md; a URL is linked as it is.
#       --spec names the spec it builds, on a "- Spec:" line, and refuses unless bin/spec.sh check
#       finds the spec ready or building with nothing missing (.cabinet/rules/ready-to-build.md). --small
#       marks it a small task ("- Size: small"). Work for a repo, or for a role that builds one, needs
#       one of the two. --small with a --depends-on holding a handoff ID, for a reviewer, is refused:
#       run does not count a --small entry as a review. --small to a role whose rows in the team table hold
#       a path of a critical area in AGENTS.md (specs/design/ under workspace/specs/design/) files it as
#       usual and says on stderr, once per area, which reviewers it needs and that the role hands on with
#       --depends-on <ID>. --way-back says how to undo the change once pushed, released or published
#       (or why there is none), on a "- Way back:" line; one line, never empty.
#       An entry to a role (not owner or founder) gets "- Model: <tier> (<reason>)", the tier handoff run
#       uses: strong for a spec with a critical area in AGENTS.md (critical area: <areas>), else light when
#       every addressee is in CABINET_LIGHT_ROLES (role in CABINET_LIGHT_ROLES), else standard (default);
#       --model light|standard|strong sets it (set when filed). The owner changes it by editing the word.
#       --to writes owner and founder in lower case, in any case given (the handoff reader in lib.js).
#       Prints the new ID first. With someone else's uncommitted lines in HANDOFFS.md, add, attach and
#       record still commit only their own change (save_own), so those lines never go into the commit.
#       Text holding `$`, a backtick or a backslash goes in single quotes or a quoted here-document,
#       never double quotes: the shell would run it first. Or put it in a file: --changed-file,
#       --needed-file and --way-back-file read the value from a file byte for byte (one trailing
#       newline dropped), so the text never reaches a shell; each is refused with its plain twin.
#   bin/handoff.sh attach <ID> [<file or URL>...] [--way-back "..."|--way-back-file <file>] --from <name>
#       The entry's sender, or a name on its To: line, adds evidence later (after a BLOCK, a fix, a missed
#       screen, or the work a role was asked for): files copied
#       to specs/evidence/<ID>/ and every link added to the entry's Evidence line, then committed.
#       --way-back adds the entry's "- Way back:" line, or replaces it, before its first verdict.
#   bin/handoff.sh record <ID> --role <role> <PASS|BLOCK|CHANGES> --commits <hash,...>|none --note <file>
#       A reviewer's verdict: writes (or replaces) its "- Verdict:" line with today's date, then
#       commits. The note must be committed under specs/. Refuses a verdict by the entry's own
#       sender, a qa PASS on an entry with no evidence (naming its sender and each addressee, who attach it), and a PASS on a small task whose commits
#       span repos or change a path AGENTS.md guards (small_problems in lib.sh), and a PASS on commits
#       that change a path under "Hard to undo" in AGENTS.md while the entry has no "- Way back:"
#       line (hard_hit in lib.sh). A PASS from a
#       reviewer a critical area requires counts only when the area's check (a command in tools/)
#       passes at those commits; its output is kept as evidence on the entry, as check-<area>.txt
#       or the next free check-<area>-<n>.txt, never over a file already there. --commits none is for
#       work that changes no repo (copy, research, a campaign), so not for work addressed to a builder,
#       unless every repo the work is for is a folder without git (builds_git in lib.sh).
#   bin/handoff.sh list [name] [--ready] [--json]
#       No name: every open or acknowledged entry, and each whose status word the kit does not know:
#       age in days, status, ID, addressee, title, oldest first, then by status and ID (idOrder).
#       A repo or role name (api, qa, owner, ...): every entry addressed to it that is not done or
#       rejected, in full; the start-of-session read. Entries, status words, the owner (owner or
#       founder in any case) and ID order come from the handoff reader in lib.js (handoff-rows). --json: the same as JSON (id, status, date,
#       age_days, from, to, title; with a name, each entry's full text too), with its readiness:
#       verdicts, needs (the reviewers it needs), missing, blocking, stale (a PASS that does not
#       cover every commit a verdict names), ready (true, false, or null when it needs no review),
#       builder (the one addressee that builds, else null), addressees (the names on To:, lower case),
#       areas (the critical areas its verdicts' commits, its spec or, once done, its status line's commits
#       change), unreviewed (for done work run takes for a role that is not a builder with no review entry,
#       the areas its status line's commits change; else []) and unread_verdicts (PASS, BLOCK or CHANGES written outside a "- Verdict:" line, not read;
#       the title and the sender's lines (From, Changed, Needed, Depends on, Way back, Evidence, Spec, Size) are not read, so a line asking for a verdict is not one).
#       --ready: only the entries ready for the owner to push.
#   bin/handoff.sh run <ID> [--retries <n>] [--dry-run]
#       Move one piece of work (a handoff to one builder, or to one role on the team that is not a
#       builder, filed --small or --spec) through the steps the team already has, each an agent run,
#       until it is ready to push, done with nothing to push, or needs the owner: the builder builds it
#       (a role that is not a builder works on it, its commits in the workspace or a repo) and hands it
#       on for review with --depends-on <ID>; each reviewer missing or
#       stale verifies and records (one asked again is told its last verdict's commits and the ones
#       since, in each repo, or to read the whole change when that cannot be told:
#       .cabinet/rules/reviews.md, "A re-review"); after a BLOCK the builder fixes it and the
#       blocking reviewers check again, up to --retries rounds (default 2). A builder that names no commit
#       because the plan of its spec needs a review gets it: architect reviews the plan, then the builder
#       goes on. Once one reviewer's
#       BLOCK or CHANGES on the work, counted over every run (blocks in list --json), pass --retries,
#       it stops for the owner before another round. It decides nothing: it reads the state
#       (handoff list --json) and stops when an agent fails, leaves no trace, or the work is ready:
#       when every open review of it is (each entry that depends on it, not --small and not to a
#       builder, --spec or not). Work of a role that is not a builder ends "<ID> is done: every reviewer
#       passed <reviews>; its commits are in the workspace, so there is nothing to push" (ready to push
#       when a commit is in a repo), or "<ID> is done; no review is expected for it" when no review
#       depends on it and its commits are all in the workspace and change no critical area; when they
#       change one, or one is in a repo, it stops. Refused before
#       any agent: an entry to the owner, to more than one name, to a name not on the team, and a review
#       of another entry ("<ID> is a review of <work ID>: run <work ID>").
#       Each agent runs at the tier on the work's "- Model:" line (cabinet config --tier), one tier up for
#       each BLOCK or CHANGES on the work and its reviews (blocks in list --json), never above strong; a
#       reviewer in CABINET_LIGHT_ROLES runs at light. Before each agent, the log says "Model: <tier>
#       (<model>, effort <effort>): <reason>". A word that is not a tier stops the run before any agent; an
#       entry with no Model line (filed before tiers) runs on the models as before. Its lock folder holds
#       the file run (what runs now: cabinet status) and a .gitignore.
#       Each run is limited like a job (CABINET_JOB_TIMEOUT), logged in the log folder as
#       run-<ID>.log, and its cost recorded under <ID>. --dry-run prints the next step only. On an
#       entry whose status word the kit does not know (Done, closed, none), it stops before any agent.
#   bin/handoff.sh run --scheduled
#       What the pipeline job runs: every piece of work CABINET_PIPELINE allows (small: handoffs filed
#       --small; all: those and every spec ready to build), oldest first, within CABINET_PIPELINE_LIMIT
#       dollars, writing what happened to PIPELINE.md. Runs nothing when the setting is off, when the
#       week's budget is spent, or when the agent tool's cost cannot be counted. Skips work whose last
#       run stopped for the owner, until the owner runs it by hand.
#   bin/handoff.sh archive
#       Move every committed closed entry (done or rejected) to handoffs/archive-YYYY-MM.md (month of
#       its ID) and commit the move; chief-of-staff runs it daily. Done work that list --json marks
#       unreviewed stays under Open, each named with why, until a review entry depends on it. Refuses while HANDOFFS.md has
#       uncommitted lines, so no agent's unsaved update is lost. An unknown status word stays, and so
#       does a "## " section after the entries; it commits only HANDOFFS.md and the archives it wrote.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

lc() { printf %s "$1" | tr '[:upper:]' '[:lower:]'; }
# names_of <To value>: each name in it on its own line, lower case, with no notes in brackets.
names_of() {
  printf '%s\n' "$1" | sed 's/([^)]*)//g; s/ and /,/g; s/&/,/g' | tr -d '`' | tr ',' '\n' | while IFS= read -r n; do
    n="$(lc "$(printf '%s' "$n" | sed 's/^ *//; s/ *$//')")"
    [[ -z "$n" ]] || echo "$n"
  done
}
# area_who: the critical areas on stdin, one per line, each with its reviewers from AGENTS.md, in the
# table's order: "design (qa), copy (qa, security)", control characters shown as ? (shown).
area_who() {
  local want a p r e c out=""
  want="$(cat)"
  while IFS=$'\t' read -r a p r e c; do
    grep -qxF -- "$a" <<<"$want" || continue
    out+="${out:+, }$a (${r// /, })"
  done < <(critical_areas)
  shown "$out"
}
# way_back <text>: the text of a "- Way back:" line, or exit 2: never empty, never more than one line.
way_back() {
  [[ "$1" != *$'\n'* && "$1" != *$'\r'* ]] || { echo "${2:---way-back} is one line: no line breaks. $usage" >&2; return 2; }
  local t; t="$(printf '%s' "$1" | tr '\t' ' ' | sed 's/  */ /g; s/^ //; s/ $//')"
  [[ -n "$t" ]] || { echo "${2:---way-back} needs how to undo the change, or why there is no way back. $usage" >&2; return 2; }
  printf '%s' "$t"
}
# file_text <option> <file> <var>: sets <var> to the file's text byte for byte, one trailing newline
# dropped (never through a command substitution, which drops them all), or exit 2. Read before the
# script moves to the workspace: a path is from the caller's folder, else from the workspace.
file_text() {
  local f="$2" t=""
  [[ -f "$f" || "$f" == /* ]] || f="$WS/$f"
  [[ -f "$f" && -r "$f" ]] || { echo "$1 $2: no such file, or it cannot be read. $usage" >&2; exit 2; }
  IFS= read -r -d '' t < "$f" || true
  printf -v "$3" '%s' "${t%$'\n'}"
}
# twin <option>: exit 2 when its twin (--x for --x-file, and the other way) was given too ($given).
twin() {
  local o="$1-file"; [[ "$1" != *-file ]] || o="${1%-file}"
  case " $given " in *" $o "*) echo "${1%-file} or ${1%-file}-file, not both. $usage" >&2; exit 2 ;; esac
  given="$given $1"
}
# ev_arg <value>: a link as it is, or a file as an absolute path. Read before the script moves to
# the workspace: a path is from the caller's folder, else from the workspace. A file named as record
# names an area check's output (check-<area>.txt) is refused, so the two are never mistaken.
ev_arg() {
  local n a _
  if [[ ! "$1" =~ ^https?:// ]]; then
    n="$(printf %s "${1##*/}" | tr -c 'A-Za-z0-9._-' '-' | sed 's/^[.-]*//' | tr '[:upper:]' '[:lower:]')"
    while IFS=$'\t' read -r a _; do
      [[ "$n" != "check-$a.txt" ]] || { echo "evidence $1: check-$a.txt is the name record gives the $a check's output; rename your file. $usage" >&2; exit 2; }
    done < <(critical_areas)
  fi
  if [[ "$1" =~ ^https?://[^[:space:]\<\>]+$ ]]; then printf '%s\n' "$1"
  elif [[ -f "$1" ]]; then printf '%s/%s\n' "$(cd "$(dirname "$1")" && pwd -P)" "$(basename "$1")"
  elif [[ "$1" != /* && -f "$WS/$1" ]]; then printf '%s/%s\n' "$(cd "$(dirname "$WS/$1")" && pwd -P)" "$(basename "$1")"
  else echo "evidence $1: no such file, and not an http(s) link. $usage" >&2; exit 2; fi
}
# ev_link <ID> <link or file>: a file is copied to specs/evidence/<ID>/ under a name safe in a
# Markdown link; prints the link, from the workspace root. Run in the workspace.
ev_link() {
  local dir="specs/evidence/$1" name
  [[ "$2" == http* ]] && { printf '<%s>' "$2"; return; }
  name="$(basename "$2")"; name="$(printf %s "$name" | tr -c 'A-Za-z0-9._-' '-' | sed 's/^[.-]*//')"
  while [[ -e "$dir/$name" ]]; do name="1-$name"; done
  mkdir -p "$dir" && cp "$2" "$dir/$name" || { echo "could not copy $2 to $dir" >&2; exit 1; }
  printf '[%s](%s/%s)' "$name" "$dir" "$name"
}
# One writer at a time, or two agents filing at once could take the same number or lose a line.
# The lock folder holds the writer's process ID, and locked says this process took it.
# writer_gone (lib.sh) says when the lock's writer is no longer running.
lock_handoffs() {
  cd "$WS"
  grep -q '^## Open$' HANDOFFS.md || { echo "no '## Open' heading in HANDOFFS.md" >&2; exit 1; }
  lock="$K/handoff.lock" locked="" ilock=""
  local p=""
  # A lock is taken over only when its writer is gone: its process has ended or, with no process ID in
  # it (stopped between mkdir and writing the ID, or left by an older kit), it is over a minute old.
  # Renamed away, not removed, so of several waiters only one breaks it.
  # ponytail: a waiter that saw it stale just as another took it over could move the new lock; the doctor's unique-ids check is the backstop.
  # ponytail: a process ID reused after a crash reads as a live writer until that process ends; the refusal names the folder to remove.
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    # Its .gitignore keeps the ID out of git status, and so out of any commit, even when a writer is stopped.
    if mkdir "$lock" 2>/dev/null; then printf '*\n' > "$lock/.gitignore"; echo $$ > "$lock/pid"; locked=1; break; fi
    p="$(cat "$lock/pid" 2>/dev/null || true)"
    if writer_gone "$p" "$lock" && mv "$lock" "$lock.stale.$$" 2>/dev/null; then
      rm -rf "$lock.stale.$$"; continue
    fi
    sleep 1
  done
  # The ID is named only when it is one: the file is the lock's, and a cloned workspace could put any text in it.
  [[ "$p" =~ ^[1-9][0-9]*$ ]] || p=""
  [[ -n "$locked" ]] || { echo "another handoff is being written (${p:+process $p holds }$lock), so nothing was changed: try again, or remove the folder if no handoff command is running" >&2; exit 1; }
  trap unlock_handoffs EXIT
  dirty=""; [[ -z "$(git status --porcelain -- HANDOFFS.md)" ]] || dirty=1
}
# Removes only the locks this process took: git's index lock from save_own, and the handoff lock
# while it still holds this process's ID.
unlock_handoffs() {
  [[ -z "${ilock:-}" ]] || rm -f "$ilock"
  [[ -z "${locked:-}" || "$(cat "$lock/pid" 2>/dev/null)" != "$$" ]] || rm -rf "$lock"
}
# save <what was done> <commit message> <path>...: commit what the command changed. The command
# defines own_change <file>, which makes its change to HANDOFFS.md in that file.
save() {
  local did=$1 msg=$2; shift 2
  [[ -z "$dirty" ]] || save_own "$did" "$msg" "$@"
  git add -- "$@"
  git commit -q -m "$msg" -- "$@" || { echo "$did, but the commit failed (see above): commit $* yourself" >&2; exit 1; }
  echo "$did and committed"
}
# save_own, the same with someone else's uncommitted lines in HANDOFFS.md (R5): the command's own change
# is made again on the committed file, and committed through an index of its own, so their lines are
# in no commit; it is made on the staged file too, so what they staged stays staged and nothing else
# is. When the change cannot be made on the committed file (its entry is not committed yet), the file
# is left written and uncommitted, naming no command to run, which would take their lines.
save_own() {
  local did=$1 msg=$2 t="$K/handoffs.own" mode b h n p il; shift 2
  # Git's own index lock, taken as git takes it and held until this commit is made: the commit is made
  # from HEAD as read here, so a commit landing in between would be undone by it. A commit through the
  # real index meanwhile is refused, as git refuses any while another runs, and can be run again.
  il="$(git rev-parse --git-path index.lock)" ilock=""
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    ( set -C; : > "$il" ) 2>/dev/null && { ilock="$il"; break; }
    sleep 1
  done
  [[ -n "${ilock:-}" ]] || { echo "$did, not committed: git's index stayed locked for 10 s, by another git command or one that was stopped ($il), so HANDOFFS.md is written and the change is not committed." >&2; exit 1; }
  h="$(git rev-parse HEAD)"
  rm -rf "$t"; mkdir -p "$t"
  if ! { git show "$h:HANDOFFS.md" > "$t/head" && git show :HANDOFFS.md > "$t/index" \
      && own_change "$t/head" && own_change "$t/index"; } 2>/dev/null; then
    rm -rf "$t"
    echo "$did, not committed: its entry is not committed yet, so it stays on disk with the other uncommitted lines in HANDOFFS.md."
    exit 0
  fi
  mode="$(git ls-tree "$h" HANDOFFS.md | cut -d' ' -f1)"
  b="$(git hash-object -w "$t/head")"
  GIT_INDEX_FILE="$t/idx" git read-tree "$h"
  GIT_INDEX_FILE="$t/idx" git update-index --cacheinfo "$mode,$b,HANDOFFS.md"
  (($# == 1)) || GIT_INDEX_FILE="$t/idx" git add -- "${@:2}"
  GIT_INDEX_FILE="$t/idx" git commit -q -m "$msg" || { rm -rf "$t"; echo "$did, but the commit failed (see above); HANDOFFS.md is written" >&2; exit 1; }
  rm -f "$ilock"; ilock=""
  # A commit that skips the index lock (one through an index of its own) can still land in between: say so.
  n="$(git rev-parse HEAD)" p="$(git rev-parse -q --verify HEAD^ || true)"
  [[ "$p" == "$h" ]] || { rm -rf "$t"; n="$(git rev-parse --short "$n")" p="$(git rev-parse --short "$p")"
    echo "$did and committed as $n, but commit $p landed at the same moment and $n undoes its changes. Nothing is lost: $p is still in the history. To see what to put back: git diff $p $n" >&2; exit 1; }
  b="$(git hash-object -w "$t/index")"
  git update-index --cacheinfo "$mode,$b,HANDOFFS.md"
  (($# == 1)) || git add -- "${@:2}"
  rm -rf "$t"
  echo "$did and committed (only its own change: the other uncommitted lines in HANDOFFS.md stay as they were)"
  exit 0
}
# entry <ID> info|evidence <links>|verdict <role> <line>: read or change one open entry in place.
# info prints "<sender>\t<1 when it has evidence>\t<small when it is a small task>\t<addressee>". Exit 3 when the entry is not under "## Open".
entry() {
  node "$LIBJS" handoff-entry "$WS/HANDOFFS.md" "$@"
}

h_add() {
usage="usage: bin/handoff.sh add --from <name> --to <name> --changed \"...\"|--changed-file <file> --needed \"...\"|--needed-file <file> [--depends-on \"...\"] [--spec <file> | --small] [--model <tier>] [--way-back \"...\"|--way-back-file <file>] [--evidence <file or URL>]... \"<title>\""
from="" to="" changed="" needed="" depends="none" title="" spec="" small="" back="" given="" v="" mtier="" mline=""
local -a ev
ev=()
while (($#)); do
  case "$1" in
    --evidence)
      (($# >= 2)) || { echo "$1 needs a value. $usage" >&2; exit 2; }
      ev+=("$(ev_arg "$2")") || exit 2
      shift 2 ;;
    --small) small=1; shift ;;
    --model)
      (($# >= 2)) || { echo "$1 needs a value. $usage" >&2; exit 2; }
      has "$TIERS" "$2" || { echo "--model is light, standard or strong, not \"$(shown "$2")\". $usage" >&2; exit 2; }
      mtier="$2"; shift 2 ;;
    --way-back|--way-back-file)
      (($# >= 2)) || { echo "$1 needs a value. $usage" >&2; exit 2; }
      twin "$1"; v="$2"; [[ "$1" == --way-back ]] || file_text "$1" "$2" v
      back="$(way_back "$v" "$1")" || exit 2
      shift 2 ;;
    --changed-file|--needed-file)
      (($# >= 2)) || { echo "$1 needs a value. $usage" >&2; exit 2; }
      twin "$1"; v="${1#--}"; file_text "$1" "$2" "${v%-file}"
      shift 2 ;;
    --spec)
      (($# >= 2)) || { echo "$1 needs a value. $usage" >&2; exit 2; }
      spec="$(ws_md --spec "$2")" || exit 1
      shift 2 ;;
    --from|--to|--changed|--needed|--depends-on)
      (($# >= 2)) || { echo "$1 needs a value. $usage" >&2; exit 2; }
      case "$1" in
        --from) from="$2" ;;
        --to) to="$2" ;;
        --changed) twin "$1"; changed="$2" ;;
        --needed) twin "$1"; needed="$2" ;;
        --depends-on) depends="$2" ;;
      esac
      shift 2 ;;
    -*) echo "unknown option $1. $usage" >&2; exit 2 ;;
    *) [[ -z "$title" ]] || { echo "one title only (quote it). $usage" >&2; exit 2; }; title="$1"; shift ;;
  esac
done
# One line each: a line break would end the entry's field, or start a heading.
one() { printf '%s' "$1" | tr '\r\n\t' '   ' | sed 's/  */ /g; s/^ //; s/ $//'; }
from="$(one "$from")" to="$(node "$LIBJS" owner-case "$(one "$to")")" changed="$(one "$changed")" needed="$(one "$needed")" depends="$(one "$depends")" title="$(one "$title")"
missing=""
for v in from to changed needed title; do [[ -n "${!v}" ]] || missing="$missing ${v/title/a title}"; done
[[ -z "$missing" ]] || { echo "missing:$missing. $usage" >&2; exit 2; }
# Work that gets built is either a small task or from a spec ready to build (.cabinet/rules/ready-to-build.md).
[[ -z "$spec" || -z "$small" ]] || { echo "--spec or --small, not both: a task with a spec is not small. $usage" >&2; exit 2; }
if [[ -z "$spec$small" ]]; then
  while IFS= read -r n; do
    builds_repos "$n" && { echo "$n builds: say what this is, --spec specs/<feature>.md for work from a ready spec, or --small for a small task (one repo, no contract change, no decision for the owner, easy to undo). $usage" >&2; exit 2; }
  done < <(names_of "$to")
fi
# run takes only an entry with no Size line as a review, so a small task may follow another small task;
# a review filed --small would never count (the lookup in h_run).
idre='(^|[^0-9A-Za-z-])H-[0-9]{8}-[0-9]+($|[^0-9])'
if [[ -n "$small" && "$depends" =~ $idre ]]; then
  while IFS= read -r n; do
    case "$n" in
      qa|security|design-lead|code-reviewer|dba) echo "$n reviews: a review entry is not a small task, so file it again without --small. $usage" >&2; exit 2 ;;
    esac
  done < <(names_of "$to")
fi
if [[ -n "$spec" ]]; then
  sc="$("$(dirname "$0")/spec.sh" check "$spec" --json 2>/dev/null || true)"
  st="$(json -r '$[0]?.status ?? ""' <<<"$sc" 2>/dev/null || true)" sp="$(json -r '($[0]?.problems ?? []).join("; ")' <<<"$sc" 2>/dev/null || true)"
  [[ "$st" =~ ^(ready|building)$ ]] || { echo "$spec is ${st:-without a status}, not ready: product-manager sets it ready once bin/spec.sh check $spec passes" >&2; exit 1; }
  [[ -z "$sp" ]] || { echo "$spec is not ready to build: $sp (bin/spec.sh check $spec)" >&2; exit 1; }
fi
# The tier it proposes (cabinet config --tier), for an entry to a role: from the facts the kit records only.
if ! printf '%s\n' "$to" | json -R -e 'ownerIn($.join(" "))' >/dev/null 2>&1; then
  if [[ -n "$mtier" ]]; then mline="$mtier (set when filed)"
  else
    x=""
    if [[ -n "$spec" ]]; then
      x="$(spec_areas "$WS/$spec" | while IFS= read -r a; do grep -qxF -- "$a" < <(critical_areas | cut -f1) && printf '%s\n' "$a"; done | LC_ALL=C sort -u | paste -sd, - | sed 's/,/, /g')"
    fi
    if [[ -n "$x" ]]; then mline="strong (critical area: $x)"
    else
      mline="light (role in CABINET_LIGHT_ROLES)"
      while IFS= read -r n; do has "$CABINET_LIGHT_ROLES" "$n" || mline="standard (default)"; done < <(names_of "$to")
    fi
  fi
fi

lock_handoffs

day="$(date +%Y%m%d)"
files=(HANDOFFS.md); for f in handoffs/archive-*.md; do [[ -f "$f" ]] && files+=("$f"); done
last="$(grep -ho "^### H-$day-[0-9]*" "${files[@]}" | sed 's/.*-0*//' | sort -n | tail -1 || true)"
id="$(printf 'H-%s-%02d' "$day" $((${last:-0} + 1)))"

evline=""
for e in ${ev[@]+"${ev[@]}"}; do evline="${evline:+$evline, }$(ev_link "$id" "$e")"; done

# Newest at the bottom of "## Open": before the next "## " heading, or at the end.
entry="### $id: $title
- From: $from -> To: $to
- Status: open ($(date +%F))
- Changed: $changed
- Needed: $needed
- Depends on: $depends${spec:+
- Spec: $spec}${small:+
- Size: small}${mline:+
- Model: $mline}${back:+
- Way back: $back}${evline:+
- Evidence: $evline}"
own_change() {
grep -q '^## Open$' "$1" || return 1
ENTRY="$entry" awk '
  function put() { if (!done) { sub(/\n+$/, "", buf); printf "%s\n\n%s\n", buf, ENVIRON["ENTRY"]; buf = ""; done = 1 } }
  /^## / && open && !done { put(); print ""; open = 0 }
  /^## Open$/ { open = 1 }
  open && !done { buf = buf $0 "\n"; next }
  { print }
  END { if (open) put() }
' "$1" > "$K/handoffs.new"
mv "$K/handoffs.new" "$1"
}
own_change HANDOFFS.md

# Work filed --small to a role whose area in the team table is in a critical area: say up front which review
# it needs (the paths compared whole part by part, either one under the other; a row's path is the
# workspace's unless its first part is a repo).
if [[ -n "$small" ]]; then
  local roles rnames n tp full a p r e c x seen
  roles="$(team_roles)" rnames="$(repos 2>/dev/null | cut -f1 | tr '\n' ' ')"
  under() { local a="${1%/}" b="${2%/}"; [[ "$a" == "$b" || "$a" == "$b/"* ]]; }
  while IFS= read -r n; do
    has "$roles" "$n" || continue
    seen=""
    while IFS= read -r tp; do
      full="workspace/$tp"; has "$rnames" "${tp%%/*}" && full="$tp"
      while IFS=$'\t' read -r a p r e c; do
        ! grep -qxF -- "$a" <<<"$seen" || continue
        for x in $p; do
          under "$full" "$x" || under "$x" "$full" || continue
          seen+="$a"$'\n'
          printf '%s\n' "$(shown "$n's work under $tp is in critical area $a, reviewed by ${r// /, }: $n hands on with --depends-on $id")" >&2
          break
        done
      done < <(critical_areas)
    done < <(awk -F'|' -v n="$n" '/^## / {on = ($0 ~ /^## The team/)} on && NF >= 4 && $2 ~ /`/ {
        a = $2; o = $4; gsub(/[ `]/, "", a); gsub(/^ +| +$/, "", o); if (a != "" && o == n) print a }' AGENTS.md 2>/dev/null)
  done < <(names_of "$to")
fi

paths=(HANDOFFS.md); [[ -d "specs/evidence/$id" ]] && paths+=("specs/evidence/$id")
save "$id filed for $to" "handoffs: $id $title" "${paths[@]}"
}

h_attach() {
usage="usage: bin/handoff.sh attach <ID> [<file or URL>...] [--way-back \"...\"|--way-back-file <file>] --from <name>"
local id="" from="" evline="" e back="" given="" v=""
local -a ev
ev=()
while (($#)); do
  case "$1" in
    --from) (($# >= 2)) || { echo "$1 needs a value. $usage" >&2; exit 2; }; from="$2"; shift 2 ;;
    --way-back|--way-back-file) (($# >= 2)) || { echo "$1 needs a value. $usage" >&2; exit 2; }
      twin "$1"; v="$2"; [[ "$1" == --way-back ]] || file_text "$1" "$2" v
      back="$(way_back "$v" "$1")" || exit 2; shift 2 ;;
    -*) echo "unknown option $1. $usage" >&2; exit 2 ;;
    *) if [[ -z "$id" ]]; then id="$1"; else ev+=("$(ev_arg "$1")") || exit 2; fi; shift ;;
  esac
done
[[ "$id" =~ ^H-[0-9]{8}-[0-9]+$ && -n "$from" && ( ${#ev[@]} -gt 0 || -n "$back" ) ]] || { echo "an entry ID, --from and at least one file or URL, or --way-back. $usage" >&2; exit 2; }
lock_handoffs
info="$(entry "$id" info)" || { echo "$id is not an open entry in HANDOFFS.md (bin/handoff.sh list)" >&2; exit 1; }
sender="${info%%$'\t'*}" to="${info##*$'\t'}"
# The sender, or a name on its To: line: the role that did the work, or the reviewer a review is addressed to.
if [[ "$(lc "$from")" != "$(lc "$sender")" ]] && ! names_of "$to" | grep -qxF -- "$(lc "$from")"; then
  echo "$id was filed by $sender to $to: only its sender or an addressee adds evidence or a way back" >&2; exit 1
fi
# The Way back line is the sender's word for a Hard to undo guardrail, not evidence: an addressee (a reviewer)
# writing it would lift that guardrail on its own PASS.
[[ -z "$back" || "$(lc "$from")" == "$(lc "$sender")" ]] || { echo "$id was filed by $sender: only its sender adds a way back" >&2; exit 1; }
for e in ${ev[@]+"${ev[@]}"}; do evline="${evline:+$evline, }$(ev_link "$id" "$e")"; done
own_change() {
  [[ -z "$evline" ]] || node "$LIBJS" handoff-entry "$1" "$id" evidence "$evline" || return 1
  [[ -z "$back" ]] || node "$LIBJS" handoff-entry "$1" "$id" wayback "$back"
}
own_change HANDOFFS.md
paths=(HANDOFFS.md); [[ -d "specs/evidence/$id" ]] && paths+=("specs/evidence/$id")
if [[ -z "$evline" ]]; then save "$id: way back written" "handoffs: $id way back" "${paths[@]}"
elif [[ -z "$back" ]]; then save "$id: evidence attached" "handoffs: $id evidence" "${paths[@]}"
else save "$id: evidence and way back attached" "handoffs: $id evidence and way back" "${paths[@]}"; fi
}

h_record() {
usage="usage: bin/handoff.sh record <ID> --role <role> <PASS|BLOCK|CHANGES> --commits <hash,...>|none --note <file>"
local id="" role="" verdict="" commits="" note="" rel
while (($#)); do
  case "$1" in
    --role|--commits|--note)
      (($# >= 2)) || { echo "$1 needs a value. $usage" >&2; exit 2; }
      case "$1" in --role) role="$(lc "$2")" ;; --commits) commits="$2" ;; --note) note="$2" ;; esac
      shift 2 ;;
    -*) echo "unknown option $1. $usage" >&2; exit 2 ;;
    *) if [[ -z "$id" ]]; then id="$1"; elif [[ -z "$verdict" ]]; then verdict="$(printf %s "$1" | tr '[:lower:]' '[:upper:]')"; else echo "one verdict only. $usage" >&2; exit 2; fi; shift ;;
  esac
done
# Commits as one token: "a1b2c3d, e4f5a6b" is read as "a1b2c3d,e4f5a6b".
commits="$(lc "$commits" | tr -s ' ,' ',,' | sed 's/^,//; s/,$//')"
[[ "$id" =~ ^H-[0-9]{8}-[0-9]+$ ]] || { echo "an entry ID first (H-YYYYMMDD-NN). $usage" >&2; exit 2; }
[[ "$role" =~ ^[a-z0-9-]+$ ]] || { echo "--role needs a role name. $usage" >&2; exit 2; }
[[ "$verdict" =~ ^(PASS|BLOCK|CHANGES)$ ]] || { echo "the verdict is PASS, BLOCK or CHANGES. $usage" >&2; exit 2; }
[[ "$commits" =~ ^[0-9a-f]{7,40}(,[0-9a-f]{7,40})*$ || "$commits" == none ]] || { echo "--commits needs commit hashes (7 to 40 hex digits, joined by commas), or none for work that changes no repo. $usage" >&2; exit 2; }
[[ -n "$note" ]] || { echo "--note needs the file that holds the details. $usage" >&2; exit 2; }
rel="$(ws_md --note "$note")" || exit 1
# Critical areas (.cabinet/rules/reviews.md): a PASS from a reviewer an area requires counts only when
# the area's check passes at these commits. Run before the lock, since a check can take a while.
local -a checked
checked=()
run_check() {  # run_check <area> <command>
  local a=$1 cmd=$2 out="specs/evidence/$id/check-$1.txt" st=0 n=1
  local -a w
  # Never over a file already there (a sender's evidence, an earlier run): the next free name.
  while [[ -e "$WS/$out" ]]; do n=$((n + 1)); out="specs/evidence/$id/check-$a-$n.txt"; done
  [[ "$cmd" =~ ^tools/[A-Za-z0-9._/-]+( [A-Za-z0-9._/=:,-]+)*$ && "$cmd" != *..* ]] \
    || { echo "the $a check in AGENTS.md, '$cmd', is not a command in tools/ (letters, digits and . _ - / = : , only)" >&2; return 1; }
  set -f; w=($cmd); set +f
  [[ -f "$WS/${w[0]}" && -x "$WS/${w[0]}" ]] || { echo "the $a check, ${w[0]}, is missing or cannot run (chmod +x)" >&2; return 1; }
  mkdir -p "$WS/specs/evidence/$id"
  # No shell: the command and its words as they are, in the workspace, within the run's time limit.
  (cd "$WS" && CABINET_AREA="$a" CABINET_HANDOFF="$id" CABINET_COMMITS="${commits/none/}" \
    node "$LIBJS" run-limited "$((CABINET_JOB_TIMEOUT * 60))" "$WS/${w[0]}" "${w[@]:1}") > "$WS/$out" 2>&1 || st=$?
  if ((st)); then
    echo "the $a check failed (exit $st), so $role cannot pass $id; its last lines:" >&2; tail -5 "$WS/$out" >&2; rm -f "$WS/$out"; return 1
  fi
  checked+=("$out")
}
if [[ "$verdict" == PASS ]]; then
  local ar lead a p r e c
  lead="$(role_team "$role" "Reports to")"
  ar="$( { readiness | json -r --each --arg i "$id" '$[$i]?.areas ?? []'; [[ "$commits" == none ]] || areas_hit "$commits"; } | sort -u)"
  while IFS=$'\t' read -r a p r e c; do
    grep -qxF "$a" <<<"$ar" || continue
    has "$r" "$role" || { [[ -n "$lead" ]] && has "$r" "$lead"; } || continue
    [[ -z "$c" ]] || run_check "$a" "$c" || exit 1
  done < <(critical_areas)
fi
lock_handoffs
info="$(entry "$id" info)" || { echo "$id is not an open entry in HANDOFFS.md (bin/handoff.sh list)" >&2; exit 1; }
# Split by hand: read would merge the two tabs around an empty field.
sender="${info%%$'\t'*}" rest="${info#*$'\t'}"; hasev="${rest%%$'\t'*}" rest="${rest#*$'\t'}"; size="${rest%%$'\t'*}" rest="${rest#*$'\t'}"; hasback="${rest%%$'\t'*}" to="${rest#*$'\t'}"
# Work for a repo or a builder has commits: none is only for work that changes no repo, or only folders without git.
if [[ "$commits" == none ]]; then
  while IFS= read -r n; do
    builds_git "$n" && { echo "$id is work for $n, which builds: name its commits (--commits <hash,...>)" >&2; exit 1; }
  done < <(names_of "$to")
fi
[[ "$role" != "$(lc "$sender")" ]] || { echo "$id was filed by $role: the builder never verifies its own work (CABINET.md, \"The builder never verifies\")" >&2; exit 1; }
if [[ "$role" == qa && "$verdict" == PASS && -z "$hasev" ]]; then
  x=""; while IFS= read -r n; do [[ "$n" == "$(lc "$sender")" ]] || x+=" or --from $n"; done < <(names_of "$to")
  echo "$id has no evidence, so qa cannot pass it: record BLOCK naming what is missing; its sender or an addressee adds it with bin/handoff.sh attach $id <file or URL> --from $sender$x" >&2; exit 1
fi
if [[ "$size" == small && "$verdict" == PASS && "$commits" != none ]]; then
  why="$(small_problems "$commits")"
  [[ -z "$why" ]] || { echo "$id is marked small, but $why: it needs a spec. Record BLOCK; chief-of-staff routes it again from a spec (CABINET.md, \"Ready to build\")" >&2; exit 1; }
fi
# A change to a "Hard to undo" path says how to undo it before anyone passes it (.cabinet/rules/reviews.md).
if [[ "$verdict" == PASS && "$commits" != none && -z "$hasback" ]]; then
  why="$(hard_hit "$commits")"
  [[ -z "$why" ]] || { echo "$id changes $why, which \"Hard to undo\" in AGENTS.md names, and says no way back: record BLOCK; its sender adds one with bin/handoff.sh attach $id --way-back \"<how to undo it>\" --from $sender" >&2; exit 1; }
fi
vline="- Verdict: $role $verdict $(date +%F) $commits $rel"
own_change() {
  local c
  node "$LIBJS" handoff-entry "$1" "$id" verdict "$role" "$vline" || return 1
  for c in ${checked[@]+"${checked[@]}"}; do
    grep -qF "]($c)" "$1" || node "$LIBJS" handoff-entry "$1" "$id" evidence "[${c##*/}]($c)" || return 1
  done
}
own_change HANDOFFS.md
local -a paths
paths=(HANDOFFS.md)
for c in ${checked[@]+"${checked[@]}"}; do paths+=("$c"); done
save "$id: $role $verdict recorded" "handoffs: $id $role $verdict" "${paths[@]}"
}


h_list() {
# --json (anywhere in the arguments): the same entries as JSON, for agents and scripts.
# --ready: only the entries every reviewer they need has passed, at the latest commits.
json=0 ready=0; args=()
for a in "$@"; do case "$a" in --json) json=1 ;; --ready) ready=1 ;; *) args+=("$a") ;; esac; done
set -- ${args[@]+"${args[@]}"}
local rd; rd="$(readiness)"

# Epoch seconds for a YYYY-MM-DD date: GNU date, then BSD/macOS.
epoch() { date -d "$1" +%s 2>/dev/null || date -j -f %Y-%m-%d "$1" +%s; }
today=$(epoch "$(date +%F)")

if ((json)); then
  # One record per entry under "## Open" (and a legacy "## Archive"); json picks the same
  # entries as the text output: open and acknowledged, or with a name, all not closed.
  # Entries, status words, the owner and ID order from the handoff reader (handoff-rows, json's helpers).
  who="${1:-}"
  node "$LIBJS" handoff-rows "$WS/HANDOFFS.md" | json --arg who "$who" --argjson today "$today" --argjson r "$rd" --argjson only "$ready" '
    ((es) => ($who == "" ? es.sort((a, b) => (a.date ?? "9999-99-99").localeCompare(b.date ?? "9999-99-99", "en") || idOrder(a.id, b.id)).map(({text, ...e}) => e) : es)
      .map((e) => (({status_now, ...more}) => ({...e, ...more}))($r[e.id] ?? {}))
      .filter((e) => $only != 1 || e.ready === true))(
    $.map((h) => ((date) => ({id: h.id, status_line: h.status_line, from: h.from, to: h.to, title: h.title, section: h.section, owner: h.owner,
        text: h.text, status: h.status, known: h.known, date,
        age_days: date ? Math.floor(($today - Date.parse(date) / 1000 + 43200) / 86400) : null}))(h.status_line.match(/[0-9]{4}-[0-9]{2}-[0-9]{2}/)?.[0] ?? null))
     .filter((e) => ($who == "" ? e.section == "open" && (e.status == "open" || e.status == "acknowledged" || !e.known)
       : (ownerIn($who) ? e.owner : new RegExp("(^|[^a-z-])(" + $who + ")([^a-z-]|$)").test(e.to)) && !(e.known && statusClosed(e.status))))
     .map(({section, owner, known, ...e}) => e))'
  exit 0
fi

if [[ $# -gt 0 ]]; then
  ((ready == 0)) || { echo "--ready lists every entry ready to push; it takes no name (or add --json)" >&2; exit 2; }
  # "owner" and "founder" name the same person, in any case (the handoff reader's ownerIn); an unknown
  # status word is not closed.
  # Styled (platform.sh): on a Verdict line, PASS green, BLOCK and CHANGES red, after term_text.
  node "$LIBJS" handoff-rows "$WS/HANDOFFS.md" | json -r --each --arg who "$1" '$.filter((e) => (ownerIn($who) ? e.owner
      : new RegExp("(^|[^a-z-])(" + $who + ")([^a-z-]|$)").test(e.to)) && !(e.known && statusClosed(e.status))).map((e) => e.text)' \
    | term_text | awk -v g="$S_G" -v r="$S_R" -v z="$S_Z" '
  z != "" && /^- Verdict: / && $4 ~ /^(PASS|BLOCK|CHANGES)$/ && index($0, "- Verdict: " $3 " " $4) == 1 { p = length("- Verdict: " $3 " ")
    $0 = substr($0, 1, p) ($4 == "PASS" ? g : r) $4 z substr($0, p + length($4) + 1) }
  { print }
  '
  exit 0
fi

# Entries under "## Open" that are open, acknowledged or have a status word the kit does not know (shown as
# written), by date, status word, then ID (the handoff reader's idOrder). An entry without an ISO date
# still shows, with its age unknown ("?"), after the dated ones. Fields split by hand: an empty one stays.
node "$LIBJS" handoff-rows "$WS/HANDOFFS.md" | json -r --each '$.filter((e) => e.section == "open" && (e.status == "open" || e.status == "acknowledged" || !e.known))
  .map((e) => ({...e, d: e.status_line.match(/[0-9]{4}-[0-9]{2}-[0-9]{2}/)?.[0] ?? "9999-99-99"}))
  .sort((a, b) => (a.d < b.d ? -1 : a.d > b.d ? 1 : 0) || (a.status < b.status ? -1 : a.status > b.status ? 1 : 0) || idOrder(a.id, b.id))
  .map((e) => [e.d, e.status, e.id, e.owner ? 1 : "", e.to, e.title].map((x) => String(x).replace(/[\t\n]/g, " ")).join("\t"))' \
  | term_text | while IFS= read -r x; do
  d="${x%%$'\t'*}" x="${x#*$'\t'}" st="${x%%$'\t'*}" x="${x#*$'\t'}" id="${x%%$'\t'*}" x="${x#*$'\t'}"
  own="${x%%$'\t'*}" x="${x#*$'\t'}" to="${x%%$'\t'*}" title="${x#*$'\t'}"
  ((ready == 0)) || json -e --arg i "$id" '$[$i]?.ready === true' <<<"$rd" >/dev/null || continue
  if [[ "$d" == 9999-99-99 ]]; then age="?"
  else age=$(( (today - $(epoch "$d") + 43200) / 86400 )); fi  # rounded, so a DST day still counts as one
  # Styled (platform.sh): the age and ID dim, the owner yellow; padded from the plain text.
  printf -v pto '%-24s' "$to"
  [[ -z "$own" ]] || pto="$S_Y$to$S_Z${pto:${#to}}"
  printf '%s%3sd%s  %-12s  %s%-14s%s  %s  %s\n' "$S_D" "$age" "$S_Z" "$st" "$S_D" "$id" "$S_Z" "$pto" "$title"
done | { out="$(cat)"; [[ -n "$out" ]] && printf '%s\n' "$out" || { ((ready)) && echo "No handoffs ready to push." || echo "No open handoffs."; }; }
# Passed work held only because its commits are on a session branch: said, with the command that shows the merge
# when the name is one session end takes (name_ok in session.sh), never a branch name that could hold shell characters.
((ready == 0)) || json -r --each 'Object.entries($).filter(([i, e]) => e.session_branch && !e.archived && /^(open|acknowledged)$/.test(e.status_now))
  .map(([i, e]) => ((n) => i + ": passed, but its commits are only on " + e.session_branch + ", not on the branch you push: "
    + (/^[a-z0-9][a-z0-9-]{0,39}$/.test(n) ? "cabinet session end " + n + " shows how to merge it" : "its name is not a session name, so merge it with git yourself"))(e.session_branch.replace(/^session\//, "")))' <<<"$rd"
}

h_archive() {
cd "$WS"
if [[ -n "$(git status --porcelain -- HANDOFFS.md)" ]]; then
  echo "HANDOFFS.md has uncommitted lines; commit them first (handoffs: commit pending lines from <agents>)." >&2
  exit 1
fi

# The count, then each archive file it wrote: only those and HANDOFFS.md are committed, by path, never
# the handoffs/ folder, which may hold someone else's draft (kit rule 12).
local out n f keep="" k i a
local -a files
# Done work no review depends on, though its commits change a critical area (readiness's unreviewed): it
# stays under Open, where the doctor reads it, until a review entry depends on it.
if [[ -n "$(critical_areas)" ]]; then
  k="$(readiness | json -r --each 'Object.keys($).filter((i) => ($[i].unreviewed ?? []).length).sort(idOrder).flatMap((i) => $[i].unreviewed.map((a) => i + "\t" + a))')"
  for i in $(cut -f1 <<<"$k" | awk 'NF && !s[$0]++'); do
    keep+="${keep:+ }$i"
    echo "$i stays under Open: done, its commits change $(awk -F'\t' -v i="$i" '$1 == i { print $2 }' <<<"$k" | area_who), and no review handoff depends on it"
  done
fi
out="$(CABINET_KEEP="$keep" node "$LIBJS" handoff-archive "$WS")"
n="$(head -1 <<<"$out")" files=()
while IFS= read -r f; do [[ -z "$f" ]] || files+=("$f"); done < <(tail -n +2 <<<"$out")

if [[ "$n" == 0 ]]; then echo "nothing to archive"; exit 0; fi
git add -- HANDOFFS.md ${files[@]+"${files[@]}"}
git commit -q -m "handoffs: archive $n closed entries (bin/handoff.sh archive)" -- HANDOFFS.md ${files[@]+"${files[@]}"}
echo "archived $n closed entries"
}

h_scheduled() {
local out="$WS/PIPELINE.md" spent limit="$CABINET_PIPELINE_LIMIT" item key mark x last said
local -a items cmd
items=()
report() { { echo "# Pipeline, $(LC_ALL=C date '+%-d %b %Y, %-I:%M %p')"; echo; printf '%s\n' "$@"; } > "$out"; printf '%s\n' "$@"; }
case "$CABINET_PIPELINE" in
  off) report "The pipeline is off: nothing runs on a schedule (cabinet config --pipeline small|all)."; exit 0 ;;
  small|all) ;;
  *) report "CABINET_PIPELINE is '$CABINET_PIPELINE', not off, small or all: nothing ran (cabinet config --pipeline)."; exit 1 ;;
esac
[[ "$limit" =~ ^[0-9]+(\.[0-9]{1,2})?$ ]] && awk -v l="$limit" 'BEGIN { exit !(l > 0) }' \
  || { report "No cost limit for a scheduled run (CABINET_PIPELINE_LIMIT), so nothing ran: cabinet config --pipeline-limit <dollars>."; exit 1; }
spend_counts || { report "$CABINET_RUNNER's cost cannot be counted, so the limit could not hold: nothing runs unattended (cabinet config --price, or another runner)."; exit 1; }
if [[ -n "$CABINET_BUDGET" ]] && awk -v s="$(spend_since "$(week_start)")" -v b="$CABINET_BUDGET" 'BEGIN { exit !(s + 0 >= b + 0) }'; then
  report "This week's budget (\$$CABINET_BUDGET) is spent, so nothing ran."; exit 0
fi
# The work, oldest first (idOrder): specs ready to build and not released (all), then handoffs filed --small that are still
# open or wait on their review; never one archived, sent back, or closed with nothing left to review. One
# whose status word the kit does not know is taken too: its run stops, naming it, before any agent run.
if [[ "$CABINET_PIPELINE" == all ]]; then
  while IFS= read -r x; do items+=("spec $x"); done < <("$WS/bin/spec.sh" check --json 2>/dev/null | json -r --each '$.filter((s) => (s.status == "ready" || s.status == "building") && s.problems.length == 0 && s.released === null).map((s) => s.spec)')
fi
while IFS= read -r x; do items+=("handoff $x"); done < <(readiness | json -r --each '
  Object.keys($).filter((i) => $[i].small && !$[i].archived && $[i].status_now != "rejected").sort(idOrder)
    .filter((i) => $[i].status_now != "done" || Object.values($).some((w) => !w.small && w.spec == "" && w.depends_on.includes(i) && !statusClosed(w.status_now)))')
export CABINET_RUN_LIMIT="$limit" CABINET_RUN_SINCE="$(date +%s)" CABINET_RUN_SCHEDULED=1
local -a lines
lines=()
for item in ${items[@]+"${items[@]}"}; do
  key="${item#* }"
  case "$item" in spec*) x="${key#specs/}"; mark="$LOGDIR/run-spec-${x%.md}.stopped" ;; *) mark="$LOGDIR/run-$key.stopped" ;; esac
  if [[ -f "$mark" ]]; then lines+=("- $key: skipped, stopped on $(cut -d' ' -f1 "$mark") for you: $(cut -d' ' -f2- "$mark") Once settled, run it by hand: cabinet ${item%% *} run $key"); continue; fi
  # Chosen outside $( ): bash 3.2 ends a command substitution at a case pattern's ")".
  if [[ "$item" == spec* ]]; then cmd=("$WS/bin/spec.sh" run "$key"); else cmd=("$0" run "$key"); fi
  said="$("${cmd[@]}" 2>&1)" || true
  last="$(run_result <<<"$said")" || true
  lines+=("- $key: ${last:-no result; see the log}")
  # Each agent's tier and model, under its item (handoff run printed them through shown).
  while IFS= read -r x; do lines+=("  $x"); done < <(grep '^Model: ' <<<"$said" || true)
  [[ "$last" != Paused* ]] || break
done
((${#items[@]})) || lines+=("- Nothing to move: no work the setting ($CABINET_PIPELINE) allows is waiting.")
spent="$(spend_since "$CABINET_RUN_SINCE")"
report ${lines[@]+"${lines[@]}"} "" "Spent \$$spent of the \$$limit limit for one run, in $(estimate took "$CABINET_RUN_SINCE")."
}

h_run() {
usage="usage: bin/handoff.sh run <ID> [--retries <n>] [--dry-run]"
[[ "${1:-}" != --scheduled ]] || { (($# == 1)) || { echo "--scheduled takes nothing else. usage: bin/handoff.sh run --scheduled" >&2; exit 2; }; h_scheduled; exit $?; }
local id="" retries=2 dry=0 builder worker="" rounds=0 fixed=0 built=0 step=0 rd w v vs r todo x before ag st bc u
while (($#)); do
  case "$1" in
    --retries) (($# >= 2)) || { echo "$1 needs a value. $usage" >&2; exit 2; }; retries="$2"; shift 2 ;;
    --dry-run) dry=1; shift ;;
    -*) echo "unknown option $1. $usage" >&2; exit 2 ;;
    *) [[ -z "$id" ]] || { echo "one handoff at a time. $usage" >&2; exit 2; }; id="$1"; shift ;;
  esac
done
[[ "$id" =~ ^H-[0-9]{8}-[0-9]+$ ]] || { echo "a handoff ID (H-YYYYMMDD-NN). $usage" >&2; exit 2; }
[[ "$retries" =~ ^[0-9]+$ ]] || { echo "--retries is a number of fix rounds, like 2. $usage" >&2; exit 2; }
cd "$WS"
rd="$(readiness)"
w="$(json -c --arg i "$id" '$[$i] ?? undefined' <<<"$rd")"
[[ -n "$w" ]] || { echo "$id is not in HANDOFFS.md (bin/handoff.sh list)" >&2; exit 1; }
# One builder, and work that is ready to build: what the steps start from.
# readiness's builder, as spec run reads it (ADR-006).
builder="$(json -r '$.builder ?? ""' <<<"$w")"
# Work for one role on the team that is not a builder: that role is the worker of the same steps (Rule 1).
if [[ -z "$builder" ]]; then
  x="$(json -r '$.addressees.join(", ")' <<<"$w")"
  ! json -e '$.addressees.some((n) => ownerIn(n))' <<<"$w" >/dev/null || { echo "$id is addressed to the owner: run takes work for one role on the team" >&2; exit 1; }
  [[ "$(json '$.addressees.length' <<<"$w")" == 1 ]] || { echo "$id is addressed to $(shown "$x"): run takes work for one role" >&2; exit 1; }
  has "$(team_roles)" "$x" || { echo "$id is addressed to $(shown "$x"), which is not a role on the team" >&2; exit 1; }
  r="$(json -r --arg i "$id" '($[$i].depends_on.match(/H-[0-9]{8}-[0-9]+/g) ?? []).find((d) => d in $ && reviewsOf($, d).includes($i)) ?? ""' <<<"$rd")"
  [[ -z "$r" ]] || { echo "$id is a review of $r: run $r" >&2; exit 1; }
  builder="$x" worker=1
fi
has "$(team_roles)" "$builder" || builder="$(owner_of "$builder")"
[[ -n "$builder" ]] || { echo "$id: no role owns its repo in the team table of AGENTS.md" >&2; exit 1; }
[[ "$(json -r '$.small' <<<"$w")" == true || -n "$(json -r '$.spec' <<<"$w")" ]] || { echo "$id is neither --small nor --spec: only work that is ready to build is run (.cabinet/rules/ready-to-build.md)" >&2; exit 1; }
x="$(json -r '$.spec' <<<"$w")"
if [[ -n "$x" ]] && ! "$WS/bin/spec.sh" check "$x" >/dev/null 2>&1; then echo "$x is not ready to build (bin/spec.sh check $x)" >&2; exit 1; fi

mkdir -p -m 700 "$LOGDIR"
local lock="$K/run-$id.lock" log="$LOGDIR/run-$id.log"
# The tier on its Model: line is a teammate's text: a word that is not a tier stops the run here, before
# the lock and any agent, shown with each control character as ? (shown) on stderr and in the log.
tier_ok() {
  local mw; mw="$(json -r '$.model_word ?? ""' <<<"$1")"
  [[ "$(json '$.model_word === null' <<<"$1")" == true ]] || has "$TIERS" "$mw" && return 0
  x="$id: \"Model: $(shown "$mw")\" is not a tier (light, standard, strong): edit the line"
  echo "$x" >&2; ((dry)) || echo "=== $(date '+%F %T') $x" >>"$log"; exit 1
}
tier_ok "$w"
if ((dry == 0)); then
  mkdir "$lock" 2>/dev/null || { echo "$id is already being run ($lock; remove the folder, rm -r, if no run is)" >&2; exit 1; }
  # Its .gitignore keeps the run file out of git status, and so out of any commit (as the handoff lock's).
  trap 'run_unlock "$lock"' EXIT
  printf '*\n' > "$lock/.gitignore"
  RUN_LOCK="$lock" RUN_KIND=handoff RUN_WORK="$id"; run_note "" "" ""
fi
SPEND_LABEL="$id"
# What kind of work it is, for its estimates (lib.js estimate), and when the run began, for its run time.
est_work=spec; [[ "$(json -r '$.small' <<<"$w")" != true ]] || est_work=small
RUN_T0="$(date +%s)"
# A stop that needs the owner is remembered, so a scheduled run does not pay for it again; a run by
# hand clears it, the owner having settled it.
mark="$LOGDIR/run-$id.stopped"
((dry)) || [[ -n "${CABINET_RUN_SCHEDULED:-}" ]] || rm -f "$mark"
say() { echo "$*"; ((dry)) || echo "=== $(date '+%F %T') $*" >>"$log"; }
spent() { local c; c="$(json -r --arg i "$id" '$[$i]?.cost_usd ?? undefined' <<<"$(readiness)")"; [[ -n "$c" ]] && printf ', $%.2f so far' "$c"; return 0; }
# ended <line>: the run's last line, with its run time outside a dry run (lib.sh run_time).
ended() { if ((dry)); then printf '%s' "$1"; else run_time "$1" "$RUN_T0"; fi; }
# The stopped mark keeps stop's own words, with no run time: the scheduled run's skip line quotes it.
stop() { say "$(ended "Stopped: $1")"; ((dry)) && exit 1; echo "Log: $log"; printf '%s %s\n' "$(date +%F)" "$1" > "$mark"; exit 1; }
agent() {  # agent <role> <what it does> <prompt>
  if run_over_limit; then say "$(ended "Paused: this run's cost limit (\$$CABINET_RUN_LIMIT) is reached; the next run goes on from here")"; exit 3; fi
  ((dry)) || est_begin "$log" "$est_work"
  local t0 st=0
  say "$1: $2"
  t0="$(date +%s)"   # after the logged line, so a finish time counted from it is never a minute early
  if ((dry)); then est_step "" "$est_work" "$t0" "$1: $2"; exit 0; fi
  tier_for "$1"
  est_step "$log" "$est_work" "$t0" "$1: $2"
  AGENT=$1 PROMPT=$3
  run_limited "$CABINET_JOB_TIMEOUT" "the run's time limit (CABINET_JOB_TIMEOUT in cabinet.env)" run_agent >>"$log" 2>&1 || st=$?
  est_took "$log" "$1" "$t0"
  ((st == 0)) || stop "$1 did not finish (exit $st): see the log"
}
# tier_for <role>: the tier, model and effort run_agent uses for the agent about to start (RUN_TIER,
# RUN_MODEL, RUN_EFFORT, RUN_KEY), worked out again before each one, and its "Model:" line in the log.
# None for an entry with no Model line. A reviewer in CABINET_LIGHT_ROLES: light. Any other role: the
# line's word, one tier up for each BLOCK or CHANGES on the work and its reviews (reviewsOf, as the
# reviews above are found), never above strong.
tier_for() {
  local now e m=0 b i=0 t why
  now="$(readiness)"
  e="$(json -c --arg i "$id" '$[$i]' <<<"$now")"
  RUN_TIER=""
  tier_ok "$e"
  [[ "$(json '$.model_word === null' <<<"$e")" == false ]] || return 0
  if [[ "$1" != "$builder" ]] && has "$CABINET_LIGHT_ROLES" "$1"; then t=light why="reviewer in CABINET_LIGHT_ROLES"
  else
    t="$(json -r '$.model_word' <<<"$e")"
    why="$(json -r '$.model_reason ?? ""' <<<"$e" | cut -c1-200)"; why="$(shown "$why")"
    m="$(json --arg i "$id" '[$i, ...reviewsOf($, $i)].reduce((n, k) => n + Object.values($[k].blocks).reduce((a, c) => a + c, 0), 0)' <<<"$now")"
    case "$t" in light) b=0 ;; standard) b=1 ;; *) b=2 ;; esac
    i=$((b + m)); ((i <= 2)) || i=2
    case "$i" in 0) t=light ;; 1) t=standard ;; *) t=strong ;; esac
    ((m == 0)) || why="$why; up $((i - b)) after $m BLOCK or CHANGES"
  fi
  tier_get "$t"
  RUN_TIER="$t" RUN_MODEL="$TIER_MODEL" RUN_EFFORT="$TIER_EFFORT" RUN_KEY="$TIER_KEY"
  say "Model: $t ($(shown "${RUN_MODEL:-tool default}"), effort $(shown "${RUN_EFFORT:-tool default}")): $why"
}
# again <role>: for a reviewer asked again, the commits its last verdict on the review entry ($r) names
# and the ones made after them, so it reads only those (.cabinet/rules/reviews.md, "A re-review");
# nothing for a reviewer with no verdict yet. Worked out per repo: one holding some of those commits
# lists the commits on its HEAD after them; one of the builder's that holds none lists those made after
# the newest of them; any other lists the commits other verdicts name there. When it cannot tell (a
# commit in no repo, or not on its repo's HEAD, a repo of the builder's whose HEAD git cannot read, or
# another product repo with commits since that no verdict names), it says so and the reviewer reads the
# whole change.
again() {
  local a o c d n h s="" u="" t=0 x name url files link path rows left
  a="$(json -r --arg x "$1" '($.verdicts.filter((w) => w.role == $x).pop()?.commits ?? []).join(",")' <<<"$r")"
  [[ -n "$a" ]] || return 0
  o="$(json -r --arg a "$a" '[...new Set($.verdicts.flatMap((w) => w.commits))].filter((c) => !$a.split(",").includes(c)).join(" ")' <<<"$r")"
  rows="$(printf '\t%s\n' "$WS"; repos 2>/dev/null | while IFS=$'\t' read -r name url files link path; do printf '%s\t%s\n' "$name" "$(repo_dir "$path")"; done)"
  left=" ${a//,/ } "
  # ponytail: "since" is every later commit on the repo's HEAD (or, in a repo the verdict never named,
  # every one after its newest commit), this work's or not: it reads more than it needs, never less.
  # In a repo the verdict never named it goes by commit dates: a commit made after the verdict but dated
  # before it (another machine's clock behind) is missed only when no commit dated after it sits above.
  while IFS=$'\t' read -r n d; do
    [[ -e "$d/.git" ]] || continue
    h=""
    for c in ${a//,/ }; do git -C "$d" cat-file -e "$c^{commit}" 2>/dev/null && h="$h $c" && left="${left/ $c / }"; done
    [[ -n "$h" ]] || continue
    for c in $h; do
      git -C "$d" merge-base --is-ancestor "$c" HEAD 2>/dev/null || u=1
      x="$(git -C "$d" log -1 --format=%ct "$c")"; ((x > t)) && t=$x
    done
    x="$(git -C "$d" rev-list --reverse --abbrev-commit HEAD --not $h)" || u=1
    s="$s $x"
  done <<<"$rows"
  [[ -z "${left// /}" ]] || u=1
  while IFS=$'\t' read -r n d; do
    [[ -e "$d/.git" ]] || continue
    for c in ${a//,/ }; do git -C "$d" cat-file -e "$c^{commit}" 2>/dev/null && continue 2; done
    # Every commit on HEAD down to the deepest one dated at or after t, oldest first ("<full> <short>"):
    # one dated earlier above it is listed too, where git's --since would stop at it. Not for the
    # workspace (no name), which uses only the commits other verdicts name. When git cannot read HEAD
    # (no commits, or a broken repo), what is new there cannot be told, in any product repo: unknown.
    x=""
    if [[ -n "$n" ]]; then
      x="$(git -C "$d" log --topo-order --format='%H %h %ct' HEAD 2>/dev/null)" || u=1
      [[ -z "$x" ]] || x="$(awk -v t="$t" '{ l[NR] = $1 " " $2 } $3 >= t { k = NR } END { for (i = k; i > 0; i--) print l[i] }' <<<"$x")"
    fi
    if [[ -n "$n" && ( "$n" == "$builder" || "$(owner_of "$n")" == "$builder" ) ]]; then
      s="$s $(awk '{ print $2 }' <<<"$x")"
    else
      h=" "
      for c in $o; do git -C "$d" cat-file -e "$c^{commit}" 2>/dev/null && s="$s $c" && h="$h$(git -C "$d" rev-parse "$c^{commit}") "; done
      # Another product repo: a fix there that no verdict names cannot be told from other work.
      if [[ -n "$n" ]]; then for c in $(awk '{ print $1 }' <<<"$x"); do [[ "$h" == *" $c "* ]] || u=1; done; fi
    fi
  done <<<"$rows"
  s="$(echo $s | tr ' ' ',')"
  [[ -z "$u" ]] || s="unknown, read the whole change"
  echo "$1's last verdict covers $a, commits since: ${s:-none}"
}
# build: the builder's step. After it, a build whose status line still names no commit stops (Rule 4),
# unless the builder sent it back, which the next step says.
# For a role that is not a builder the step is "<role>: works on <ID>", its prompt the same in its role's terms.
# A builder that stopped for a review of the spec's plan gets it (plan_step), then its step again.
build() {
  while :; do
    build_step
    rd="$(readiness)"
    [[ "$(json -r --arg i "$id" '$[$i].status_now' <<<"$rd")" != rejected && "$(build_commits "$id" ${worker:+workspace} <<<"$rd" | json '$.named.length')" == 0 ]] || return 0
    plan_step || stop "$builder ran but $id's status line names no commit: the builder sets it to done naming each commit it made"
    step=$((step + 1)); ((step <= 30)) || stop "more steps than any piece of work takes; the owner looks at it"
  done
}
# plan_step: when the work is a spec's and check says its plan needs an architect review it has not passed,
# architect reviews it, as in spec run: back only on a PASS, with the spec still ready to build. Returns 1 when there is no such review to do.
plan_step() {
  local s c p o
  s="$(json -r --arg i "$id" '$[$i].spec' <<<"$rd")"
  [[ -n "$s" ]] || return 1
  # check exits 1 on a problem (a building spec whose plan changed is one): its JSON is what counts here.
  c="$("$WS/bin/spec.sh" check "$s" --json 2>/dev/null)" || true
  [[ -n "$c" && "$(json '$[0].plan_review_needed && $[0].plan_review != "PASS"' <<<"$c")" == true ]] || return 1
  p="$(json -r '$[0].missing_plans[0] ?? ""' <<<"$c")"
  if [[ -n "$p" ]]; then o="$(owner_of "$p")"; stop "${o:-$builder} wrote no plan for $p in $s"; fi
  if [[ "$(json -r '$[0].plan_review' <<<"$c")" != BLOCK ]]; then
    step=$((step + 1)); ((step <= 30)) || stop "more steps than any piece of work takes; the owner looks at it"
    agent architect "reviews the plan in $s" "Review the plan in $s as your role says, then record bin/spec.sh record $s --role architect PASS|BLOCK --note specs/adr/<note>.md."
    c="$("$WS/bin/spec.sh" check "$s" --json 2>/dev/null)" || true
  fi
  case "$(json -r '$[0].plan_review' <<<"$c")" in
    PASS) ;;
    BLOCK) stop "architect blocked the plan in $s: the builders revise it (its note says why) and set the spec to ready, then run again" ;;
    *) stop "architect recorded no review of the plan in $s" ;;
  esac
  # The builder's step can have changed more than the plan: a criterion qa passed, or the status.
  json -e '/^(ready|building)$/.test($[0].status) && $[0].problems.length == 0' <<<"$c" >/dev/null \
    || stop "$s is no longer ready to build: $(json -r '[$[0].status || "no status", $[0].problems.join("; ")].filter(Boolean).join(": ")' <<<"$c" | term_text) (bin/spec.sh check $s)"
}
build_step() {
  if [[ -n "$worker" ]]; then
    agent "$builder" "works on $id" "Pick up handoff $id, addressed to you (bin/handoff.sh list $builder), and do it as your role says. When it is done and committed, hand it on for review with bin/handoff.sh add --from $builder --to <every reviewer a critical area in AGENTS.md, or AGENTS.md itself, names for it> --depends-on $id, with its evidence, when any is named; then set $id to done, naming on its status line each commit you made, and no commit the work did not make, such as a base it built on. If it is not ready to do, set $id to rejected with what is missing instead."
  else
    agent "$builder" "builds $id" "Pick up handoff $id, addressed to you (bin/handoff.sh list $builder), and build it as .cabinet/rules/builders.md says. When its checks pass and it is committed, hand it on for review with bin/handoff.sh add --from $builder --to <every reviewer its subject needs> --depends-on $id, with its evidence, then set $id to done, naming on its status line each commit you made, and no commit the work did not make, such as a base it built on. If it is not ready to build, set $id to rejected with what is missing instead."
  fi
  built=1
}
while :; do
  step=$((step + 1)); ((step <= 30)) || stop "more steps than any piece of work takes; the owner looks at it"
  rd="$(readiness)"
  w="$(json -c --arg i "$id" '$[$i]' <<<"$rd")"
  # A status word the kit does not know (Done, closed, in-progress, none) is no step to take: stop, naming it,
  # checked each step, since an agent may have rewritten it.
  if ! json -e 'statusKnown($.status_now)' <<<"$w" >/dev/null; then
    x="$(node "$LIBJS" handoff-rows "$WS/HANDOFFS.md" | json -r --arg i "$id" '$.find((e) => e.id == $i)?.status_said ?? "no status line"' | term_text)"
    stop "$id has a status word the kit does not know ($x): rewrite its status line as one of open, acknowledged, done or rejected, then run it again"
  fi
  # Its reviews: every open entry that depends on it, not filed --small and not work for a builder (a
  # later handoff in a spec's chain), --spec or not. Ready only when every one that needs review is.
  vs="$(json -r --arg i "$id" 'reviewsOf($, $i).filter((k) => !statusClosed($[k].status_now)).join(" ")' <<<"$rd")"
  v="$(json -r --arg v "$vs" '$v.split(" ").find((k) => $[k]?.ready === false)' <<<"$rd")"
  # No step left on its reviews (none open, or every one ready): what the build itself says decides
  # (Rules 1 to 3 of ready to push). A build is ready to push only when its status line names a commit in
  # a product repo (build_commits) and a ready open review covers each one it names; a passed review of a
  # plan, a spec or a note never stands in for the build.
  if [[ -z "$vs" || -z "$v" ]]; then
    st="$(json -r '$.status_now' <<<"$w")"
    [[ "$st" != rejected ]] || stop "$builder sent $id back (its status line says why)"
    if [[ -z "$vs" && "$st" == done ]]; then
      x="$(json -r --arg i "$id" 'Object.keys($).find((k) => k != $i && $[k].small && new RegExp("(^|[^0-9A-Za-z-])" + $i + "($|[^0-9])").test($[k].depends_on)
        && !statusClosed($[k].status_now))' <<<"$rd")"
      [[ -z "$x" ]] || stop "$id is done, but $x, which depends on it, does not count as a review because it was filed --small: the builder hands on with --depends-on $id, without --small"
    fi
    bc="$(build_commits "$id" ${worker:+workspace} <<<"$rd")"
    if [[ "$(json '$.named.length' <<<"$bc")" == 0 ]]; then
      [[ "$st" != done || -z "$worker" ]] || stop "$id is done but its status line names no commit, so nothing was made to review"
      [[ "$st" != done ]] || stop "$id is done but its status line names no commit in a product repo, so nothing was built to push"
      build; continue
    fi
    # Done work of a role that is not a builder, with no review, all of it in the workspace: finished unless
    # its commits change a critical area (Rule 3). A commit in a product repo always needs a review, as a
    # builder's does (E2), so it falls through to the builder's stop.
    if [[ -z "$vs" && -n "$worker" && "$st" == done && "$(json '$.workspace.length == $.named.length' <<<"$bc")" == true ]]; then
      x="$(areas_hit "$(json -r '$.named.join(",")' <<<"$bc")" | area_who)"
      [[ -z "$x" ]] || stop "$id is done, its commits change $x, and no review handoff depends on it: $builder hands on with --depends-on $id"
      say "$(ended "$id is done; no review is expected for it")"
      rm -f "$mark"; exit 0
    fi
    if [[ -z "$vs" ]]; then
      [[ "$st" != done ]] || stop "$id is done, but no review handoff depends on it: the builder hands on with --depends-on $id"
      ((built == 0)) || stop "$builder ran but filed no review handoff for $id"
      build; continue
    fi
    x="$(json -r --arg v "$vs" '$v.split(" ").filter((k) => $[k].ready === true).join(", ")' <<<"$rd")"
    [[ -n "$x" ]] || stop "${vs// /, } needs no review, so there is nothing to run"
    u="$(json -r '$.uncovered.join(", ")' <<<"$bc")"
    [[ -z "$u" ]] || stop "$id names $u, which no passed review covers: the builder hands on with --depends-on $id; a commit this work did not make, such as a base it built on, comes off its status line"
    if [[ -n "$worker" && "$(json '$.workspace.length == $.named.length' <<<"$bc")" == true ]]; then
      say "$(ended "$id is done: every reviewer passed $x; its commits are in the workspace, so there is nothing to push")"
      rm -f "$mark"; exit 0
    fi
    say "$(ended "$id is ready to push: every reviewer passed $x$(spent). Push it from your terminal; chief-of-staff closes $x once it is pushed.")"
    rm -f "$mark"; exit 0
  fi
  r="$(json -c --arg v "$v" '$[$v]' <<<"$rd")"
  if [[ "$(json '$.blocking.length' <<<"$r")" != 0 ]] && ((fixed == 0)); then
    # The loop breaker: a reviewer's BLOCK or CHANGES are counted over every run (blocks, from git's
    # history of HANDOFFS.md), so one past --retries goes to the owner, though this run fixed nothing yet.
    rounds=$((rounds + 1))
    ((rounds <= retries)) || stop "$(json -r '$.blocking.join(", ")' <<<"$r") still block $v after $retries fix round(s): the owner decides (fix it, change the work, or override)"
    x="$(json -r --argjson n "$retries" '$.blocking.filter((b) => ($.blocks[b] ?? 0) > $n).map((b) => b + " has blocked it " + $.blocks[b] + " times").join(", ")' <<<"$r")"
    [[ -z "$x" ]] || stop "$x on $v, more than --retries allows ($retries): the owner decides (fix it another way, change the work, override the BLOCK, or drop it)"
    ag="$(for x in $(json -r --each '$.blocking' <<<"$r"); do again "$x"; done | sed '1!s/^/; /' | tr -d '\n')"
    agent "$builder" "fixes what $(json -r '$.blocking.join(", ")' <<<"$r") blocked, round $rounds${ag:+ ($ag)}" "Handoff $v, your work for $id, has a BLOCK or CHANGES from $(json -r '$.blocking.join(", ")' <<<"$r"): their notes (the Verdict lines on $v) say what to fix. Fix it in your repo with a test, commit, and attach new evidence to $v (bin/handoff.sh attach $v <file or URL> --from $builder) when what people see changed. Run only the checks your fix touches, as the repo's AGENTS.md says to run one part, and attach those logs; the full checks run once, on the last commit before a push. The reviewers check again after you."
    fixed=1; continue
  fi
  todo="$(json -r --each '[...new Set([...$.blocking, ...$.stale, ...$.missing])].sort()' <<<"$r")"
  [[ -n "$todo" ]] || stop "$v is not ready, and no reviewer is waiting: see bin/handoff.sh list --json"
  for x in $todo; do
    before="$(json -c --arg x "$x" '$.verdicts.filter((w) => w.role == $x)' <<<"$r")"
    ag="$(again "$x")"
    agent "$x" "verifies $v${ag:+ again ($ag)}" "Verify handoff $v as your role says, then record your verdict with bin/handoff.sh record $v --role $x PASS|BLOCK|CHANGES --commits <every commit of the work> --note <your note>.${ag:+ You are asked again: $ag. Read as .cabinet/rules/reviews.md says under A re-review: your last note, the commits since and the files they change, with each of your earlier findings checked against them.}"
    [[ "$(json -c --arg x "$x" --arg v "$v" '$[$v].verdicts.filter((w) => w.role == $x)' <<<"$(readiness)")" != "$before" ]] || stop "$x recorded no verdict on $v"
  done
  fixed=0
done
}

verb="${1:-}"; (($#)) && shift
case "$verb" in
  add) h_add "$@" ;;
  attach) h_attach "$@" ;;
  record) h_record "$@" ;;
  run) h_run "$@" ;;
  list) h_list "$@" ;;
  archive) h_archive "$@" ;;
  *) echo "usage: bin/handoff.sh add|attach|record|list|run|archive (see the top of this file)" >&2; exit 2 ;;
esac
