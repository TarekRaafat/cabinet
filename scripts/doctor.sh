#!/usr/bin/env bash
# Check that this machine matches the workspace: repos present, local-only
# files and links in place, roles built, kit files unedited, every push
# guardrail on, the manual current, schedules and backups running.
# Changes nothing in the workspace, the repos or your settings; to check
# opencode and Grok it runs `opencode debug` and `grok inspect`, which may
# write their own caches. Exits non-zero when something needs attention.
set -uo pipefail
source "$(dirname "$0")/lib.sh"
#
#   bin/doctor.sh                  a summary of what needs you, then the full report
#   bin/doctor.sh --fix [--yes]    also run the fixes it knows (bootstrap, roles, snapshot, deps), asking first;
#                                  installing tools (deps) always asks, even with --yes
#   bin/doctor.sh --json           the results as JSON, for agents and scripts
JSON=0 FIX=0 YES=0
for a in "$@"; do
  case "$a" in --json) JSON=1 ;; --fix) FIX=1 ;; -y|--yes) YES=1 ;; *) echo "usage: doctor.sh [--fix [--yes]] [--json]" >&2; exit 2 ;; esac
done
problems=0 cur=""
REC="$(mktemp)"; trap 'rm -f "$REC"' EXIT
section() { cur="$1"; }
# One line per result: level, section, check ID, message. The ID names the check and never
# changes when its message is reworded (docs/troubleshooting.md lists them). A message that
# spans lines (a script's output) is joined with "; ".
rec()  { local m="$3"; m="${m//$'\t'/ }"; printf '%s\t%s\t%s\t%s\n' "$1" "$cur" "$2" "${m//$'\n'/; }" >> "$REC"; }
ok()   { local id="$1"; shift; rec ok "$id" "$*"; }
bad()  { local id="$1"; shift; rec fix "$id" "$*"; problems=$((problems + 1)); }
note() { local id="$1"; shift; rec note "$id" "$*"; }

section "Tools"
miss="$(deps_missing)"
if [[ -z "$miss" ]]; then ok deps.required "the tools cabinet needs are here (${DEPS_REQUIRED// /, })"
else h="$(deps_hint "$miss")"; bad deps.required "cabinet needs ${miss// /, }, not found ($h; cabinet doctor --fix runs it, asking first)"; fi
if v="$(node_old)"; then bad deps.node "cabinet needs Node.js $NODE_MIN or newer; this is $v ($(node_hint))"
elif [[ " $miss " != *" node "* ]]; then ok deps.node "Node.js is $NODE_MIN or newer"; fi

section "Settings and job files"
# Read as text (lib.sh): an unreadable cabinet.env stopped the doctor already. What is left: keys cabinet
# does not read, unreadable or badly named job files, and commands not approved on this machine.
[[ -z "$LAYOUT_NOTE" ]] || bad settings.layout "$LAYOUT_NOTE"
for m in ${SET_UNKNOWN[@]+"${SET_UNKNOWN[@]}"}; do note settings.unknown "$m"; done
for m in ${JOB_BAD_M[@]+"${JOB_BAD_M[@]}"}; do [[ "$m" == *"not a literal value"* ]] && m+=" (write the value out, or fix the line)"; bad settings.literal "$m"; done
for m in ${JOB_BADNAME[@]+"${JOB_BADNAME[@]}"}; do n="$(shown "$m")"; bad jobs.name "jobs/$n is not a job name (letters, digits and . _ -, not starting with -), so it is never listed or scheduled: rename it"; done
tracked=0
git -C "$WS" ls-files --error-unmatch cabinet.local.env >/dev/null 2>&1 && { tracked=1; bad settings.local-tracked "cabinet.local.env is tracked by git, so no approval in it counts: git rm --cached cabinet.local.env, then approve again"; }
if [[ "$CABINET_RUNNER" == custom && -n "$CABINET_RUNNER_CMD" ]] && ! approved cabinet.env CABINET_RUNNER_CMD "$CABINET_RUNNER_CMD" 2>/dev/null; then
  m="$(not_approved cabinet.env CABINET_RUNNER_CMD)"; bad commands.approved "$m"
fi
for jf in "$WS"/jobs/*.job; do
  j="$(basename "$jf" .job)"
  [[ -f "$jf" ]] && job_name_ok "$j" && ! job_bad "$j" >/dev/null || continue
  for k in COMMAND AFTER; do
    v="$(job_get "$j" "$k")"
    [[ -z "$v" ]] || approved "jobs/$j.job" "$k" "$v" 2>/dev/null || { m="$(not_approved "jobs/$j.job" "$k")"; bad commands.approved "$m"; }
  done
done
[[ ${#SET_UNKNOWN[@]} -gt 0 || ${#JOB_BAD_M[@]} -gt 0 || ${#JOB_BADNAME[@]} -gt 0 ]] || ok settings.literal "cabinet.env and the job files hold literal values only"

section "Product repos"
before=$problems
# Each local-only entry that is not a plain path inside its repo is skipped by every reader (repos in lib.sh).
while IFS= read -r m; do [[ "$m" == *"skipped the local-only file"* ]] && bad repos.local-path "$m: list it as a path inside the repo"; done < <(repos 2>&1 >/dev/null)
while IFS=$'\t' read -r name url files link path; do
  repo="$(repo_dir "$path")"
  # A refused row (row_refused in lib.sh) is not looked into. Backups leave it out and delete no old archive.
  if why="$(row_refused "$name" "$path" "$url" "$files")"; then
    if [[ -z "$CABINET_BACKUP_DIR" ]]; then bad repos.present "$name: $why, not used"
    elif [[ -d "$repo" ]]; then bad repos.present "$name: $why, not used; backups leave it out, and no old backup is deleted until this is fixed"
    else bad repos.present "$name: $why, not used; no old backup is deleted until this is fixed"; fi
    continue
  fi
  nogit=0
  if no_git "$repo" "$url"; then nogit=1; ok repos.present "$name: a folder without git at $repo"
  elif [[ ! -e "$repo/.git" ]]; then bad repos.present "$name: no repo at $repo (run bin/bootstrap.sh)"; continue
  fi
  if [[ "${files:--}" != "-" ]]; then
    set -f; fl=($files); set +f
    for f in "${fl[@]}"; do
      live="$repo/$f" snap="$WS/local/$name/$f"
      if linked "$repo" "$f" || linked "$WS" "local/$name/$f"; then
        bad repos.local-path "$name/$f: a symlink on the way, in the repo or in local/, so snapshot and bootstrap skip it: remove the link"
      elif [[ ! -f "$live" ]]; then bad repos.local-file "$name/$f missing"
      elif [[ ! -f "$snap" ]]; then bad repos.snapshot "$name/$f not in snapshot (run bin/repo.sh snapshot)"
      elif ! cmp -s "$live" "$snap"; then note repos.snapshot "$name/$f changed since last snapshot"
      fi
      ((nogit)) || { git -C "$repo" ls-files --error-unmatch "$f" >/dev/null 2>&1 && bad repos.local-file-tracked "$name/$f is tracked in the product repo but listed as local-only"; }
    done
  fi
  # A folder without git gets the link once it has an AGENTS.md, as bootstrap makes it, and has no git to exclude it from.
  if [[ "${link:-}" == "yes" ]] && { ((nogit == 0)) || [[ -f "$repo/AGENTS.md" ]]; }; then
    [[ -L "$repo/CLAUDE.md" && "$(readlink "$repo/CLAUDE.md")" == "AGENTS.md" ]] || bad repos.claude-link "$name/CLAUDE.md is not a link to AGENTS.md"
  fi
  # Only repos whose instruction files the workspace manages (link yes) must keep them out of git.
  if [[ "${link:-}" == "yes" ]] && ((nogit == 0)); then
    st="$(git -C "$repo" status --porcelain -- AGENTS.md CLAUDE.md 2>/dev/null | grep '^??' || true)"
    [[ -n "$st" ]] && bad repos.instructions-excluded "$name: instruction files show as untracked (missing exclude entry)"
  fi
  # A session whose folder was deleted by hand: git keeps it listed until a prune, which only the owner runs.
  rq="$(abspath "$repo")"; rqs="$(printf '%q' "$rq")"
  while IFS=$'\t' read -r s sf sb; do
    [[ -d "$sf" ]] || note sessions.gone "$name: the folder of session $s is gone ($sf): git -C $rqs worktree prune"
  done < <(sessions_of "$name" "$rq")
done < <(repos)
((problems == before)) && ok repos.all "product repos checked"

section "Kit and roles"
kv="$(cat "$K/version" 2>/dev/null || echo none)"
ok kit.version "cabinet $kv"
# A newer Cabinet on the registry (the release notice; platform.sh, update_latest): a note, never a problem.
if latest="$(update_latest "$WS")" && [[ -n "$latest" ]]; then
  # The installed kit: the pinned one, else the cabinet command on PATH, else this workspace's own.
  pin="$(pin_dir "$WS")"; kit=""
  [[ -z "$pin" ]] || kit="$(sed -n 's/^  "version": "\(.*\)",$/\1/p' "$pin/node_modules/@tarekraafat/cabinet/package.json" 2>/dev/null)"
  [[ -n "$kit" ]] || { c="$(command -v cabinet 2>/dev/null)" && kit="$(sed -n 's/^  "version": "\(.*\)",$/\1/p' "$(dirname "$(readlink -f "$c" 2>/dev/null || echo "$c")")/../package.json" 2>/dev/null)"; } || true
  r="$(update_cmd "$WS" "$latest" "${kit:-$kv}")"; where="${r%%$'\t'*}" how="${r#*$'\t'}"; [[ -n "$r" ]] || how=""
  inw=""; [[ -z "$where" || "$where" == "$WS" ]] || inw=" (in $where)"
  [[ -z "$how" ]] || note kit.newer "cabinet $latest is out; this workspace runs $kv. Run$inw: $how"
fi
# The check a scheduled run makes first (lib.js kit-check): against this machine's record of the kit files, or the
# manifest while there is none, which a commit can change, so scheduled runs are then refused.
st=0 list="$(node "$LIBJS" kit-record "$LOGROOT" "$WS" 2>/dev/null || true)" norec=""
if [[ ! -s "$list" ]]; then
  list="$K/manifest"
  for pl in "$SCHED_DIR"/ai.cabinet.*"$SCHED_EXT"; do [[ -f "$pl" ]] && mine "$pl" && norec=1 && break; done
fi
edited="$(node "$LIBJS" kit-check "$list" "$WS" 2>/dev/null)" || st=$?
((st < 2)) || edited="(could not read them)"
[[ -f "$LIBJS" ]] || edited="bin/lib.js (missing)"   # the hashing lives in lib.js, so its own absence is named here
# Files that fit the workspace's own list and not the record: a teammate's update, which this machine's update takes
# without a question; or a commit that changed both, so it says to look first.
if [[ -n "$edited" && "$list" != "$K/manifest" ]] && node "$LIBJS" kit-check "$K/manifest" "$WS" >/dev/null 2>&1; then
  bad kit.unedited "kit files are not the ones recorded on this machine, so scheduled runs are refused (after a teammate's cabinet update, run cabinet update here too; if there was none, look at the change first): $edited"
elif [[ -n "$edited" ]]; then bad kit.unedited "kit files edited here (an update will refuse them; move the change to a project file or into the kit): $edited"; fi
[[ -z "$norec" ]] || bad kit.unedited "no record of the kit files on this machine, so scheduled runs are refused (run cabinet update)"
[[ -n "$edited$norec" ]] || ok kit.unedited "kit files unedited"
[[ -L "$WS/CLAUDE.md" ]] && ok kit.claude-link "CLAUDE.md links to AGENTS.md" || bad kit.claude-link "workspace CLAUDE.md link missing (run bin/bootstrap.sh)"
[[ -f "$WS/HANDOFFS.md" ]] && ok kit.handoffs-file "HANDOFFS.md present" || bad kit.handoffs-file "HANDOFFS.md missing"
# A role the owner added (cabinet role add) works only once an agent has drafted it. A whole role
# of the project's own with a kit role's name is used instead of the kit's: say so. A drafted one
# follows the workflow its job touches (.cabinet/rules/seats.md, "Drafting a role"): text checks for the gaps a
# role written before the workflow has, not a judgment of the role.
behind="" clash=""
for f in "$WS"/roles/*.md; do
  [[ -f "$f" ]] && head -1 "$f" | grep -qx -- '---' || continue
  r="$(basename "$f" .md)"
  grep -q '^description: TBD' "$f" && { note roles.drafted "the $r role is not drafted yet (cabinet role draft $r, or ask your agent to draft the $r role)"; continue; }
  [[ -f "$K/roles/$r.md" ]] && note roles.shadows "roles/$r.md is a whole role and the kit also has a $r role: yours is used, not the kit's (rename yours, or remove its frontmatter to add notes to the kit's role)"
  why=""
  grep -q 'CABINET\.md' "$f" || why+=", never sends it to CABINET.md"
  grep -qwE 'PASS|BLOCK|CHANGES' "$f" && ! grep -q 'handoff.sh record' "$f" && why+=", gives verdicts without bin/handoff.sh record"
  grep -qi 'disagree' "$f" || why+=", says nothing of settling a disagreement with a neighbouring role"
  if builds_repos "$r"; then
    grep -qi 'plan' "$f" || why+=", owns a repo but writes no plan"
    grep -qi 'evidence' "$f" || why+=", owns a repo but attaches no evidence"
  fi
  [[ -z "$why" ]] || behind="${behind:+$behind; }$r (${why#, })"
  # What it may write, against the team table: an area another role owns is not its to write.
  while IFS= read -r p; do
    case "$p" in HANDOFFS.md|specs/evidence|specs/evidence/*) continue ;; esac
    o="$(owner_of "$p")"
    [[ -z "$o" || "$o" == "$r" ]] || clash="${clash:+$clash; }$r may write $p, which the team table gives to $o"
  done < <(awk '/^## / {w = ($0 ~ /^## What you may write/); next} w' "$f" | grep -o '`[^`[:space:]]*`' | tr -d '`' | sort -u)
done
[[ -z "${clash:-}" ]] && ok roles.writes "every project role writes only what the team table gives it" \
  || note roles.writes "project roles that may write another role's area: $clash (narrow the role's \"What you may write\", or change the team table)"
[[ -z "$behind" ]] && ok roles.workflow "every drafted project role follows the workflow its job touches" \
  || note roles.workflow "project roles behind the workflow: $behind (redraft each: cabinet role draft <role>, which keeps what you confirmed)"
while IFS= read -r w; do w="$(shown "$w")"; bad roles.name "$w is not a role name (lowercase letters, digits and -), skipped: fix CABINET_ROLES in cabinet.env, or the team table in AGENTS.md"; done < <(bad_roles)
out="$("$WS/bin/role.sh" build --check 2>&1)" && ok kit.roles "roles built: $(team_roles)" || bad kit.roles "$out (run bin/role.sh build)"

section "Push guardrails"
hooks="$(git config --global core.hooksPath || true)"
# One result. Only the kit's copy (byte for byte, executable) is vouched for: the doctor reads a hook, never runs it.
# The kit's gate asks only in Cabinet's repos; without its helper it asks in every repo.
gate_kit=0
if [[ -z "$hooks" || ! -e "$hooks/pre-push" ]]; then bad guardrails.push-gate "git push gate not installed (run bin/bootstrap.sh)"
elif [[ ! -x "$hooks/pre-push" ]]; then bad guardrails.push-gate "the push gate at $hooks/pre-push is not executable, so git does not run it (run bin/bootstrap.sh)"
elif ! cmp -s "$K/guardrails/pre-push" "$hooks/pre-push"; then
  bad guardrails.push-gate "$hooks/pre-push is not the kit's push gate, so the doctor cannot check that it asks before a push (to use the kit's: move that hook into each repo's own .git/hooks, where the kit's gate runs it, remove it from $hooks, then run cabinet bootstrap)"
elif ! cmp -s "$K/guardrails/cabinet-push-gate.js" "$hooks/cabinet-push-gate.js"; then gate_kit=1
  note guardrails.push-gate "the kit's push gate at $hooks is without its helper cabinet-push-gate.js, so it asks before every push in every repo, not only Cabinet's (run cabinet bootstrap)"
else gate_kit=1; ok guardrails.push-gate "the kit's push gate at $hooks, which asks in Cabinet's repos"; fi
# A claim whose workspace is gone makes the gate ask in every repo: it cannot read that workspace's repos (cabinet-push-gate.js).
for claim in "$LOGROOT"/*/workspace; do
  [[ -f "$claim" ]] || continue
  cw="$(head -1 "$claim" 2>/dev/null)"; cs="$(basename "$(dirname "$claim")")"
  [[ -d "$cw" ]] && continue
  stop="$(sched_stop_cmd "ai.cabinet.$cs.<job>")"
  note guardrails.stale-claim "the slug '$cs' is still held by a workspace at $cw, which no longer exists, so the push gate asks in every repo. To free it: for each of its schedules, $stop; then delete $LOGROOT_SHOWN/$cs/workspace"
done
# The gate knows this workspace only from a claim naming it (bootstrap writes it; cabinet-push-gate.js reads it).
cw="$(head -1 "$LOGDIR/workspace" 2>/dev/null || true)"
cl="$LOGROOT_SHOWN/$CABINET_SLUG"
if [[ -n "$cw" && -d "$cw" && "$(cd "$cw" && pwd -P)" == "$WS" ]]; then
  if ((gate_kit)); then ok guardrails.claim "this workspace holds its claim in $cl, so the push gate asks in its repos"
  else ok guardrails.claim "this workspace holds its claim in $cl, which only the kit's push gate reads (see guardrails.push-gate)"; fi
elif [[ -n "$cw" && -d "$cw" ]] && grep -qxF "$WS" "$LOGDIR/shared" 2>/dev/null; then
  bad guardrails.claim "the slug '$CABINET_SLUG' is held by the workspace at $cw: the push gate still asks in this workspace's repos, but its schedules and log folder are that workspace's (give this one its own slug: cabinet config --slug <name>)"
elif [[ -n "$cw" && -d "$cw" ]]; then
  bad guardrails.claim "the slug '$CABINET_SLUG' is held by the workspace at $cw and no claim in $cl names this one, so the push gate does not ask in its repos (run bin/bootstrap.sh, then give this one its own slug: cabinet config --slug <name>)"
else bad guardrails.claim "no claim in $cl names this workspace, so the push gate does not ask in its repos (run bin/bootstrap.sh)"; fi
# Every name bootstrap gives the stub (PASSTHROUGH_HOOKS in lib.sh) must hold the kit's stub, executable.
pt=""
for h in $PASSTHROUGH_HOOKS; do
  [[ -n "$hooks" && -x "$hooks/$h" ]] && cmp -s "$K/guardrails/hook-passthrough" "$hooks/$h" || pt+="${pt:+, }$h"
done
[[ -z "$pt" ]] && ok guardrails.hook-passthrough "repos' own hooks still run (the kit's pass-through stubs in $hooks)" \
  || note guardrails.hook-passthrough "repos' own git hooks may not run under the global hooks path: in ${hooks:-the global hooks folder}, $pt are missing or not the kit's pass-through stub (run bin/bootstrap.sh; a hook of your own there must run the repo's own hook itself)"
# The hooks folder git really uses in each of Cabinet's folders (every scope: system, global, local, worktree,
# included files), against the global one. Folders that are not Cabinet's are never read.
gh_path="$(git config --global --type=path core.hooksPath 2>/dev/null || true)"
while IFS= read -r d; do
  [[ -e "$d/.git" ]] || continue
  lh="$(git -C "$d" config --show-origin --type=path --get core.hooksPath 2>/dev/null || true)"
  [[ -z "$lh" || "${lh#*$'\t'}" == "$gh_path" ]] && continue
  lf="${lh%%$'\t'*}"; lf="${lf#file:}"; lh="${lh#*$'\t'}"
  bad guardrails.repo-hookspath "$d uses core.hooksPath $lh, set in $lf, so the push gate does not run there: unset it (git -C $d config --file $lf --unset core.hooksPath), or add a pre-push in $lh that runs the global push gate${gh_path:+ ($gh_path/pre-push)}"
done < <({ data_dirs; while IFS=$'\t' read -r name url files link path; do sessions_of "$name" "$(repo_dir "$path")" | cut -f2; done < <(repos 2>/dev/null); } | awk '!seen[$0]++')
# Unattended runs never rewrite: the kit's prepare-commit-msg refuses an amend in a Cabinet run, its pre-rebase a rebase.
rr=""
for h in prepare-commit-msg:amend pre-rebase:rebase; do
  [[ -n "$hooks" && -f "$hooks/${h%%:*}" && ! -L "$hooks/${h%%:*}" ]] && cmp -s "$K/guardrails/${h%%:*}" "$hooks/${h%%:*}" || rr+="${rr:+, }${h%%:*} (${h#*:})"
done
[[ -z "$rr" ]] && ok guardrails.run-refusal "Cabinet runs are refused an amend or a rebase (the kit's hooks in $hooks)" \
  || note guardrails.run-refusal "the run refusal is not installed: $rr in ${hooks:-the global hooks folder} is missing or not the kit's, so a Cabinet run is not refused that (run bin/bootstrap.sh; it leaves a hook of your own as it is: move yours into each repo's own .git/hooks first)"

# Every deny rule the kit ships must be live; extra live rules are fine. Read with json -s <live> <kit's>.
deny_missing='((a, b) => list(b).filter((x) => !list(a).includes(x)).length)(obj(obj($[0]).permissions).deny, obj(obj($[1]).permissions).deny)'
missing="$(json -s "$deny_missing" ~/.claude/settings.json "$K/guardrails/claude-permissions.json" 2>/dev/null || echo all)"
# The MCP, file-tool and read denies (claude-tools.json) count too; the per-repo .git/config ones are this machine's.
m2="$(json -s "$deny_missing" ~/.claude/settings.json "$K/guardrails/claude-tools.json" 2>/dev/null || echo all)"
[[ "$missing" == all || "$m2" == all ]] && missing=all || missing=$((missing + m2))
# The MCP gate's hook: the entry bootstrap writes (hook-merge in lib.js), and the gate it runs, the kit's byte for byte.
mcp_gate=0
node "$LIBJS" hook-merge claude ~/.claude/settings.json "$MCP_MATCHER" "$MCP_GATE" --check 2>/dev/null && cmp -s "$K/guardrails/cabinet-mcp-gate.js" "$MCP_GATE" && mcp_gate=1
if [[ "$missing" != 0 ]]; then bad guardrails.claude "Claude Code is missing $missing deny rule(s) (run bin/bootstrap.sh)"
elif ((mcp_gate == 0)); then bad guardrails.claude "Claude Code has no working MCP gate hook in ~/.claude/settings.json (run bin/bootstrap.sh)"
else ok guardrails.claude "Claude Code denies push and publish"; fi
# Codex, agy and Gemini CLI: every kit rule, counted in the file (an older copy lacks the newer ones); Codex is also asked itself.
if [[ -e ~/.codex/rules/default.rules ]] || command -v codex >/dev/null; then
  missing="$(node "$LIBJS" rules-missing codex ~/.codex/rules/default.rules "$K/guardrails/codex-default.rules" 2>/dev/null || echo all)"
  if [[ "$missing" != 0 ]]; then bad guardrails.codex "Codex is missing $missing kit rule(s) in ~/.codex/rules/default.rules (run cabinet bootstrap)"
  elif command -v codex >/dev/null && [[ "$(codex execpolicy check --rules ~/.codex/rules/default.rules git push origin main 2>/dev/null | json -r '$.decision')" != "forbidden" ]]; then
    bad guardrails.codex "Codex push rule missing (run bin/bootstrap.sh)"
  else ok guardrails.codex "Codex holds the kit's rules and forbids git push"; fi
fi
# Codex's top-level approval_policy in ~/.codex/config.toml, read by toml-top (lib.js), the reader bootstrap uses.
# Only "on-request" passes; a setting that may stand in for it (CODEX_HOME elsewhere, a profile selected) fails as
# not checked. Values from the file are printed through term_text with the rest of the report.
if [[ -d ~/.codex ]] || command -v codex >/dev/null; then
  cfg="$HOME/.codex/config.toml"
  if [[ -n "${CODEX_HOME:-}" ]] && ! [[ "$CODEX_HOME" -ef "$HOME/.codex" ]]; then
    bad guardrails.codex-approval "CODEX_HOME is $CODEX_HOME, so Codex reads its settings there, not $cfg: the doctor did not check them (unset CODEX_HOME, then run cabinet bootstrap)"
  elif [[ ! -e "$cfg" && ! -L "$cfg" ]]; then bad guardrails.codex-approval "there is no $cfg, so Codex's approval_policy is not set (run cabinet bootstrap)"
  else
    ans="$(node "$LIBJS" toml-top "$cfg" 2>/dev/null)" || ans=unreadable
    top="${ans%%$'\n'*}" prof=""
    if [[ "$ans" == *$'\n'profile$'\t'* ]]; then prof="${ans#*$'\n'profile$'\t'}"; prof="${prof%%$'\n'*}"; fi
    val="${top#*$'\t'}"
    case "$top" in
      unset) bad guardrails.codex-approval "$cfg sets no top-level approval_policy (run cabinet bootstrap)" ;;
      other$'\t'*) bad guardrails.codex-approval "$cfg sets approval_policy = $val, not \"on-request\" (bootstrap leaves a value of yours as it is: change it by hand)" ;;
      on-request)
        if [[ -n "$prof" ]]; then
          bad guardrails.codex-approval "$cfg selects the profile $prof, whose approval_policy Codex before 0.134.0 uses in place of the top-level one: the doctor did not check it (remove that line; Codex 0.134.0 and later ignore it)"
        else ok guardrails.codex-approval "$cfg sets approval_policy = \"on-request\", so Codex asks before commands outside its sandbox (a trusted project's .codex/config.toml, a --profile file or a flag can set another for the runs it applies to)"; fi ;;
      *) bad guardrails.codex-approval "$cfg could not be read safely, so its approval_policy was not checked (add approval_policy = \"on-request\" above its first [table] by hand)" ;;
    esac
  fi
fi
if [[ -e ~/.gemini/antigravity-cli/settings.json ]] || command -v agy >/dev/null; then
  # The rules as bootstrap writes them for this machine (agy_rules in lib.sh): HOME, the placed hooks and each repo's
  # .git/config written out, so a machine bootstrap set up is ok and one set up by 0.8.5 is told to run it.
  ag_snip="$(mktemp)"
  if agy_rules "$K/guardrails" > "$ag_snip" 2>/dev/null; then
    missing="$(json -s "$deny_missing" ~/.gemini/antigravity-cli/settings.json "$ag_snip" 2>/dev/null || echo all)"
  else missing=all; fi
  rm -f "$ag_snip"
  [[ "$missing" == 0 ]] && ok guardrails.agy "agy denies push and publish" || bad guardrails.agy "agy is missing $missing deny rule(s) in ~/.gemini/antigravity-cli/settings.json (run cabinet bootstrap)"
fi
if [[ -e ~/.gemini/policies/owner-control.toml ]] || command -v gemini >/dev/null; then
  missing="$(node "$LIBJS" rules-missing gemini ~/.gemini/policies/owner-control.toml "$K/guardrails/gemini-owner-control.toml" 2>/dev/null || echo all)"
  [[ "$missing" == 0 ]] && ok guardrails.gemini "Gemini CLI policy holds the kit's rules" || bad guardrails.gemini "Gemini CLI is missing $missing kit rule(s) in ~/.gemini/policies/owner-control.toml (run cabinet bootstrap)"
fi
kit_deny="$(json -c '$.permissions.deny' "$K/guardrails/claude-permissions.json")"
if command -v qwen >/dev/null; then
  missing="$(json --argjson d "$kit_deny" '$d.filter((x) => !list(obj(obj($).permissions).deny).includes(x)).length' ~/.qwen/settings.json 2>/dev/null || echo all)"
  [[ "$missing" == 0 ]] && ok guardrails.qwen "Qwen Code denies push and publish" || bad guardrails.qwen "Qwen Code is missing $missing deny rule(s) (run bin/bootstrap.sh)"
fi
if cb="$(cursor_bin)"; then
  # Checked against the file only: the rule format is Cursor's documented one, untested here.
  missing="$(json -s "$deny_missing" ~/.cursor/cli-config.json "$K/guardrails/cursor-permissions.json" 2>/dev/null || echo all)"
  [[ "$missing" == 0 ]] && ok guardrails.cursor "Cursor CLI config holds the deny rules (rule shapes probed live on Cursor CLI 2026.10.16)" || bad guardrails.cursor "Cursor CLI is missing $missing deny rule(s) in ~/.cursor/cli-config.json (run bin/bootstrap.sh)"
fi
if [[ -d /Applications/Cursor.app || -d "$HOME/Applications/Cursor.app" ]]; then
  note guardrails.cursor-editor "the Cursor editor keeps its agent's command rules in its own settings, which the kit does not set: only the git push gate applies there"
fi
if command -v grok >/dev/null; then
  # Grok takes its rules from ~/.claude/settings.json; ask Grok itself what it loaded.
  gi="$(cd "$WS" && grok inspect --json 2>/dev/null)"
  if json -e --arg f "$HOME/.claude/settings.json" '$.permissions.sources.some((s) => s.startsWith($f))' <<<"$gi" >/dev/null 2>&1 \
     && json -e '$.permissions.skipped.length == 0' <<<"$gi" >/dev/null 2>&1; then
    # Its MCP denies and the gate are claimed only when all of them are there, and no setting turns the hooks off.
    if ((mcp_gate)) && json -e -s '((a, b) => a.disableAllHooks !== true && list(obj(b.permissions).deny).every((r) => !r.startsWith("mcp__") || list(obj(a.permissions).deny).includes(r)))(obj($[0]), obj($[1]))' \
      ~/.claude/settings.json "$K/guardrails/claude-tools.json" >/dev/null 2>&1; then
      ok guardrails.grok "Grok loads the Claude Code rules, and applies their MCP denies and the MCP gate (probed on Grok 1.0.92)"
    else ok guardrails.grok "Grok loads the Claude Code rules"; fi
  else bad guardrails.grok "Grok does not load the rules in ~/.claude/settings.json (check: grok inspect)"; fi
fi
if command -v opencode >/dev/null; then
  # The last matching rule wins: each kit pattern must be the last bash rule that names it or "*".
  # opencode 1.x prints the rules it resolved; opencode 2.x has no such command (its
  # debug commands go through a background service), so there it is a note, not a FIX.
  if rs="$(cd "$WS" && opencode debug agent build 2>/dev/null)" && json -e 'Array.isArray($.permission)' <<<"$rs" >/dev/null 2>&1; then
    # A json step that fails prints nothing, which must be a FIX, never the empty list that means ok.
    if ! open_rules="$(json --argjson d "$kit_deny" -r '((rs) => $d.map((r) => r.replace(/^Bash\((.*)\)$/, "$1"))
      .filter((p) => ((l) => l?.pattern != p || l?.action != "deny")(rs.filter((x) => x.pattern == p || x.pattern == "*").at(-1))).join(", "))
      ($.permission.filter((x) => x.permission == "bash" || x.permission == "*"))' <<<"$rs" 2>/dev/null)"; then
      bad guardrails.opencode "opencode's rules could not be read, so its denies are unchecked: confirm them by hand (run bin/bootstrap.sh; the kit's rules are in ~/.config/opencode/opencode.json)"
    elif [[ -z "$open_rules" ]]; then ok guardrails.opencode "opencode denies push and publish"
    else bad guardrails.opencode "opencode does not deny: $open_rules (run bin/bootstrap.sh; a rule in opencode.jsonc comes last and wins)"; fi
  else
    # Its version leads the note only when the version check works and prints one.
    ov="$(opencode --version 2>/dev/null)" || ov=""; ov="${ov%%$'\n'*}"; ov="${ov#opencode }"
    note guardrails.opencode "${ov:+$ov of }opencode cannot be checked from here: confirm its permission settings by hand (the kit's rules are in ~/.config/opencode/opencode.json)"
  fi
fi
# MCP servers each tool has configured in its own user config files, and whether the kit's runs load them
# (docs/guardrails.md, "Outside the shell"): a note per server and tool, never a FIX; each file read as it is
# now (a tool set up after bootstrap too) and never changed. Names from the files are only printed.
mcp_on=","
run_mcp_ok "$CABINET_RUN_MCP_SERVERS" && approved cabinet.env CABINET_RUN_MCP_SERVERS "$CABINET_RUN_MCP_SERVERS" 2>/dev/null && mcp_on=",$CABINET_RUN_MCP_SERVERS,"
mcp_tools=0
for t in claude qwen gemini codex opencode grok agy; do command -v "$t" >/dev/null && mcp_tools=1; done
cursor_bin >/dev/null && mcp_tools=1
while IFS='|' read -r kind label file; do
  [[ -f "$HOME/$file" ]] || continue
  if ! names="$(node "$LIBJS" mcp-list "$kind" "$HOME/$file" 2>/dev/null)"; then
    note guardrails.mcp "~/$file is unreadable; left as it is (the doctor could not list $label's MCP servers in it)"; continue
  fi
  while IFS= read -r n; do
    [[ -n "$n" ]] || continue
    case "$kind" in
      claude|qwen) if [[ "$mcp_on" == *",$n,"* ]]; then how="the kit's runs load it (approved)"; else how="the kit's runs do not load it"; fi ;;
      gemini) how="the kit's runs do not load it" ;;
      *) how="the kit's runs load every server this tool has configured (no switch)" ;;
    esac
    sn="$(shown "$n")"; note guardrails.mcp "$label: MCP server $sn in ~/$file; $how"
  done <<<"$names"
done <<'EOF'
claude|Claude Code|.claude.json
qwen|Qwen Code|.qwen/settings.json
gemini|Gemini CLI|.gemini/settings.json
codex|Codex|.codex/config.toml
cursor|Cursor|.cursor/mcp.json
EOF
((mcp_tools)) && note guardrails.mcp "account connectors are in no file the doctor can read: one added in a tool's app or account is not listed here, so check each tool's own list (docs/guardrails.md, \"Outside the shell\")"
case "$CABINET_RUNNER" in
  codex|antigravity|grok|opencode|cursor|custom) note guardrails.mcp "$CABINET_RUNNER runs start with every MCP server its config holds (no switch): take any server that can write out of that tool's config, or run with claude or qwen" ;;
esac
# Project settings a clone can bring that loosen a tool's global rules there (docs/guardrails.md, Known limits),
# in the workspace and each repo it lists on this machine only: a note per file, never a FIX.
while IFS= read -r d; do
  [[ -d "$d" ]] || continue
  for f in opencode.json opencode.jsonc .opencode .qwen/settings.json .mcp.json .claude/settings.json .claude/settings.local.json \
           .codex/config.toml .gemini/settings.json .cursor/mcp.json .cursor/cli.json .agents .agent .antigravity; do
    [[ -e "$d/$f" ]] || continue
    case "$f" in
      .qwen/*) t="Qwen Code workspace settings" tool="Qwen Code" ;;
      .opencode) t="an opencode project folder (agents and config)" tool=opencode ;;
      .mcp.json) t="a Claude Code project MCP server list" tool="Claude Code" ;;
      .claude/*) t="Claude Code project settings" tool="Claude Code" ;;
      .codex/*) t="a Codex project config" tool=Codex ;;
      .gemini/*) t="Gemini CLI project settings" tool="Gemini CLI" ;;
      .cursor/mcp.json) t="a Cursor project MCP server list" tool=Cursor ;;
      .cursor/*) t="Cursor CLI project settings" tool=Cursor ;;
      .agents|.agent|.antigravity) t="Antigravity project settings" tool=Antigravity ;;
      *) t="an opencode project config" tool=opencode ;;
    esac
    shown="$(term_text <<<"$d/$f")"
    note guardrails.clone-settings "$shown is $t, which can loosen the kit's rules for $tool there: the doctor checks only the global rules, so read it before you run $tool in that folder"
  done
done < <(data_dirs)
# Agent tools cabinet installs no guardrails for: only the git push gate covers them.
for t in aider goose amp crush; do
  command -v "$t" >/dev/null && note guardrails.unguarded-tool "$t is installed and cabinet has no guardrails for it: only the git push gate above applies"
done
# The runner must be found with the PATH scheduled jobs really get: the one written
# into an installed schedule when there is one, else the one bootstrap would write.
c="$(runner_prog)"
jp=""
for pl in "$SCHED_DIR/$LABEL".*"$SCHED_EXT"; do
  [[ -f "$pl" ]] && mine "$pl" && [[ "$pl" != *".backup$SCHED_EXT" ]] || continue
  jp="$(sched_get "$pl" path || true)"; [[ -n "$jp" ]] && break
done
[[ -n "$jp" ]] || jp="$(job_path)"
rp="$(env -i HOME="$HOME" PATH="$jp" /bin/sh -c 'command -v "$0"' "$c" 2>/dev/null || true)"
if [[ -z "$c" || -z "$rp" ]]; then bad runner.found "scheduled jobs cannot find the runner '${c:-none}' (install it, or fix CABINET_RUNNER / CABINET_RUNNER_CMD, then run bin/bootstrap.sh)"
elif head -1 "$rp" 2>/dev/null | grep -q 'node' && ! env -i PATH="$jp" /bin/sh -c 'command -v node' >/dev/null; then
  bad runner.node "scheduled jobs find $c but not node, which it needs (run bin/bootstrap.sh after installing node)"
else ok runner.found "scheduled jobs run with $c ($rp)"; fi
# The workspace scripts run JavaScript (bin/lib.js) with node, in scheduled jobs too.
if env -i PATH="$jp" /bin/sh -c 'command -v node' >/dev/null; then ok schedules.node "scheduled jobs find node"
else bad schedules.node "scheduled jobs cannot find node, which the workspace scripts need (install Node.js, then run bin/bootstrap.sh)"; fi
if [[ "$CABINET_RUNNER" == custom ]] && ! has "claude codex gemini qwen grok opencode agy cursor-agent agent" "$c"; then
  note runner.custom-unguarded "the custom runner '$c' has no cabinet guardrails: only the git push gate covers its scheduled runs"
fi
# Models (cabinet config --model, MODEL in a job): a name first; then, for a tool that lists its models
# without a run, that the name is in its list. No run starts, and no list command gets the model.
# The light model (cabinet config --model-light) is checked the same way, under its own IDs.
mods=() mfrom=() mid=() good=() gfrom=() gid=()
[[ -z "$CABINET_MODEL" ]] || { mods+=("$CABINET_MODEL"); mfrom+=(cabinet.env); mid+=(model); }
[[ -z "$CABINET_MODEL_LIGHT" ]] || { mods+=("$CABINET_MODEL_LIGHT"); mfrom+=(cabinet.env); mid+=(model-light); }
for jf in "$WS"/jobs/*.job; do
  [[ -f "$jf" ]] || continue
  m="$(job_get "$(basename "$jf" .job)" MODEL)"
  [[ -z "$m" ]] || { mods+=("$m"); mfrom+=("jobs/${jf##*/}"); mid+=(model); }
done
for ((i = 0; i < ${#mods[@]}; i++)); do
  if model_ok "${mods[$i]}"; then good+=("${mods[$i]}"); gfrom+=("${mfrom[$i]}"); gid+=("${mid[$i]}")
  elif [[ "${mid[$i]}" == model ]]; then bad model.name "the model '${mods[$i]}' in ${mfrom[$i]} is not a model name (letters, digits and . _ : / @ -, up to 100, not starting with -), so no run starts with it: fix it, or cabinet config --model off"
  else bad model-light.name "the light model '${mods[$i]}' in ${mfrom[$i]} is not a model name (letters, digits and . _ : / @ -, up to 100, not starting with -), so no run starts with it: fix it, or cabinet config --model-light off"; fi
done
if ((${#good[@]})); then
  # mx <ok|bad|note> <message>: a result under model.exists, or model-light.exists for the light model ($id).
  mx() { if [[ "$id" == model ]]; then "$1" model.exists "$2"; else "$1" model-light.exists "$2"; fi; }
  if [[ "$CABINET_RUNNER" == custom ]]; then
    for id in model model-light; do has "${gid[*]}" "$id" && mx note "not checked: the custom runner cannot list its models without a run (${good[*]})"; done
  else
    i=0
    while IFS=$'\t' read -r st m how; do
      f="${gfrom[$i]}" id="${gid[$i]}"; i=$((i + 1))
      case "$st" in
        ok) mx ok "$m ($f) is one of $CABINET_RUNNER's models" ;;
        missing) fx="MODEL in $f"; [[ "$f" != cabinet.env ]] || fx="cabinet config --$id <name>|off"
          mx bad "$m in $f is not in $CABINET_RUNNER's model list ($how): fix the name ($fx)" ;;
        unlisted) mx note "not checked: $CABINET_RUNNER cannot list its models without a run ($m in $f)" ;;
        *) mx note "not checked: $CABINET_RUNNER's model list could not be read ($how), for $m in $f" ;;
      esac
    done < <(node "$LIBJS" model-check "$LOGROOT" "$CABINET_RUNNER" "${good[@]}")
  fi
fi
# A role in CABINET_LIGHT_ROLES that is not on the team (removed, or never added) changes nothing: a note.
if [[ -n "$CABINET_MODEL_LIGHT" ]]; then
  gone="" kept=""
  set -f   # the list as words, never file names
  for r in $CABINET_LIGHT_ROLES; do if has "$(team_roles)" "$r"; then kept+="${kept:+ }$r"; else gone+="${gone:+ }$r"; fi; done
  set +f
  if [[ -n "$gone" ]]; then note model-light.roles "CABINET_LIGHT_ROLES names $gone, not on the team, so it changes nothing: to drop it, cabinet config --light-roles \"$kept\""
  else ok model-light.roles "the light model runs for: ${CABINET_LIGHT_ROLES:-no role}"; fi
fi
# Tiers (cabinet config --tier): each set tier's model and effort are names, its model is in the tool's list
# as --model's is (one ok line for all), and an effort reaches a runner only when it takes one (EFFORT_RUNNERS).
tm=() tk=()
for t in $TIERS; do
  k="CABINET_TIER_$(printf '%s' "$t" | tr '[:lower:]' '[:upper:]')"; v="${!k}"
  [[ -n "$v" ]] || continue
  m="${v%% *}" e=""; [[ "$v" != *" "* ]] || e="${v#* }"
  if [[ ! "$v" =~ ^[^\ ]+(\ [^\ ]+)?$ ]] || ! model_ok "$m" || { [[ -n "$e" ]] && ! model_ok "$e"; }; then
    v="$(shown "$v")"
    bad tier.exists "$k \"$v\" in cabinet.env is not \"<model>[ <effort>]\" (each letters, digits and . _ : / @ -, not starting with -), so no run starts with it: cabinet config --tier $t \"<model>[ <effort>]\", or cabinet config --tier $t off"
    continue
  fi
  tm+=("$m"); tk+=("$k")
  [[ -z "$e" ]] || has "$EFFORT_RUNNERS" "$CABINET_RUNNER" || note tier.effort "$CABINET_RUNNER has no effort setting: the effort in $t is not used"
done
if ((${#tm[@]})); then
  if [[ "$CABINET_RUNNER" == custom ]]; then note tier.exists "not checked: the custom runner cannot list its models without a run (${tm[*]})"
  else
    i=0 allin=1
    while IFS=$'\t' read -r st m how; do
      k="${tk[$i]}"; i=$((i + 1))
      case "$st" in
        ok) ;;
        missing) allin=0; bad tier.exists "$m ($k in cabinet.env) is not in $CABINET_RUNNER's model list ($how): fix the name (cabinet config --tier <tier> \"<model>[ <effort>]\")" ;;
        unlisted) allin=0; note tier.exists "not checked: $CABINET_RUNNER cannot list its models without a run ($m, $k)" ;;
        *) allin=0; note tier.exists "not checked: $CABINET_RUNNER's model list could not be read ($how), for $m ($k)" ;;
      esac
    done < <(node "$LIBJS" model-check "$LOGROOT" "$CABINET_RUNNER" "${tm[@]}")
    ((allin == 0)) || ok tier.exists "every tier's model is one of $CABINET_RUNNER's models"
  fi
fi

section "Credit roles"
# Read as written (lib.sh, credit_value): only an exact on or off is a setting.
cv="$(credit_value)"
if credit_project_wins && [[ "$(local_get CABINET_CREDIT_ROLES)" == on ]]; then
  pv="not set"; credit_answered && pv="$cv"
  note credit.setting "credit roles: off, because the project's setting is $pv: this machine says on, which counts only while the project's setting is on (cabinet config --credit-roles on)"
elif credit_answered; then
  case "$cv" in
    on|off) ok credit.setting "credit roles: $cv" ;;
    *) bad credit.setting "CABINET_CREDIT_ROLES is \"$cv\", not off or on, so no commit is credited (cabinet config --credit-roles on, or off)" ;;
  esac
elif credit_shared && ! credit_project_wins; then note credit.setting "this machine has not answered whether its Cabinet runs credit their roles, so they do not yet (cabinet config --this-machine --credit-roles on, or off)"
else note credit.setting "credit roles not set, so no commit is credited until you answer (cabinet config --credit-roles on, or off)"; fi
if [[ -n "${CABINET_CREDIT_EMAIL:-}" ]]; then
  credit_email_ok "$CABINET_CREDIT_EMAIL" && ok credit.email "credit names the GitHub identity of $CABINET_CREDIT_EMAIL" \
    || bad credit.email "CABINET_CREDIT_EMAIL is not a GitHub noreply email with its ID, so no commit is credited (cabinet config --credit-email <email>, or off)"
fi
pcm="$hooks/prepare-commit-msg"
if [[ -n "$hooks" && -f "$pcm" ]] && cmp -s "$K/guardrails/prepare-commit-msg" "$pcm"; then ok credit.hook "credit installed: the credit hook is at $pcm"
elif [[ -z "$hooks" ]]; then note credit.hook "credit not installed: git has no global hooks path (run bin/bootstrap.sh)"
elif [[ "$hooks" != "$HOME/.config/git/hooks" && ! -e "$pcm" ]]; then note credit.hook "credit not installed: the global hooks path is $hooks, which bootstrap leaves as it is, and it holds no credit hook"
elif [[ ! -e "$pcm" && ! -L "$pcm" ]]; then note credit.hook "credit not installed: no prepare-commit-msg in $hooks (run bin/bootstrap.sh)"
elif [[ "$hooks" == "$HOME/.config/git/hooks" && -f "$pcm" && ! -L "$pcm" ]] && hv="$(sed -En '2s/^# cabinet credit hook v(0|[1-9][0-9]*)$/\1/p' "$pcm")" && [[ -n "$hv" && "$hv" -lt "$(sed -n '2s/^# cabinet credit hook v//p' "$K/guardrails/prepare-commit-msg")" ]]; then
  note credit.hook "credit hook out of date: $pcm is an earlier version of the kit's (run bin/bootstrap.sh, which replaces it)"
else note credit.hook "credit not installed: $pcm is not the kit's credit hook, and bootstrap leaves it as it is (to credit roles, move your hook into each repo's own .git/hooks and remove it from $hooks, then run bin/bootstrap.sh)"; fi

section "Skills and plugins"
set -f; sk=(${CABINET_SKILLS:-}) pg=(${CABINET_PLUGINS:-}); set +f   # split, never matched against files
for s in ${sk[@]+"${sk[@]}"}; do [[ -e ~/.claude/skills/$s ]] || note skills.skill "skill '$s' not installed"; done
for p in ${pg[@]+"${pg[@]}"}; do grep -q "\"$p@" ~/.claude/plugins/installed_plugins.json 2>/dev/null || note skills.plugin "plugin '$p' not installed"; done
ok skills.checked "skills and plugins checked"

section "Operations manual"
# The manual must name every script (the kit's and the project's tools/), job and role, or it has fallen behind.
missing=()
for f in "$WS"/bin/*.sh; do case "$(basename "$f")" in lib.sh|when.sh|platform.sh) continue ;; esac; grep -qF "bin/$(basename "$f")" "$WS/OPERATIONS.md" || missing+=("bin/$(basename "$f")"); done
for f in "$WS"/jobs/*.job; do [[ -f "$f" ]] && job_name_ok "$(basename "$f" .job)" || continue; grep -qF "$(basename "$f" .job)" "$WS/OPERATIONS.md" || missing+=("job $(basename "$f" .job)"); done
for f in "$WS"/tools/*; do [[ -f "$f" && "${f##*/}" != README.md ]] || continue; grep -qF "tools/${f##*/}" "$WS/OPERATIONS.md" || missing+=("tools/${f##*/}"); done
for r in $(team_roles); do grep -qF "$r" "$WS/OPERATIONS.md" || missing+=("role $r"); done
# The manual as a page (bin/manual.sh): untracked, rebuilt after each brief; say when it is behind.
if [[ -f "$WS/OPERATIONS.md" && -x "$WS/bin/manual.sh" ]]; then
  "$WS/bin/manual.sh" build --check >/dev/null 2>&1 && ok manual.page "OPERATIONS.html matches OPERATIONS.md" \
    || note manual.page "OPERATIONS.html is older than OPERATIONS.md, or missing (cabinet manual build; the brief rebuilds it each morning)"
fi
((${#missing[@]})) && bad manual.complete "OPERATIONS.md does not mention: ${missing[*]}" || ok manual.complete "manual names every script, job and role"

section "Guides"
# Agents find guides through the "Guides" table in AGENTS.md: every file needs a row, every row a file.
if [[ -d "$WS/guides" ]]; then
  gbefore=$problems
  # Only the "## Guides" section counts: a path mentioned elsewhere is not a listing.
  gtable="$(awk '/^## / {on = ($0 == "## Guides")} on' "$WS/AGENTS.md" 2>/dev/null)"
  while IFS= read -r g; do
    grep -qF "\`guides/$g\`" <<<"$gtable" || bad guides.listed "guides/$g has no row in the Guides table of AGENTS.md, so agents never read it"
  done < <(cd "$WS/guides" && find . -type f ! -name README.md ! -name .DS_Store | sed 's#^\./##' | sort)
  while IFS= read -r g; do
    [[ -e "$WS/$g" ]] || bad guides.exists "AGENTS.md lists $g, which does not exist"
  done < <(grep -o '`guides/[^`[:space:]|<>]\{1,\}`' <<<"$gtable" | tr -d '`' | sort -u)
  ((problems == gbefore)) && ok guides.listed "every guide is listed in AGENTS.md"
fi

section "Handoff IDs"
# Each entry ID is used once. A known duplicate carries "Note: duplicate ID; cite as ...b" and is skipped.
hfiles=("$WS/HANDOFFS.md"); for f in "$WS"/handoffs/archive-*.md; do [[ -f "$f" ]] && hfiles+=("$f"); done
dups="$(awk '/^### H-/ {n++; id[n]=$2} /^- Note: duplicate ID/ {skip[n]=1}
  END {for (i=1;i<=n;i++) if (!skip[i]) c[id[i]]++; for (k in c) if (c[k]>1) print k}' "${hfiles[@]}" | sed 's/:$//' | sort | tr '\n' ' ')"
[[ -z "$dups" ]] && ok handoffs.unique-ids "every handoff ID is unique" || bad handoffs.unique-ids "these handoff IDs are used more than once: $dups(file the next free number)"
# Entries as the handoff reader sees them (handoff-rows): where each starts and ends, and its status word.
hrows="$(node "$LIBJS" handoff-rows "$WS/HANDOFFS.md" 2>/dev/null)" || hrows="[]"
# A status word the kit does not know makes the runner stop and keeps the entry out of the archive.
hstatus="$(json -r '$.filter((e) => e.section == "open" && !e.known).map((e) => e.id + " (" + e.status_said + ")").join("; ")' <<<"$hrows" 2>/dev/null | term_text || true)"
[[ -z "$hstatus" ]] && ok handoffs.status "every open handoff's status word is open, acknowledged, done or rejected" \
  || bad handoffs.status "handoffs with a status word the kit does not know: $hstatus (rewrite each status line as one of open, acknowledged, done or rejected)"
# HANDOFFS.md's size, a note only (never bad): over the limit, fixed in the kit, it says what makes the
# file large. From the reader's rows: closed is a known done or rejected (what archive moves), open is
# every other entry, unknown words too; the three addressees holding the most open ones (Owner counted
# as owner), by count, then name. Closed entries are committed when git shows HANDOFFS.md unchanged, as
# archive asks; with no git, they are not.
HSIZE_LIMIT=100000
if [[ -f "$WS/HANDOFFS.md" ]]; then
  hsize="$(wc -c < "$WS/HANDOFFS.md" | tr -d ' ')"
  if ((hsize <= HSIZE_LIMIT)); then ok handoffs.size "HANDOFFS.md is $hsize bytes, within $HSIZE_LIMIT"
  else
    hcount="$(json -r '(() => { const o = $.filter((e) => !statusClosed(e.status)), n = {};
      o.forEach((e) => { const t = ownerCase(e.to.trim()); n[t] = (n[t] || 0) + 1; });
      const top = Object.keys(n).sort((a, b) => n[b] - n[a] || (a < b ? -1 : a > b ? 1 : 0)).slice(0, 3).map((k) => k + " (" + n[k] + ")").join(", ");
      return ($.length - o.length) + "\n" + (o.length ? o.length + " open, most to " + top + " (each closes the entries whose work is finished or recorded elsewhere, with the reason)" : ""); })()' <<<"$hrows" 2>/dev/null || true)"
    hclosed="$(sed -n 1p <<<"$hcount")" hopen="$(sed -n 2p <<<"$hcount")" hparts=""
    if ((${hclosed:-0} > 0)); then
      hgit="$(git -C "$WS" status --porcelain -- HANDOFFS.md 2>/dev/null)" && [[ -z "$hgit" ]] \
        && hparts="$hclosed closed entries (run bin/handoff.sh archive)" || hparts="$hclosed closed entries (commit HANDOFFS.md, then archive)"
    fi
    [[ -n "$hopen" ]] && hparts="${hparts:+$hparts; }$hopen"
    note handoffs.size "HANDOFFS.md is $hsize bytes, over $HSIZE_LIMIT${hparts:+: $hparts}"
  fi
fi
# Each open entry's own text, so the checks below never read past its end (a "## " section after it).
htext="$(json -r --each '$.filter((e) => e.section == "open").map((e) => e.text)' <<<"$hrows" 2>/dev/null || true)"
# Verdicts in the one format (.cabinet/rules/reviews.md), each with its note; a qa PASS needs evidence.
# Open entries only: the archives are history, written before the format. The note's path is
# checked by the shell only after the pattern limits it to safe characters.
vcheck="$(cd "$WS" && awk '
  function end() { if (id != "" && pass && !ev) nev = nev " " id; id = ""; pass = 0; ev = 0 }
  /^### H-/ { end(); id = $2; sub(/:$/, "", id); next }
  id == "" { next }
  /^- Evidence:.*(\]\(|<https?:)/ { ev = 1 }
  /^- Verdict:/ {
    if ($0 !~ /^- Verdict: [a-z0-9-]+ (PASS|BLOCK|CHANGES) [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] ([0-9a-f]+(,[0-9a-f]+)*|none) specs\/[A-Za-z0-9._\/-]+\.md$/ \
        || (system("test -f \"" $NF "\"") != 0)) bad = bad " " id
    else if ($3 == "qa" && $4 == "PASS") pass = 1
  }
  END { end(); print substr(bad, 2) "|" substr(nev, 2) }
' <<<"$htext" 2>/dev/null)"
vbad="${vcheck%%|*}" vnev="${vcheck#*|}"
[[ -z "$vbad" ]] && ok handoffs.verdicts "every verdict is in the verdict format, with its note" \
  || bad handoffs.verdicts "verdicts not in the format, or naming a note that does not exist: $vbad (rewrite each as - Verdict: <role> <verdict> <YYYY-MM-DD> <commits> <note under specs/>, and commit its note)"
# A verdict written in prose (a status line saying "qa PASS") is never read as one: say where.
open_handoffs="$("$WS/bin/handoff.sh" list --json 2>/dev/null)"   # read once: "Team" below needs it too
unread="$(json -r '$.filter((h) => (h.unread_verdicts ?? []).length > 0).map((h) => h.id).join(" ")' <<<"$open_handoffs" 2>/dev/null || true)"
[[ -z "$unread" ]] && ok handoffs.unread-verdicts "no verdict is written outside a Verdict line" \
  || note handoffs.unread-verdicts "PASS, BLOCK or CHANGES written outside a Verdict line, so not counted: $unread (the reviewer records it with bin/handoff.sh record)"
# Who added each verdict line, from git blame: bin/handoff.sh record and bin/spec.sh record commit theirs with
# a summary of their own. A note, never a FIX: a summary can be copied, so this finds mistakes, not forgeries.
vo="$(node "$LIBJS" verdict-origin "$WS" 2>/dev/null)" || vo=nohistory
if [[ "$vo" == nohistory ]]; then note handoffs.verdict-origin "who wrote each verdict line cannot be checked: the workspace has no git history to read"
elif [[ -z "$vo" ]]; then ok handoffs.verdict-origin "every verdict line was written by bin/handoff.sh record or bin/spec.sh record"
else vlist="$(awk -F'\t' '{printf "%s%s (%s)", (NR > 1 ? ", " : ""), $2, $3}' <<<"$vo" | term_text)"
  note handoffs.verdict-origin "not written by record: $vlist (a reviewer records a verdict with bin/handoff.sh record or bin/spec.sh record; a commit summary can be copied, so this finds mistakes, not forgeries)"; fi
# A small task that passed stays small: its commits in one repo, touching no path AGENTS.md guards.
notsmall=""
while IFS=$'\t' read -r sid scommits; do
  [[ -n "$scommits" ]] || continue
  why="$(small_problems "$scommits")"; [[ -z "$why" ]] || notsmall="${notsmall:+$notsmall; }$sid ($why)"
done < <(cd "$WS" && awk '
  function end() { if (id != "" && small && c != "") print id "\t" substr(c, 2); id = ""; small = 0; c = "" }
  /^### H-/ { end(); id = $2; sub(/:$/, "", id); next }
  id != "" && /^- Size: small *$/ { small = 1 }
  id != "" && /^- Verdict: [a-z0-9-]+ PASS [0-9-]+ [0-9a-f]+(,[0-9a-f]+)* / { c = c "," $6 }   # hex only: it reaches git
  END { end() }
' <<<"$htext" 2>/dev/null)
[[ -z "$notsmall" ]] && ok handoffs.small "every small task that passed stayed small" \
  || bad handoffs.small "handoffs marked small that were not: $notsmall (route the work again from a spec)"
# Work handoff run takes for a role that is not a builder, done with no review entry though its commits change
# a critical area (readiness's unreviewed; HANDOFFS.md only, never the archives). A note: the role hands on.
unrev=""
if [[ -n "$(critical_areas)" ]]; then
  while IFS=$'\t' read -r sid sareas; do
    [[ -n "$sid" ]] || continue
    sareas="$(tr ',' '\n' <<<"$sareas" | while IFS= read -r a; do
      critical_areas | awk -F'\t' -v a="$a" '$1 == a { r = $3; gsub(/ /, ", ", r); print a ": " r; exit }'; done | paste -sd ';' - | sed 's/;/; /g')"
    unrev="${unrev:+$unrev, }$sid ($sareas)"
  done < <(readiness 2>/dev/null | json -r --each 'Object.keys($).filter((i) => !$[i].archived && ($[i].unreviewed ?? []).length).sort(idOrder).map((i) => i + "\t" + $[i].unreviewed.join(","))' 2>/dev/null)
  unrev="$(shown "$unrev")"
fi
[[ -z "$unrev" ]] && ok handoffs.unreviewed "no done work skips the review its critical area asks for" \
  || note handoffs.unreviewed "done with no review, though their commits change a critical area: $unrev (the role that did it hands on with bin/handoff.sh add --to <reviewers> --depends-on <ID>)"
[[ -z "$vnev" ]] && ok handoffs.evidence "every qa PASS has evidence" \
  || bad handoffs.evidence "qa PASS on handoffs with no evidence: $vnev (the builder adds an Evidence line, or qa changes its verdict to BLOCK)"

# With repos, say what is hard to undo, or a small task is checked only for staying in one repo.
if [[ -n "$(repos 2>/dev/null)" ]]; then
  hl="$(awk '/^## / {h = ($0 == "## Hard to undo"); next} h && /^- /' "$WS/AGENTS.md" 2>/dev/null)"
  if grep -q '`' <<<"$hl" || grep -qx -- '- none' <<<"$hl"; then ok agents.hard-to-undo "AGENTS.md says which paths are hard to undo"
  else note agents.hard-to-undo "AGENTS.md lists no paths that are hard to undo, so a small task is checked only for staying in one repo (cabinet config --hard-to-undo \"<repo>/<path> ...\", or off when there are none; cabinet config suggests some)"; fi
fi

section "Critical areas"
# Each area's paths are in a known repo (and there, when it is on this machine), its reviewers on the
# team, and its check a command in tools/ that can run (.cabinet/rules/reviews.md, "Critical areas").
cbad=""
while IFS=$'\t' read -r a p r e c; do
  [[ -n "$a" ]] || continue
  [[ -n "$p" ]] || cbad+="; $a names no paths"
  for x in $p; do
    rn="${x%%/*}"
    if [[ "$rn" == workspace ]]; then [[ -e "$WS/${x#workspace/}" ]] || cbad+="; $a: $x does not exist"
    else d="$(repos 2>/dev/null | awk -F'\t' -v n="$rn" '$1 == n { print $5; exit }')"
      if [[ -z "$d" ]]; then cbad+="; $a: $rn is no repo in repos.tsv"
      elif [[ -d "$(repo_dir "$d")" && ! -e "$(repo_dir "$d")/${x#*/}" && "$x" == */* ]]; then cbad+="; $a: $x does not exist"; fi
    fi
  done
  [[ -n "$r" ]] || cbad+="; $a names no reviewer"
  for x in $r; do has "$(team_roles)" "$x" || cbad+="; $a: $x is not on the team"; done
  if [[ -n "$c" ]]; then
    x="${c%% *}"
    [[ "$c" =~ ^tools/[A-Za-z0-9._/-]+( [A-Za-z0-9._/=:,-]+)*$ && "$c" != *..* && -f "$WS/$x" && -x "$WS/$x" ]] || cbad+="; $a: its check is not a command in tools/ that can run ($c)"
  fi
done < <(critical_areas)
if [[ -z "$(critical_areas)" ]]; then ok areas.declared "no critical areas declared"
elif [[ -z "$cbad" ]]; then ok areas.declared "every critical area names paths, reviewers on the team and a check that can run"
else bad areas.declared "critical areas in AGENTS.md that cannot hold: ${cbad#; } (fix its row)"; fi

section "Specs"
# A spec marked ready or building has what that status needs (bin/spec.sh check).
if [[ -x "$WS/bin/spec.sh" ]]; then
  sc="$("$WS/bin/spec.sh" check --json 2>/dev/null || true)"
  # A released spec (its work in a version tag) is not unfinished work: one note, never in specs.ready.
  notready="$(json -r '$.filter((s) => s.problems.length > 0 && !s.released).map((s) => s.spec + " (" + s.problems.join(", ") + ")").join("; ")' <<<"${sc:-[]}" 2>/dev/null || true)"
  [[ -z "$notready" ]] && ok specs.ready "every spec marked ready or building has what its status needs" \
    || bad specs.ready "specs not ready for their status: $notready (fix each, or set it back to draft; cabinet spec check)"
  x="$(json -r '$.filter((s) => s.released).map((s) => s.spec + " is in " + releasedIn(s) + ", released: set it to shipped").join("; ")' <<<"${sc:-[]}" 2>/dev/null || true)"
  [[ -z "$x" ]] || note specs.released "$x"
fi

section "Secrets"
# Keys, tokens and passwords in the workspace's files (bin/secret.sh names the file and line,
# never the value), and the pre-commit hook that refuses new ones.
if [[ ! -x "$WS/bin/secret.sh" ]]; then
  bad secrets.none "bin/secret.sh is missing or not executable, so neither the doctor nor the commit hook can check for secrets (chmod +x bin/secret.sh; if it is missing, kit.unedited names it)"
elif out="$("$WS/bin/secret.sh" check 2>&1)"; then ok secrets.none "no likely secret in the workspace's files"
else found="$(grep '^  ' <<<"$out" | sed 's/^  //')"
  bad secrets.none "possible secrets in the workspace's files (remove each and rotate any real key; a false alarm: add not-a-secret to its line): $found"; fi
sh_hook="$(secrets_hook)"
if [[ "$sh_hook" == none ]]; then ok secrets.hook "the workspace is committed with the project, whose own hooks run"
else
  # The hook git runs for a commit here: the hooks folder git uses in the workspace (every scope, a relative
  # one read from the top folder, as git does), through the kit's pass-through stub to the workspace's own.
  rh="$sh_hook" hp="$(git -C "$WS" config --type=path --get core.hooksPath 2>/dev/null || true)"
  if [[ -n "$hp" ]]; then
    [[ "$hp" == /* ]] || hp="$WS/$hp"
    [[ -x "$hp/pre-commit" ]] && cmp -s "$K/guardrails/hook-passthrough" "$hp/pre-commit" || rh="$hp/pre-commit"
  fi
  if [[ -x "$rh" ]] && cmp -s "$K/guardrails/pre-commit-secrets" "$rh"; then ok secrets.hook "commits are checked for secrets (the kit's hook at $rh)"
  elif [[ ! -x "$rh" || -d "$rh" ]]; then note secrets.hook "commits are not checked for secrets: the workspace has no pre-commit hook running bin/secret.sh (run bin/bootstrap.sh; a hook of your own can call bin/secret.sh check --staged)"
  elif has "$SECRETS_HOOK_RELEASED" "$(sha256 "$rh" 2>/dev/null || true)"; then
    note secrets.hook "commits are not checked for secrets when bin/secret.sh cannot run: $rh is the kit's earlier secret hook, which lets such a commit through (run bin/bootstrap.sh)"
  else note secrets.hook "$rh is not the kit's secret hook, so the doctor cannot check that commits are checked for secrets (a hook of your own should run bin/secret.sh check --staged and stop the commit when it fails)"; fi
fi

section "Team"
# Sub-teams: each lead is on the team, no role leads itself round a loop, and a role covers builders
# or repos (.cabinet/rules/seats.md, "Sub-teams").
subteam=""
for r in $(team_roles); do
  lead="$(role_team "$r" "Reports to")"; [[ -n "$lead" ]] || continue
  has "$(team_roles)" "$lead" || { subteam+="; $r reports to $lead, who is not on the team"; continue; }
  x="$lead" n=0; while [[ -n "$x" && "$x" != "$r" && $n -lt 20 ]]; do x="$(role_team "$x" "Reports to")"; n=$((n + 1)); done
  [[ "$x" != "$r" ]] || subteam+="; $r reports to itself through $lead"
  for c in $(role_team "$r" "Covers" | tr ',' ' '); do builds_repos "$c" || subteam+="; $r covers $c, which is no builder or repo"; done
done
[[ -z "$subteam" ]] && ok team.reports-to "every sub-team role reports to a lead on the team" \
  || bad team.reports-to "sub-team roles that do not fit the team: ${subteam#; } (fix the Team section of each in roles/<role>.md)"
# A part of a product repo given to another role than the repo's owner: allowed (the most specific
# row wins), but the owner's call, so say so.
nested=""
while IFS=$'\t' read -r a o; do
  rn="${a%%/*}"; [[ "$a" == */* ]] || continue
  has " $(repos 2>/dev/null | cut -f1 | tr '\n' ' ') " "$rn" || continue
  ro="$(team_rows | awk -F'\t' -v n="$rn" '$1 == n { print $2; exit }')"
  [[ -n "$ro" && "$ro" != "$o" ]] && nested="${nested:+$nested; }$a ($o) inside $rn ($ro)"
done < <(team_rows)
[[ -z "$nested" ]] && ok team.nested "no part of a repo is given to another role than the repo's owner" \
  || note team.nested "parts of a repo owned by another role than the repo's: $nested (the most specific row wins; if that is not meant, change the team table)"
# Each repo or area has one owner in the team table, or two roles would act on it.
dup="$(awk -F'|' '/^## / {on = ($0 ~ /^## The team/)} on && NF >= 4 {
    a = $2; o = $4; gsub(/^ +| +$/, "", a); gsub(/^ +| +$/, "", o)
    if (a == "" || a == "TBD" || a == "Repo or area" || a ~ /^-+$/ || o == "" || o == "TBD") next
    if ((a in own) && own[a] != o) print a " (" own[a] " and " o ")"; else own[a] = o
  }' "$WS/AGENTS.md" 2>/dev/null | sort -u | paste -sd ';' - | sed 's/;/; /g')"
[[ -z "$dup" ]] && ok team.single-owner "each repo and area in the team table has one owner" \
  || bad team.single-owner "more than one owner in the team table of AGENTS.md: $dup (give each one owner)"
# Open handoffs reach someone: a role, a repo, or the owner. A removed role or repo strands them.
known=" owner founder $(team_roles) $(repos 2>/dev/null | cut -f1 | tr '\n' ' ') "
stranded="$(json -r --each '$.map((h) => h.id + "\t" + h.to)' <<<"$open_handoffs" 2>/dev/null | while IFS=$'\t' read -r id to; do
    printf '%s\n' "$to" | sed 's/([^)]*)//g; s/ and /,/g; s/&/,/g' | tr -d '`' | tr ',' '\n' | while IFS= read -r n; do
      n="$(printf '%s' "$n" | sed 's/^ *//; s/ *$//' | tr '[:upper:]' '[:lower:]')"
      [[ -z "$n" ]] || has "$known" "$n" || printf '%s (%s)\n' "$id" "$n"
    done
  done | paste -sd ';' - | sed 's/;/; /g')"
[[ -z "$stranded" ]] && ok handoffs.addressee "every open handoff is addressed to a role, a repo or the owner" \
  || note handoffs.addressee "open handoffs addressed to no role or repo on the team: $stranded (readdress or close them)"

section "Uncommitted work"
git -C "$WS" rev-parse -q --verify HEAD >/dev/null 2>&1 || ! [[ -e "$WS/.git" ]] || note work.no-commits "the workspace has no commits yet: backups hold its files only (set the owner with cabinet config, then commit)"
pending=0
while IFS=$'\t' read -r label r; do
  [[ -e "$r/.git" ]] || continue
  n="$(git -C "$r" status --porcelain | wc -l | tr -d ' ')"
  ((n)) && { note work.uncommitted "$label has $n uncommitted file(s): work in progress, or finished and not committed?"; pending=1; }
done < <({ printf 'the workspace\t%s\n' "$WS"; while IFS=$'\t' read -r name url files link path; do printf '%s\t%s\n' "$name" "$(repo_dir "$path")"; done < <(repos); } | awk -F'\t' '!seen[$2]++')
((pending)) || ok work.uncommitted "nothing uncommitted"

section "Schedules"
if [[ "$SCHEDULER" != none && "$CABINET_SCHEDULES" == off ]]; then
  note schedules.off "jobs are not scheduled on this machine (CABINET_SCHEDULES=off in cabinet.local.env): another machine runs them; cabinet bootstrap --schedules turns them on"
fi
if [[ "$SCHEDULER" == none ]]; then
  grep -qs '^WHEN="\{0,1\}[^"]' "$WS"/jobs/*.job && bad schedules.scheduler "no scheduler on this machine (a running systemd user session, or cron), so no job runs on its own: install cron, then run bin/bootstrap.sh"
else
  # sched_old <schedule file>: why its runs are not checked, or are all refused, and what to do; 1 when neither.
  sched_old() {
    local k l long; l="$(sched_label "$1")"
    if k="$(sched_kit "$1")"; then
      ! grep -qF '"kit-check"' "$k/scripts/lib.js" 2>/dev/null || return 1   # as kit_why (lib.sh)
      [[ ! -f "$k/scripts/lib.js" ]] && long=gone || long="too old to do it"
      echo "$l is refused on every run: ${k:+the cabinet it names, $k, is $long, so }there is no installed cabinet to check the kit files (npm i -g @tarekraafat/cabinet, then cabinet bootstrap)"; return 0
    fi
    local -a a; a=()
    while IFS= read -r -d '' k; do a+=("$k"); done < <(sched_get "$1" command | json -r '$.join("\0") + "\0"' 2>/dev/null)
    installed_kit || true; JOB_PATH="$(job_path)"
    if ((${#a[@]} >= 3)) && long="$(cron_long "$(job_sched "${l#"$LABEL."}" "$(sched_get "$1" when)" "${a[0]}" "${a[1]}" "${a[2]}")")"; then
      echo "$l starts the workspace's own script, so its kit files are not checked first, and cabinet bootstrap cannot replace it: the new command is $long characters and cron takes $CRON_MAX (shorten the workspace's folder path)"
    else echo "$l starts the workspace's own script, so its kit files are not checked first (run cabinet bootstrap)"; fi
  }
  for jf in "$WS"/jobs/*.job; do
    [[ -f "$jf" && "$CABINET_SCHEDULES" != off ]] || continue
    j="$(basename "$jf" .job)"
    job_name_ok "$j" && ! job_bad "$j" >/dev/null || continue   # named under Settings and job files
    WHEN="$(job_get "$j" WHEN)"
    [[ -z "$WHEN" ]] && continue
    pl="$(sched_file "$LABEL.$j")"
    if ! when_norm "$WHEN" >/dev/null; then
      bad schedules.when "jobs/$j.job has a WHEN bootstrap cannot schedule ('$WHEN'): use a time like 7 AM for every day, or days and a time like fri 4 PM or sun,mon,tue,wed,thu 8 AM"
    elif [[ ! -f "$pl" ]]; then bad schedules.job "$LABEL.$j not scheduled (run bin/bootstrap.sh)"
    elif ! mine "$pl"; then bad schedules.job-owner "$LABEL.$j runs another workspace: give this one its own slug (cabinet config --slug)"
    elif ! sched_loaded "$LABEL.$j"; then bad schedules.job-loaded "$LABEL.$j is written but not loaded by $SCHEDULER (run bin/bootstrap.sh)"
    elif m="$(sched_old "$pl")"; then bad schedules.job "$m"
    else ok schedules.job "$LABEL.$j scheduled ($(when_human "$WHEN"))"; fi
  done
  pl="$(sched_file "$LABEL.backup")"
  [[ -f "$pl" ]] && mine "$pl" && m="$(sched_old "$pl")" && bad schedules.job "$m"
  # A schedule that runs this workspace under another name is left over from an old slug.
  for live in "$SCHED_DIR"/ai.cabinet.*"$SCHED_EXT"; do
    [[ -f "$live" ]] || continue
    l="$(sched_label "$live")"; [[ "$l" == "$LABEL".* ]] && continue
    mine "$live" || continue
    h="$(sched_stop_cmd "$l")"; bad schedules.old-slug "$l still runs this workspace under an old name ($h)"
  done
fi

section "Spend"
# What the agent runs cabinet started cost this week, as the tool reports it; a warning from 80% of the budget.
if ! spend_counts; then
  if [[ -z "$CABINET_BUDGET" ]]; then :
  elif has "$SPEND_TOKENS" "$CABINET_RUNNER"; then note spend.unreported "$CABINET_RUNNER reports tokens, not dollars, so the \$$CABINET_BUDGET budget is not tracked: set its price with cabinet config --price \"<input> <output> [<cached input>]\" (dollars per million tokens)"
  else note spend.unreported "$CABINET_RUNNER does not report what a run costs, so the \$$CABINET_BUDGET budget is not tracked (the built-in runners report it)"; fi
else
  w="$(spend_since "$(week_start)")"
  if [[ -z "$CABINET_BUDGET" ]]; then ok spend.budget "agent runs cost \$$w this week, $(spend_source); no budget set (cabinet config --budget <dollars>)"
  else
    pct="$(awk -v w="$w" -v b="$CABINET_BUDGET" 'BEGIN { printf "%d", (b > 0 ? w * 100 / b : 100) }')"
    if ((pct >= 100)); then bad spend.budget "agent runs cost \$$w this week, over the \$$CABINET_BUDGET budget: cabinet job list shows what each job cost; raise it with cabinet config --budget <dollars>"
    elif ((pct >= 80)); then bad spend.budget "agent runs cost \$$w this week, $pct% of the \$$CABINET_BUDGET budget: cabinet job list shows what each job cost; raise it with cabinet config --budget <dollars>"
    else ok spend.budget "agent runs cost \$$w this week, $pct% of the \$$CABINET_BUDGET budget"; fi
  fi
fi
# When run estimates often miss: a note per kind of step where 5 or more of the last 20 took longer than the
# upper end given before each (lib.js estimate misses: the kind, the misses, the steps counted). Never a FIX; the kind
# is made of checked role and job names, and shown as text from a file is.
while IFS=$'\t' read -r k n m; do
  [[ -n "$k" ]] || continue; k="$(shown "$k")"
  note runs.estimates "$k: $n of the last $m took longer than the upper end given before each"
done < <(estimate misses "$CABINET_JOB_TIMEOUT")

section "Scheduled runner"
# On only with a cost limit it can hold, and a job that runs it.
if [[ "$CABINET_PIPELINE" == off ]]; then ok pipeline.ready "the scheduled runner is off"
elif ! has "small all" "$CABINET_PIPELINE"; then bad pipeline.ready "CABINET_PIPELINE is '$CABINET_PIPELINE', not off, small or all (cabinet config --pipeline small, all or off)"
elif [[ -z "$CABINET_PIPELINE_LIMIT" ]]; then bad pipeline.ready "the scheduled runner is on with no cost limit, so it runs nothing (cabinet config --pipeline-limit <dollars>)"
elif ! spend_counts; then bad pipeline.ready "the scheduled runner is on, but $CABINET_RUNNER's cost cannot be counted, so it runs nothing (cabinet config --price, or another runner)"
elif [[ ! -f "$WS/jobs/pipeline.job" ]]; then bad pipeline.ready "the scheduled runner is on, but jobs/pipeline.job is missing (cabinet config --pipeline $CABINET_PIPELINE adds it)"
else ok pipeline.ready "the scheduled runner moves $CABINET_PIPELINE work, up to \$$CABINET_PIPELINE_LIMIT a run"; fi

section "Backups"
if [[ -z "$CABINET_BACKUP_DIR" ]] && ((BACKUP_DIR_LOCAL)); then
  note backups.enabled "backups are off on this machine (cabinet.local.env; cabinet config --this-machine --backup-dir <folder> turns them on)"
elif [[ -z "$CABINET_BACKUP_DIR" ]]; then
  note backups.enabled "backups are off (set CABINET_BACKUP_DIR in cabinet.env, then run bin/bootstrap.sh)"
else
  if [[ "$CABINET_BACKUP_DIR" != /* && "$CABINET_BACKUP_DIR" != "~/"* ]]; then bad backups.dir-absolute "CABINET_BACKUP_DIR must be an absolute path"; fi
  while IFS= read -r d; do
    within "$CABINET_BACKUP_DIR" "$d" && bad backups.dir-outside "the backup folder is inside $d: a backup there is lost with it and can be committed (choose a folder outside, then cabinet config)"
  done < <(data_dirs | awk '!seen[$0]++')
  # Read the backup log, not the backup folder: listing a synced folder can trigger
  # a macOS access prompt that hangs a scheduled run.
  newest="$(grep -o "$CABINET_SLUG-[0-9]\{8\}-[0-9]\{6\}\.tar\.gz\.enc" "$LOGDIR/backup.log" 2>/dev/null | tail -1)"
  h="$(sched_start_cmd "$LABEL.backup" "cabinet backup create")"
  if [[ -z "$newest" ]]; then bad backups.recent "no scheduled backup in $LOGDIR/backup.log yet ($h)"
  else
    stamp="${newest#"$CABINET_SLUG"-}"; stamp="${stamp%.tar.gz.enc}"
    age=$(( ($(date +%s) - $(stamp_epoch "$stamp")) / 3600 ))
    when="$(human_stamp "$stamp")"
    ((age <= 36)) && ok backups.recent "newest backup ${age}h old ($when): $newest" || bad backups.recent "newest backup is ${age}h old ($when): $newest"
  fi
  # A backup counts once a restore of it has been checked (cabinet backup verify), once a quarter.
  vf="$LOGDIR/backup-verified"
  if [[ ! -f "$vf" ]]; then note backups.verified "no restore of a backup has been verified on this machine yet (cabinet backup verify)"
  else
    vdays=$(( ($(date +%s) - $(mtime "$vf")) / 86400 )) vwhen="$(human_mtime "$vf")"
    ((vdays <= 92)) && ok backups.verified "a restore was verified $vdays day(s) ago ($vwhen): $(cat "$vf")" \
      || note backups.verified "the last verified restore was $vdays days ago ($vwhen): verify again (cabinet backup verify)"
  fi
  pf="$(pass_file "$KEYCHAIN_ITEM")"
  if [[ -f "$pf" ]] && ! pass_file_ok "$pf"; then bad backups.passphrase "the passphrase file $pf can be read by other users, so it is not used: chmod 600 $pf"
  elif [[ -f "$pf" ]]; then ok backups.passphrase "backup passphrase in $pf"
  elif pass_has "$KEYCHAIN_ITEM"; then ok backups.passphrase "backup passphrase in the $PASS_STORE"
  elif [[ -n "${CABINET_BACKUP_PASSPHRASE:-}" ]]; then ok backups.passphrase "backup passphrase from CABINET_BACKUP_PASSPHRASE (scheduled backups need it set where they run, or in the $PASS_STORE)"
  else h="$(pass_add_cmd "$KEYCHAIN_ITEM")"; bad backups.passphrase "backup passphrase missing from the $PASS_STORE ($KEYCHAIN_ITEM: $h)"; fi
  miss="$(deps_backups)"
  if [[ -n "$miss" ]]; then h="$(deps_hint "$miss")"; bad deps.backups "backups need ${miss// /, }, not found ($h; cabinet doctor --fix runs it, asking first)"; fi
fi

# Counted from the record, so a check run in a pipe or subshell still counts.
problems="$(grep -c $'^fix\t' "$REC" || true)"
# The fixes the doctor can run itself, named in its own messages.
actions=""
grep -qE $'^fix\t.*(run bin/bootstrap\\.sh|not checked first \\(run cabinet bootstrap\\))' "$REC" && actions+=" bootstrap"
grep -q $'^fix\t.*run bin/role.sh build' "$REC" && actions+=" roles"
grep -q $'^fix\t.*run bin/repo.sh snapshot' "$REC" && actions+=" snapshot"
grep -qE $'^fix\t[^\t]*\tdeps\.' "$REC" && actions+=" deps"
actions="${actions# }"
# The record cabinet list reads, on this machine only (outside the workspace, so no git sees it): the
# number of problems, when, and for which workspace. Written whole, then renamed.
if mkdir -p -m 700 "$LOGDIR" 2>/dev/null; then
  printf '%s\t%s\t%s\n' "$problems" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$WS" > "$LOGDIR/doctor.tsv.$$" 2>/dev/null && mv -f "$LOGDIR/doctor.tsv.$$" "$LOGDIR/doctor.tsv" 2>/dev/null || rm -f "$LOGDIR/doctor.tsv.$$"
fi

if ((JSON)); then
  json -R --arg ws "$WS" --arg fixes "$actions" '((r) => ({workspace: $ws, problems: r.filter((x) => x.level == "fix").length,
      notes: r.filter((x) => x.level == "note").length, can_fix: $fixes.split(" ").filter(Boolean), results: r}))
    ($.map((l) => l.split("\t")).map((f) => ({level: f[0], section: f[1], id: f[2], message: f[3]})))' "$REC"
  ((problems)) && exit 1; exit 0
fi

# The fixes by the commands people know (bash 3.2 cannot parse a case inside "$(...)").
fix_names() {
  local a out=""
  for a in $actions; do case "$a" in roles) out+="role build, " ;; snapshot) out+="repo snapshot, " ;; deps) out+="install tools, " ;; *) out+="$a, " ;; esac; done
  printf '%s' "${out%, }"
}
# Summary first: what needs you, and what --fix can do; then the full report. Messages quote project
# text (settings, names): in a terminal, through term_text (platform.sh) before the kit's colors.
term_text < "$REC" > "$REC.shown" && mv "$REC.shown" "$REC"
if ((problems)); then
  echo "$problems thing(s) need attention:"
  awk -F'\t' '$1 == "fix" {print "  - " $4}' "$REC"
  [[ -n "$actions" ]] && echo "cabinet doctor --fix can run: $(fix_names) (it shows each and asks first)"
else
  n="$(grep -c $'^note\t' "$REC")"
  echo "All good.$( ((n)) && echo " $n note(s) below.")"
fi
echo
# Status colors when the output is styled (platform.sh): ok green, note blue, FIX red (the brand
# guide, "Status colors": never yellow, so a warning is never taken for the owner's brass), and each
# section heading bold, without "== ".
awk -F'\t' -v g="$S_G" -v b="$S_U" -v r="$S_R" -v z="$S_Z" -v bo="$S_B" '$2 != last {print (bo == "" ? "== " $2 : bo $2 z); last = $2}
  {printf "  %s%-5s%s %s\n", ($1 == "fix" ? r : $1 == "note" ? b : g), ($1 == "fix" ? "FIX" : $1), z, $4}' "$REC"

if ((FIX)); then
  echo
  if [[ -z "$actions" ]]; then echo "Nothing here that --fix can do: each item above needs you."
  else
    for act in $actions; do
      # Installing changes the machine and may need sudo: it always asks, in a terminal, even with --yes.
      if [[ "$act" == deps ]]; then
        miss="$(deps_missing) $([[ -n "$CABINET_BACKUP_DIR" ]] && deps_backups)"; miss="$(echo $miss)"
        if ! cmd="$(deps_cmd "$miss")"; then echo "  $(deps_hint "$miss")"; continue; fi
        if ((YES)) || ! { exec 3</dev/tty; } 2>/dev/null; then echo "  installing tools always asks: run cabinet doctor --fix in a terminal (without --yes), or yourself: $cmd"; continue; fi
        read -r -u 3 -p "Install now with: $cmd? [Y/n]: " ans || true
        [[ "${ans:-y}" == [Yy]* ]] && { deps_install "$miss" || echo "  the install reported a problem: see above"; } || echo "  skipped: $cmd"
        continue
      fi
      # The action names are stable (can_fix in --json); each runs its command.
      case "$act" in bootstrap) cmd="bin/bootstrap.sh" ;; roles) cmd="bin/role.sh build" ;; snapshot) cmd="bin/repo.sh snapshot" ;; esac
      if ((YES == 0)); then
        { exec 3</dev/tty; } 2>/dev/null || { echo "--fix asks before each step: run it in a terminal, or add --yes"; exit 1; }
        read -r -u 3 -p "Run $cmd now? [Y/n]: " ans || true
        [[ "${ans:-y}" == [Yy]* ]] || { echo "  skipped $cmd"; continue; }
      fi
      # shellcheck disable=SC2086
      echo "== $cmd"; "$WS/"$cmd || echo "  $cmd reported a problem: see above"
    done
    echo; echo "== After the fixes"
    "$WS/bin/doctor.sh" | sed -n '1,/^$/p'
  fi
fi
((problems)) && exit 1
exit 0
