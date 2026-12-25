#!/usr/bin/env bash
# Specs, one per feature in specs/ (.cabinet/rules/ready-to-build.md).
#
#   bin/spec.sh check [spec] [--json]
#       Every spec (or one) against what its status needs. ready: acceptance criteria, no TBD in
#       Rules, every decision answered, its repos (or workspace areas) named, and a qa PASS on the
#       acceptance criteria as they are now; for one built in a repo a web or mobile builder owns, with
#       design-lead on the team, also a "## Design" section with a design-lead PASS on it as it is now. building: also a plan for each repo ("### <repo>" under "## Plan"), and, for
#       more than one repo or any critical area in areas, an architect PASS on the plan as it is now. draft, shipped and dropped
#       need nothing. Prints each spec with its problems; exit 1 when any has one. A building spec
#       that is released (finished, and each repo's named commits in a version tag) prints
#       "<spec> (building): in <repo> <tag>, released: set it to shipped" instead, and is no problem.
#       --json: [{spec, status, problems, repos, missing_plans, plan_review_needed, plan_review, released}],
#       released null or {repo: tag}.
#   bin/spec.sh list [--json]
#       Every spec with its status, "<spec> (<status>)"; --json: [{spec, status, released}]. Exit 0.
#   bin/spec.sh list --released <repo> [<commit>] [--json]
#       The building specs a release of <repo> at <commit> (default the repo's HEAD) completes, one per
#       line, "(<repo>, ... not released yet)" after one whose other repos are not; "No spec ships in this
#       release." when none. --json: [{spec, not_released}]. Exit 0; 2 for a repo not in repos.tsv or no commit.
#   bin/spec.sh record <spec> --role qa|architect|design-lead <PASS|BLOCK> --note <file>
#       A review of a spec: qa of its acceptance criteria (can each be tested?), architect of its
#       plan, design-lead of its design. Writes, or replaces, the role's "- Verdict:" line under "## Reviews" with today's date
#       and a fingerprint of the part reviewed, so a later change to it needs a new review, and
#       commits the spec. The spec and the note must be committed.
#   bin/spec.sh run <spec> [--retries <n>] [--dry-run]
#       Move a spec that is ready to build until all its work is ready to push, an agent run per step:
#       chief-of-staff routes it (one handoff per builder, --spec), each builder writes its plan, and
#       for more than one repo or any critical area architect reviews the plan; then each of its handoffs to one builder is
#       run in order (bin/handoff.sh run, with --retries); a routing request or a review filed --spec
#       is not its work, and a done one whose commits are all in one version tag is passed over. It stops at the
#       first step that does not finish, as handoff run does, or when check finds a problem in the spec, and
#       says why. Logged as run-<spec>.log; routing, plans and review are recorded under the
#       spec's path in the spend file, each handoff's runs under its ID. A released spec (check) is
#       refused with check's line for it, exit 1, before any step.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

# spec_py check <spec>... | released <repo> <commit> <spec>... | tag <commit>... | record <spec> <role> <verdict> <date> <note>: reads and writes specs.
spec_py() {
  local mode=$1; shift
  node "$LIBJS" "spec-$mode" "$WS" "$@"
}
# The repos.tsv repos and their folders, "<name><TAB><folder>" per line (REPOS for spec-check, spec-released and spec-tag).
repo_folders() { local name url files link path; while IFS=$'\t' read -r name url files link path; do printf '%s\t%s\n' "$name" "$(repo_dir "$path")"; done < <(repos 2>/dev/null); }
# all_specs: every spec in specs/, by file name, one per line.
all_specs() { local f; for f in "$WS"/specs/*.md; do [[ -f "$f" ]] || continue; case "${f##*/}" in _template.md|ROADMAP.md) continue ;; esac; echo "specs/${f##*/}"; done; }

s_check() {
local json=0 one="" f
local -a files
files=()
while (($#)); do
  case "$1" in
    --json) json=1; shift ;;
    -*) echo "unknown option $1. usage: bin/spec.sh check [spec] [--json]" >&2; exit 2 ;;
    *) [[ -z "$one" ]] || { echo "one spec at a time. usage: bin/spec.sh check [spec] [--json]" >&2; exit 2; }; one="$1"; shift ;;
  esac
done
if [[ -n "$one" ]]; then
  if [[ -f "$one" ]]; then one="$(cd "$(dirname "$one")" && pwd -P)/$(basename "$one")"; one="${one#"$WS"/}"; fi
  [[ "$one" =~ ^specs/[^/]+\.md$ && -f "$WS/$one" ]] || { echo "no spec $one (a file specs/<feature>.md in the workspace)" >&2; exit 2; }
  files=("$one")
else
  while IFS= read -r f; do files+=("$f"); done < <(all_specs)
fi
local out='[]' n o ui=""
# What people see is designed first, when design-lead is on the team (.cabinet/rules/ready-to-build.md).
if has "$(team_roles)" design-lead; then
  for n in $(repos 2>/dev/null | cut -f1); do o="$(owner_of "$n")"; [[ "$o" == web || "$o" == mobile ]] && ui+="$n "; done
fi
((${#files[@]})) && out="$(UI_REPOS="$ui" AREAS="$(critical_areas | cut -f1)" REPOS="$(repo_folders)" spec_py check "${files[@]}")"
# A released spec shows as released in place of its problems, and is none.
local bad='$.filter((s) => s.problems.length && !s.released).length'
if ((json)); then json '$' <<<"$out"
else
  json -r --each '$.map((s) => s.spec + " (" + (s.status || "no status") + "): " + (s.released ? "in " + releasedIn(s) + ", released: set it to shipped" : s.problems.length ? s.problems.join("; ") : "ok"))' <<<"$out" | term_text
  [[ "$(json "$bad" <<<"$out")" == 0 ]] && echo "Every spec has what its status needs." \
    || echo "Not ready for their status: fix each problem, or set the spec's status back (draft)."
fi
[[ "$(json "$bad" <<<"$out")" == 0 ]] || exit 1   # a problem found: exit 1, said, not a failure trace
}

s_list() {
usage="usage: bin/spec.sh list [--released <repo> [<commit>]] [--json]"
local json=0 rel=0 repo="" commit="" out
local -a files
files=()
while (($#)); do
  case "$1" in
    --json) json=1; shift ;;
    --released) (($# >= 2)) && [[ "$2" != -* ]] || { echo "--released needs a repo. $usage" >&2; exit 2; }; rel=1; repo="$2"; shift 2
      if (($#)) && [[ "$1" != -* ]]; then commit="$1"; shift; fi ;;
    -*) echo "unknown option $1. $usage" >&2; exit 2 ;;
    *) echo "unexpected $1. $usage" >&2; exit 2 ;;
  esac
done
while IFS= read -r f; do files+=("$f"); done < <(all_specs)
if ((rel == 0)); then
  out='[]'
  ((${#files[@]})) && { out="$(s_check --json)" || true; }
  if ((json)); then json '$.map((s) => ({ spec: s.spec, status: s.status, released: s.released }))' <<<"$out"
  else json -r --each '$.map((s) => s.spec + " (" + (s.status || "no status") + ")")' <<<"$out" | term_text; fi
  return 0
fi
out="$(REPOS="$(repo_folders)" spec_py released "$repo" "${commit:-HEAD}" ${files[@]+"${files[@]}"})" || exit $?
if ((json)); then json '$' <<<"$out"
elif [[ "$(json '$.length' <<<"$out")" == 0 ]]; then echo "No spec ships in this release."
else json -r --each '$.map((s) => s.spec + (s.not_released.length ? " (" + s.not_released.join(", ") + " not released yet)" : ""))' <<<"$out" | term_text; fi
}

s_record() {
usage="usage: bin/spec.sh record <spec> --role qa|architect|design-lead <PASS|BLOCK> --note <file>"
local spec="" role="" verdict="" note="" rel
while (($#)); do
  case "$1" in
    --role|--note)
      (($# >= 2)) || { echo "$1 needs a value. $usage" >&2; exit 2; }
      [[ "$1" == --role ]] && role="$(printf %s "$2" | tr '[:upper:]' '[:lower:]')" || note="$2"
      shift 2 ;;
    -*) echo "unknown option $1. $usage" >&2; exit 2 ;;
    *) if [[ -z "$spec" ]]; then spec="$1"; elif [[ -z "$verdict" ]]; then verdict="$(printf %s "$1" | tr '[:lower:]' '[:upper:]')"; else echo "one verdict only. $usage" >&2; exit 2; fi; shift ;;
  esac
done
[[ -n "$spec" ]] || { echo "the spec first. $usage" >&2; exit 2; }
[[ "$role" =~ ^(qa|architect|design-lead)$ ]] || { echo "--role is qa (the acceptance criteria), architect (the plan) or design-lead (the design). $usage" >&2; exit 2; }
[[ "$verdict" =~ ^(PASS|BLOCK)$ ]] || { echo "the verdict is PASS or BLOCK. $usage" >&2; exit 2; }
[[ -n "$note" ]] || { echo "--note needs the file that holds the details. $usage" >&2; exit 2; }
spec="$(ws_md "the spec" "$spec")" || exit 1
[[ "$spec" =~ ^specs/[^/]+\.md$ && "$spec" != specs/_template.md && "$spec" != specs/ROADMAP.md ]] || { echo "$spec is not a spec (specs/<feature>.md)" >&2; exit 1; }
rel="$(ws_md --note "$note")" || exit 1
[[ "$rel" != "$spec" ]] || { echo "the note is the review's own file, not the spec" >&2; exit 1; }
spec_py record "$spec" "$role" "$verdict" "$(date +%F)" "$rel"
git -C "$WS" commit -q -m "specs: ${spec#specs/} $role $verdict" -- "$spec" || { echo "recorded on $spec, but the commit failed (see above): commit it yourself" >&2; exit 1; }
echo "$spec: $role $verdict recorded and committed"
}

s_run() {
usage="usage: bin/spec.sh run <spec> [--retries <n>] [--dry-run]"
local spec="" retries=2 dry=0 routed=0 step=0 st works w r o x c total out="" ran rd bc released
local -a pass
pass=()
while (($#)); do
  case "$1" in
    --retries) (($# >= 2)) || { echo "$1 needs a value. $usage" >&2; exit 2; }; retries="$2"; pass+=(--retries "$2"); shift 2 ;;
    --dry-run) dry=1; shift ;;
    -*) echo "unknown option $1. $usage" >&2; exit 2 ;;
    *) [[ -z "$spec" ]] || { echo "one spec at a time. $usage" >&2; exit 2; }; spec="$1"; shift ;;
  esac
done
[[ "$retries" =~ ^[0-9]+$ ]] || { echo "--retries is a number of fix rounds, like 2. $usage" >&2; exit 2; }
[[ -n "$spec" ]] || { echo "the spec first. $usage" >&2; exit 2; }
spec="$(ws_md "the spec" "$spec")" || exit 1
[[ "$spec" =~ ^specs/[^/]+\.md$ && "$spec" != specs/_template.md && "$spec" != specs/ROADMAP.md ]] || { echo "$spec is not a spec (specs/<feature>.md)" >&2; exit 1; }
cd "$WS"
# check's JSON for the spec, a problem found (exit 1) or not; one check cannot read at all is a problem too.
sc() {
  local c
  c="$("$WS/bin/spec.sh" check "$spec" --json 2>/dev/null)" || true
  [[ -n "$c" ]] || c='[{"status":"no status","problems":["the spec cannot be read"],"missing_plans":[]}]'
  json -c '$[0]' <<<"$c"
}
# problems <sc's JSON>: "<status>: <problems>", as check prints them.
problems() { json -r '($.status || "no status") + ": " + $.problems.join("; ")' <<<"$1" | term_text; }
st="$(sc)"
# A released spec is not work (Rule 5): check's line for it, and no step.
[[ "$(json '!!$.released' <<<"$st" 2>/dev/null)" != true ]] || { json -r '$.spec + " (building): in " + releasedIn($) + ", released: set it to shipped"' <<<"$st" | term_text >&2; exit 1; }
[[ "$(json -r '$.status' <<<"$st")" =~ ^(ready|building)$ && "$(json '$.problems.length' <<<"$st")" == 0 ]] \
  || { echo "$spec is not ready to build: $(problems "$st") (bin/spec.sh check $spec)" >&2; exit 1; }

mkdir -p -m 700 "$LOGDIR"
local name="${spec#specs/}"; name="${name%.md}"
local lock="$K/run-spec-$name.lock" log="$LOGDIR/run-$name.log"
if ((dry == 0)); then
  mkdir "$lock" 2>/dev/null || { echo "$spec is already being run ($lock; remove the folder, rm -r, if no run is)" >&2; exit 1; }
  out="$(mktemp)"
  trap 'run_unlock "$lock"; rm -f "$out"' EXIT
  # The run file (cabinet status), kept out of git by the lock's .gitignore.
  printf '*\n' > "$lock/.gitignore"
  RUN_LOCK="$lock" RUN_KIND=spec RUN_WORK="$spec"; run_note "" "" ""
fi
SPEND_LABEL="$spec"
RUN_T0="$(date +%s)"   # for its run time (lib.sh run_time)
local mark="$LOGDIR/run-spec-$name.stopped"
((dry)) || [[ -n "${CABINET_RUN_SCHEDULED:-}" ]] || rm -f "$mark"
say() { echo "$*"; ((dry)) || echo "=== $(date '+%F %T') $*" >>"$log"; }
# ended <line>: the run's last line, with its run time outside a dry run; the stopped mark keeps stop's own words.
ended() { if ((dry)); then printf '%s' "$1"; else run_time "$1" "$RUN_T0"; fi; }
stop() { say "$(ended "Stopped: $1")"; ((dry)) && exit 1; echo "Log: $log"; printf '%s %s\n' "$(date +%F)" "$1" > "$mark"; exit 1; }
agent() {  # agent <role> <what it does> <prompt>
  if run_over_limit; then say "$(ended "Paused: this run's cost limit (\$$CABINET_RUN_LIMIT) is reached; the next run goes on from here")"; exit 3; fi
  ((dry)) || est_begin "$log" specrun
  local t0 st=0
  say "$1: $2"
  t0="$(date +%s)"   # after the logged line, so a finish time counted from it is never a minute early
  if ((dry)); then est_step "" spec "$t0" "$1: $2"; exit 0; fi
  est_step "$log" spec "$t0" "$1: $2"
  AGENT=$1 PROMPT=$3
  run_limited "$CABINET_JOB_TIMEOUT" "the run's time limit (CABINET_JOB_TIMEOUT in cabinet.env)" run_agent >>"$log" 2>&1 || st=$?
  est_took "$log" "$1" "$t0"
  ((st == 0)) || stop "$1 did not finish (exit $st): see the log"
}
# Its work: every handoff filed with --spec for it to one builder, not sent back, oldest first (the order
# routing set, by the handoff reader's idOrder). A routing request or a review filed with --spec is not work
# for a builder.
work() { readiness | json -r --each --arg s "$spec" 'Object.keys($).filter((k) => $[k].spec == $s && $[k].builder !== null && $[k].status_now != "rejected").sort(idOrder)'; }
while :; do
  step=$((step + 1)); ((step <= 20)) || stop "more steps than a spec takes; the owner looks at it"
  works="$(work)"
  if [[ -z "$works" ]]; then
    ((routed == 0)) || stop "chief-of-staff routed nothing for $spec"
    agent chief-of-staff "routes $spec" "Route $spec as your role says (\"Routing a task\"): one handoff per owning builder, each filed with --spec $spec, ordered by dependency, a later entry naming the earlier IDs it depends on, as that section says. Route nothing else."
    routed=1; continue
  fi
  st="$(sc)"
  [[ "$(json '$.problems.length' <<<"$st")" == 0 ]] || stop "$spec is no longer ready to build: $(problems "$st") (bin/spec.sh check $spec)"
  x="$(json -r --each '$.missing_plans' <<<"$st")"; x="${x%%$'\n'*}"
  if [[ -n "$x" ]]; then
    o="$(owner_of "$x")"; [[ -n "$o" ]] || stop "$x has no owning role in the team table, so no one plans it"
    agent "$o" "plans $x" "Write your plan for $x in $spec, under \"## Plan\" as \"### $x\" (.cabinet/rules/ready-to-build.md): the files you change, the tests you add, the order across repos, the risks, and name its design choices in one sentence. Commit the spec. Do not build yet."
    [[ "$(sc | json --arg x "$x" '$.missing_plans.includes($x)')" == false ]] || stop "$o wrote no plan for $x in $spec"
    continue
  fi
  if [[ "$(json '$.plan_review_needed' <<<"$st")" == true && "$(json -r '$.plan_review' <<<"$st")" != PASS ]]; then
    [[ "$(json -r '$.plan_review' <<<"$st")" != BLOCK ]] || stop "architect blocked the plan in $spec: the builders revise it (its note says why), then run again"
    agent architect "reviews the plan in $spec" "Review the plan in $spec as your role says, then record bin/spec.sh record $spec --role architect PASS|BLOCK --note specs/adr/<note>.md."
    [[ "$(sc | json -r '$.plan_review')" =~ ^(PASS|BLOCK)$ ]] || stop "architect recorded no review of the plan in $spec"
    continue
  fi
  ran="" released=""
  for w in $works; do
    # A work entry that is done, names no commit and has no open review (a plan fix) has nothing to build
    # or push: passed over, by name (Rule 6). One that names a commit, or has a review, is run.
    rd="$(readiness)"
    if [[ "$(json -r --arg i "$w" '$[$i].status_now' <<<"$rd")" == done ]]; then
      bc="$(build_commits "$w" <<<"$rd" | json -r '$.named.join(" ")')"
      if [[ -z "$bc" && "$(json --arg i "$w" 'reviewsOf($, $i).some((k) => !statusClosed($[k].status_now))' <<<"$rd")" == false ]]; then
        say "$w is done and names no commit, with no review: nothing to build or push, passed over"; continue
      fi
      # Nor has one whose commits one version tag of its repo all holds: an earlier release's build.
      x=""; [[ -z "$bc" ]] || x="$(REPOS="$(repo_folders)" spec_py tag $bc)"
      if [[ -n "$x" ]]; then released=1; say "$w is done and released in $x: passed over"; continue; fi
    fi
    ran+="$w"$'\n'
    # A dry run prints each entry's next step in turn: one ready to push (or done) goes on to the next,
    # any other stops the run there, as the real run would stop or run that step.
    if ((dry)); then
      x=0; r="$("$WS/bin/handoff.sh" run "$w" --dry-run)" || x=$?
      [[ -z "$r" ]] || printf '%s\n' "$r"
      ((x == 0)) || exit "$x"
      grep -Eq "^$w is (ready to push: |done[:;] )" <<<"$r" || exit 0
      continue
    fi
    est_begin "$log" specrun
    say "running $w"
    run_note "" "" ""   # the handoff run's own lock says who runs now; this one names no agent meanwhile
    # Its output, a refusal on stderr too, goes to the screen and this log; the stop names how it ended,
    # or, when it ended before a step (a refusal), its last line.
    # The exit code from PIPESTATUS, never through a file.
    x=0; : >"$out"; "$WS/bin/handoff.sh" run "$w" ${pass[@]+"${pass[@]}"} 2>&1 | tee -a "$log" "$out" || x=${PIPESTATUS[0]}
    ((x != 3)) || exit 3   # the cost limit: paused, not stopped
    ((x == 0)) || { r="$(run_result <"$out")" || r="$(tail -1 "$out")"; r="${r#Stopped: }"
      # Without the handoff run's own run time, and the "." added before it (no stop line ends in one).
      case "$r" in *". Run time: "*) r="${r%. Run time: *}" ;; esac
      stop "$w did not reach ready to push, so the rest of $spec waits: ${r:-its run ended with exit $x and printed nothing; see $LOGDIR/run-$w.log}"; }
  done
  [[ -n "$ran" || -z "$released" ]] || stop "all the work of $spec is released, so there is nothing to push: set it to shipped"
  [[ -n "$ran" ]] || stop "$spec has no work that names a commit, so nothing is ready to push"
  # What it cost: routing, plans and review under the spec, each handoff's runs under its ID.
  total="$(awk -F'\t' -v l=" $spec $(printf '%s' "$ran" | tr '\n' ' ') " 'index(l, " " $2 " ") { t += $4 } END { printf "%.6f", t }' "$SPEND" 2>/dev/null || echo 0)"
  say "$(ended "$spec is ready to push: all its work ($(printf '%s' "$ran" | paste -sd ' ' - | sed 's/ /, /g')) passed review$(awk -v t="$total" 'BEGIN { if (t > 0) printf ", $%.2f in all", t }'). Push it from your terminal.")"
  ((dry)) || rm -f "$mark"; exit 0
done
}

verb="${1:-}"; (($#)) && shift
case "$verb" in
  check) s_check "$@" ;;
  list) s_list "$@" ;;
  record) s_record "$@" ;;
  run) s_run "$@" ;;
  *) echo "usage: bin/spec.sh check|list|record|run (see the top of this file)" >&2; exit 2 ;;
esac
