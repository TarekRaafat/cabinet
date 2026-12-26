# Shared by every bin/*.sh: the workspace path, its cabinet.env and job files (read as text, never
# run), and the names every machine-wide thing is scoped by, so two projects (or two kits) never
# share a schedule, a log folder or a secret. Sourced, never run.

# The real path, symlinks resolved, so the same workspace always has the same name.
WS="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
LIBJS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib.js"   # the scripts' JavaScript, run with node
# The workspace as the command was given it (qa N3), for the one message that names it.
[[ -f "$WS/cabinet.env" ]] || { echo "no cabinet.env in $(dirname "$(dirname "${BASH_SOURCE[0]}")")" >&2; exit 1; }
CABINET_UPDATE_ENV="${CABINET_UPDATE_CHECK-}"   # the environment's, before cabinet.env (platform.sh, update_on)
source "$WS/bin/when.sh"   # when_norm, when_calendar, when_human: one parser for every schedule
source "$WS/bin/platform.sh"   # this machine: logs, dates, the passphrase, schedules (launchd, systemd or cron)
# cabinet.env and every jobs/*.job, read as text by one reader (lib.js settings) in one node start: a
# key cabinet reads is set from its literal value, and nothing in either file ever runs. An unreadable
# cabinet.env stops every command here, with the reader's message; an unreadable job stops that job only.
# Kept for the scripts: JOB_N, JOB_K, JOB_V (each job's keys: job_get), JOB_BAD_N and JOB_BAD_M (an
# unreadable job and its message: job_bad), JOB_BADNAME (a file in jobs/ whose name is not a job name),
# SET_UNKNOWN (keys cabinet does not read) and APP_F, APP_K, APP_H (each command key's approval ID).
JOB_N=() JOB_K=() JOB_V=() JOB_BAD_N=() JOB_BAD_M=() JOB_BADNAME=() SET_UNKNOWN=() APP_F=() APP_K=() APP_H=()
SET_SLUG_LINE="" SET_RUNNER_CMD_FILE="" SET_RUNNER_CMD_SET=0
APPROVAL_KEY="$LOGROOT/approval.key"   # this machine's secret for approvals (outside every workspace)
# The reader is the kit's bin/lib.js: without it nothing can be read, so nothing runs.
[[ -f "$LIBJS" ]] || { echo "bin/lib.js is missing, so cabinet.env cannot be read and nothing runs: restore the kit files with cabinet update" >&2; exit 1; }
_r=()
while IFS= read -r -d '' _t; do _r+=("$_t"); done < <(node "$LIBJS" settings "$WS" "$APPROVAL_KEY")
# The last record is "." only after a full read: anything less is a stop, with the reader's message.
[[ ${#_r[@]} -gt 0 && "${_r[${#_r[@]} - 1]}" == . ]] || exit 1
_i=0
while ((_i < ${#_r[@]})); do
  case "${_r[_i]}" in
    E) [[ "${_r[_i + 1]}" =~ ^CABINET_[A-Z_]+$ ]] || exit 1
       printf -v "${_r[_i + 1]}" '%s' "${_r[_i + 2]}"
       [[ "${_r[_i + 1]}" == CABINET_SLUG ]] && SET_SLUG_LINE="${_r[_i + 3]}"
       [[ "${_r[_i + 1]}" == CABINET_RUNNER_CMD ]] && { SET_RUNNER_CMD_FILE="${_r[_i + 2]}"; SET_RUNNER_CMD_SET=1; }
       _i=$((_i + 4)) ;;
    J) JOB_N+=("${_r[_i + 1]}"); JOB_K+=("${_r[_i + 2]}"); JOB_V+=("${_r[_i + 3]}"); _i=$((_i + 4)) ;;
    A) APP_F+=("${_r[_i + 1]}"); APP_K+=("${_r[_i + 2]}"); APP_H+=("${_r[_i + 3]}"); _i=$((_i + 4)) ;;
    B) JOB_BAD_N+=("${_r[_i + 1]}"); JOB_BAD_M+=("${_r[_i + 2]}"); _i=$((_i + 3)) ;;
    N) JOB_BADNAME+=("${_r[_i + 1]}"); _i=$((_i + 2)) ;;
    U) SET_UNKNOWN+=("${_r[_i + 1]}"); _i=$((_i + 2)) ;;
    *) _i=$((_i + 1)) ;;
  esac
done
unset _r _t _i
# job_get <job> <KEY>: the job's value, or nothing. job_bad <job>: its message when it is unreadable.
job_get() { local i; for ((i = 0; i < ${#JOB_N[@]}; i++)); do [[ "${JOB_N[i]}" == "$1" && "${JOB_K[i]}" == "$2" ]] && { printf '%s' "${JOB_V[i]}"; return 0; }; done; return 0; }
job_set() { local i; for ((i = 0; i < ${#JOB_N[@]}; i++)); do [[ "${JOB_N[i]}" == "$1" ]] && printf -v "${JOB_K[i]}" '%s' "${JOB_V[i]}"; done; return 0; }   # job_set <job>: its keys as variables
job_bad() { local i; for ((i = 0; i < ${#JOB_BAD_N[@]}; i++)); do [[ "${JOB_BAD_N[i]}" == "$1" ]] && { printf '%s' "${JOB_BAD_M[i]}"; return 0; }; done; return 1; }
# Names: a role (lowercase letters, digits and -), a file or folder name, and a job's (a name, not starting
# with -, which a tool would read as an option). bin/cabinet has the same role_ok and name_ok.
role_ok() { local LC_ALL=C; [[ "$1" =~ ^[a-z0-9][a-z0-9-]*$ ]]; }
name_ok() { local LC_ALL=C; [[ "$1" =~ ^[A-Za-z0-9._-]+$ && "$1" != . && "$1" != .. ]]; }
job_name_ok() { name_ok "$1" && [[ "$1" != -* ]]; }
# shown <text>: the text with control characters as ?, wherever it is printed.
shown() { printf '%s' "$1" | TERM_OUT=1 term_text; }
: "${CABINET_SLUG:?set CABINET_SLUG in cabinet.env}"
# The slug names logs, schedules, records and backups: checked before any of them is built from it.
slug_ok() { local LC_ALL=C; [[ "$1" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; }
slug_ok "$CABINET_SLUG" || { echo "cabinet.env${SET_SLUG_LINE:+:$SET_SLUG_LINE}: CABINET_SLUG \"$(shown "$CABINET_SLUG")\" is not a slug (lowercase letters, digits and -)" >&2; exit 1; }
CABINET_ROLES="${CABINET_ROLES:-}"
CABINET_RUNNER="${CABINET_RUNNER:-claude}"
CABINET_RUNNER_CMD="${CABINET_RUNNER_CMD:-}"
# The MCP servers the kit's runs may load (docs/guardrails.md, "Outside the shell"): server names joined by
# commas, none when empty. Used only once its exact text is approved on this machine, as CABINET_RUNNER_CMD is.
CABINET_RUN_MCP_SERVERS="${CABINET_RUN_MCP_SERVERS:-}"
# A name starting with - or . is refused: after --allowed-mcp-server-names, a word starting with - is the next option.
run_mcp_ok() { local LC_ALL=C re='^[A-Za-z0-9_][A-Za-z0-9_.-]*(,[A-Za-z0-9_][A-Za-z0-9_.-]*)*$'; [[ "$1" =~ $re ]]; }
RUN_MCP_BAD="each server name must be letters, digits, _, . and - only, not starting with - or ., the names joined by commas with no spaces"
# run_dirs_ok: false, naming it on stderr, when a variable that moves a tool's settings folder points anywhere but
# where bootstrap writes that tool's rules, so a run would start with settings the kit did not write. Unset,
# empty, or that same place (one trailing / aside) is fine. OPENCODE_CONFIG and XDG_CONFIG_HOME are not checked: the
# owner's probe of opencode 2.3.2 did not confirm where it reads its config (docs/guardrails.md, "Outside the shell").
run_dirs_ok() {
  local v tool want p
  for v in "CLAUDE_CONFIG_DIR|Claude Code|.claude" "CODEX_HOME|Codex|.codex"; do
    want="$HOME/${v##*|}"; tool="${v#*|}"; tool="${tool%|*}"; v="${v%%|*}"
    p="${!v-}"
    [[ -z "$p" || "${p%/}" == "$want" || ( -e "$p" && "$p" -ef "$want" ) ]] && continue
    echo "$v is $(shown "$p"), so $tool would read settings the kit did not write: no agent was started. Unset it for scheduled runs (the kit's rules are in $want)" >&2
    return 1
  done
}
CABINET_MODEL="${CABINET_MODEL:-}"   # the model every run asks for; empty: the tool's default
CABINET_MODEL_LIGHT="${CABINET_MODEL_LIGHT:-}"   # the light model, for the roles in CABINET_LIGHT_ROLES; empty: none
CABINET_LIGHT_ROLES="${CABINET_LIGHT_ROLES:-}"
# A model name, checked before it reaches a tool (bin/cabinet checks the same): never a leading -, which
# a tool would read as an option of its own.
model_ok() {
  local LC_ALL=C re='^[A-Za-z0-9][A-Za-z0-9._:/@-]{0,99}$'   # C: A-Z is ASCII only
  [[ "$1" =~ $re ]]
}
RUNNERS="claude codex antigravity qwen grok opencode cursor"   # built in; "custom" runs CABINET_RUNNER_CMD
# The runners that take an effort level (docs/agent-setup.md, "Effort option"); run_agent and the doctor read it.
EFFORT_RUNNERS="claude antigravity grok custom"
# Tiers (cabinet config --tier): "<model>[ <effort>]" each, checked with model_ok before a run uses them.
CABINET_TIER_LIGHT="${CABINET_TIER_LIGHT:-}" CABINET_TIER_STANDARD="${CABINET_TIER_STANDARD:-}" CABINET_TIER_STRONG="${CABINET_TIER_STRONG:-}"
TIERS="light standard strong"
# tier_get <tier>: TIER_MODEL, TIER_EFFORT and TIER_KEY (the cabinet.env key they came from) for the tier:
# CABINET_TIER_<TIER>, else today's settings (light: CABINET_MODEL_LIGHT, else CABINET_MODEL; the others
# CABINET_MODEL), with no effort. Empty: the tool's default.
tier_get() {
  local k v
  k="CABINET_TIER_$(printf '%s' "$1" | tr '[:lower:]' '[:upper:]')"; v="${!k:-}"
  TIER_EFFORT="" TIER_KEY="$k"
  if [[ -n "$v" ]]; then TIER_MODEL="${v%% *}"; [[ "$v" != *" "* ]] || TIER_EFFORT="${v#* }"; return 0; fi
  TIER_MODEL="$CABINET_MODEL" TIER_KEY=CABINET_MODEL
  [[ "$1" != light || -z "$CABINET_MODEL_LIGHT" ]] || TIER_MODEL="$CABINET_MODEL_LIGHT" TIER_KEY=CABINET_MODEL_LIGHT
}
# What handoff run gives run_agent for the agent it starts: the tier, its model and effort. Never exported,
# and never from the caller's environment: jobs, spec run and role draft run with none (today's models).
RUN_TIER="" RUN_MODEL="" RUN_EFFORT="" RUN_KEY=""
# A run's lock (handoff run, spec run, a job) holds the file run, which cabinet status reads: what runs now.
# Each script sets these three for its own lock, never exported, so a nested run writes only its own.
RUN_LOCK="" RUN_KIND="" RUN_WORK=""
# run_note <role> <model> <effort>: rewrite the lock's run file (run.new, then a rename, so a reader never
# sees half of one): when the lock is taken (no role yet), and before each agent starts.
run_note() {
  [[ -n "$RUN_LOCK" && -d "$RUN_LOCK" ]] || return 0
  printf 'kind=%s\nwork=%s\nrole=%s\nrunner=%s\nmodel=%s\neffort=%s\npid=%s\nstarted=%s\n' \
    "$RUN_KIND" "$RUN_WORK" "$1" "$CABINET_RUNNER" "$2" "$3" "$$" "$(date +%s)" > "$RUN_LOCK/run.new" && mv -f "$RUN_LOCK/run.new" "$RUN_LOCK/run"
}
# run_unlock <lock>: remove a handoff or spec run's lock: its files, then the folder.
run_unlock() { rm -f "$1/run" "$1/run.new" "$1/.gitignore"; rmdir "$1" 2>/dev/null || true; }
CABINET_BACKUP_DIR="${CABINET_BACKUP_DIR:-}"
CABINET_BACKUP_TIME="${CABINET_BACKUP_TIME:-1:00 PM}"
CABINET_BACKUP_KEEP="${CABINET_BACKUP_KEEP:-14}"
CABINET_JOB_TIMEOUT="${CABINET_JOB_TIMEOUT:-60}"
CABINET_BUDGET="${CABINET_BUDGET:-}"   # US dollars a week for the agent runs cabinet starts; empty: none
CABINET_PIPELINE="${CABINET_PIPELINE:-off}"   # what the scheduled runner may move: off, small or all
CABINET_PIPELINE_LIMIT="${CABINET_PIPELINE_LIMIT:-}"   # US dollars one scheduled run may spend
# Settings for this machine only, in cabinet.local.env: never committed (the workspace's
# .gitignore tracks only its own files), so each teammate's machine keeps its own. Read, never
# sourced. CABINET_SCHEDULES="off": another machine runs the jobs (cabinet bootstrap --no-schedules).
# CABINET_BACKUP_DIR and CABINET_BACKUP_TIME, when present, replace cabinet.env's on this machine
# (cabinet config --this-machine); an empty CABINET_BACKUP_DIR turns backups off here.
LOCAL_ENV="$WS/cabinet.local.env"
local_has() { grep -q "^$1=" "$LOCAL_ENV" 2>/dev/null; }
local_get() { sed -n "s/^$1=\"\{0,1\}\([^\"]*\)\"\{0,1\}\$/\1/p" "$LOCAL_ENV" 2>/dev/null | tail -1 || true; }
CABINET_SCHEDULES="$(local_get CABINET_SCHEDULES)"
[[ "$CABINET_SCHEDULES" == off ]] || CABINET_SCHEDULES=on
BACKUP_DIR_LOCAL=0
if local_has CABINET_BACKUP_DIR; then CABINET_BACKUP_DIR="$(local_get CABINET_BACKUP_DIR)"; BACKUP_DIR_LOCAL=1; fi
if local_has CABINET_BACKUP_TIME; then CABINET_BACKUP_TIME="$(local_get CABINET_BACKUP_TIME)"; fi
# Credit roles (cabinet config --credit-roles off|on): a commit made in a Cabinet run credits its role
# (guardrails/prepare-commit-msg). Read as written; only an exact "on" turns it on.
CREDIT_KIT_EMAIL="350503452+cabinet-team@users.noreply.github.com"
credit_email_ok() {   # a GitHub noreply email with its ID, of a user account or an app's bot, exactly
  local LC_ALL=C re='^[0-9]+\+([a-z0-9]+(-[a-z0-9]+)*\[bot\]|[A-Za-z0-9]+(-[A-Za-z0-9]+)*)@users\.noreply\.github\.com$'   # C: a-z is ASCII only
  [[ "$1" =~ $re ]]
}
credit_shared() { [[ "${CABINET_LAYOUT:-}" == inside && "${CABINET_VISIBILITY:-}" == shared ]]; }
# In a shared workspace, off for everyone wins: while the committed setting is not on, it is the answer.
credit_project_wins() { credit_shared && [[ "${CABINET_CREDIT_ROLES-}" != on ]]; }
# Answered on this machine: cabinet.local.env's line, else cabinet.env's, except in a shared workspace,
# where each machine answers for itself (cabinet config --this-machine --credit-roles) while the project's is on.
credit_answered() {
  if credit_project_wins; then grep -q '^CABINET_CREDIT_ROLES=' "$WS/cabinet.env"
  else local_has CABINET_CREDIT_ROLES || { ! credit_shared && grep -q '^CABINET_CREDIT_ROLES=' "$WS/cabinet.env"; }; fi
}
credit_value() {   # the answer as written, or nothing
  if ! credit_project_wins && local_has CABINET_CREDIT_ROLES; then local_get CABINET_CREDIT_ROLES
  elif credit_answered; then printf '%s' "${CABINET_CREDIT_ROLES-}"; fi
}
credit_mode() { [[ "$(credit_value)" == on ]] && credit_email_ok "${CABINET_CREDIT_EMAIL:-$CREDIT_KIT_EMAIL}" && echo on || echo off; }

K="$WS/.cabinet"                                   # kit-managed files
LABEL="ai.cabinet.$CABINET_SLUG"                   # schedule labels: $LABEL.<job>
LOGDIR="$LOGROOT/$CABINET_SLUG"
KEYCHAIN_ITEM="cabinet.$CABINET_SLUG.backup"
# What the agent runs cabinet starts cost, as the tool reports it: one line per run, on this
# machine only: seconds, what ran ($SPEND_LABEL: the job, or "role draft <role>"), runner, US dollars.
SPEND="$LOGDIR/spend.tsv"
CABINET_PRICE="${CABINET_PRICE:-}"   # US dollars per million tokens: "<input> <output> [<cached input>]"
# The runners that report dollars, and those that report only tokens (dollars with CABINET_PRICE).
# bin/cabinet (ws_facts) reads these two lines with sed: keep each as NAME="words" on one line.
SPEND_DOLLARS="claude grok opencode"
SPEND_TOKENS="codex cursor qwen antigravity"
# A dollar amount spend.tsv may hold: a number, zero or more (with an exponent, as JSON prints tiny ones).
# spend_since has the same pattern written into its awk.
SPEND_USD='^[0-9]*\.?[0-9]+([eE][-+]?[0-9]+)?$'
# How the week's dollars were found, for messages.
spend_source() { if has "$SPEND_DOLLARS" "$CABINET_RUNNER"; then echo "as $CABINET_RUNNER reports it"; else echo "priced from $CABINET_RUNNER's token counts"; fi; }
spend_counts() { has "$SPEND_DOLLARS" "$CABINET_RUNNER" || { has "$SPEND_TOKENS" "$CABINET_RUNNER" && [[ -n "$CABINET_PRICE" ]]; }; }
# What each runner's JSON says, as {text, usd, in, cached, out}: the reply, the dollars it reports,
# and tokens (in: uncached input). Shapes seen live (Grok 1.0.62, opencode 2.0.32, Codex 0.163.0,
# Cursor 2026.10.16, Antigravity CLI 1.4.2, Qwen Code 0.25.3's envelope) or documented (Claude Code).
spend_js() {
  case "$1" in
    claude)   echo '({text: $.result, usd: $.total_cost_usd})' ;;
    grok)     echo '({text: $.text, usd: $.total_cost_usd, in: $.usage?.input_tokens, cached: $.usage?.cache_read_input_tokens, out: $.usage?.output_tokens})' ;;
    cursor)   echo '({text: $.result, in: $.usage?.inputTokens, cached: $.usage?.cacheReadTokens, out: $.usage?.outputTokens})' ;;
    qwen)     echo '((r) => ({text: r?.result, in: r?.usage?.input_tokens, cached: r?.usage?.cache_read_input_tokens ?? 0, out: r?.usage?.output_tokens}))($.filter((x) => x.type == "result").at(-1))' ;;
    # ponytail: takes input_tokens to include cache_read_tokens (total_tokens leaves the cache out);
    # a run with cache reads, seen live, would settle it.
    antigravity) echo '({text: $.response, cached: $.usage?.cache_read_tokens ?? 0, out: ($.usage?.output_tokens ?? 0) + ($.usage?.thinking_tokens ?? 0),
                in: ($.usage?.input_tokens ?? 0) - ($.usage?.cache_read_tokens ?? 0)})' ;;
    # JSON lines, read with json -s.
    codex)    echo '((u) => ({text: $.filter((x) => x.type == "item.completed" && x.item?.type == "agent_message").map((x) => x.item.text).join("\n"),
                cached: sum(u.map((x) => x?.cached_input_tokens ?? 0)), out: sum(u.map((x) => x?.output_tokens ?? 0)),
                in: sum(u.map((x) => (x?.input_tokens ?? 0) - (x?.cached_input_tokens ?? 0)))}))($.filter((x) => x.type == "turn.completed").map((x) => x.usage))' ;;
    opencode) echo '((p) => ({text: $.filter((x) => x.type == "text").map((x) => x.part?.text ?? "").join(""), usd: sum(p.map((x) => x?.cost ?? 0)),
                in: sum(p.map((x) => x?.tokens?.input ?? 0)), cached: sum(p.map((x) => x?.tokens?.cache?.read ?? 0)),
                out: sum(p.map((x) => (x?.tokens?.output ?? 0) + (x?.tokens?.reasoning ?? 0)))}))($.filter((x) => x.type == "step_finish").map((x) => x.part))' ;;
  esac
}
# spend_report <out file> [<model> <effort>]: print the reply from the runner's JSON (or the output as it is,
# when it is not that JSON) and record the run: dollars the tool reported, else priced from tokens, then the
# model and effort it ran with (empty: the tool's default), columns 8 and 9, which older rows do not have.
spend_report() {
  local f="$1" um="${2:-}" ue="${3:-}" j slurp="" usd tin tc tout
  case "$CABINET_RUNNER" in codex|opencode) slurp=-s ;; esac
  if ! j="$(json -c $slurp "$(spend_js "$CABINET_RUNNER")" "$f" 2>/dev/null)" || [[ "$(json -r 'typeof $.text' <<<"$j" 2>/dev/null)" != string ]]; then
    cat "$f"; return 0
  fi
  json -r '$.text' <<<"$j"
  read -r usd tin tc tout <<<"$(json -r '[$.usd, $.in, $.cached, $.out].map((x) => (x == null ? "-" : String(x))).join(" ")' <<<"$j")"
  if [[ "$usd" == - || "$usd" == 0 ]] && [[ -n "$CABINET_PRICE" && "$tin$tout" != -- ]]; then
    usd="$(awk -v p="$CABINET_PRICE" -v i="${tin/-/0}" -v c="${tc/-/0}" -v o="${tout/-/0}" \
      'BEGIN { n = split(p, x, " "); if (n < 3) x[3] = x[1]; printf "%.6f", (i * x[1] + c * x[3] + o * x[2]) / 1000000 }')"
  fi
  # Dollars that are not a number of zero or more (a negative, junk) are not written: they could
  # lower the week's sum and leave the budget open.
  [[ "$usd" =~ $SPEND_USD ]] || usd=""
  [[ -z "$usd$tin$tout" || "$usd$tin$tout" == -- ]] && return 0
  mkdir -p -m 700 "$LOGDIR"
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(date +%s)" "${SPEND_LABEL:-$AGENT}" "$CABINET_RUNNER" "$usd" "${tin/-/}" "${tc/-/}" "${tout/-/}" "$um" "$ue" >> "$SPEND"
}
# Midnight at the start of this week, the day "Week starts on" in AGENTS.md names (Sunday by default).
week_start() {
  local d i=0 s=0 x
  d="$(sed -n 's/^- \*\*Week starts on:\*\* \([A-Za-z]*\)\..*/\1/p' "$WS/AGENTS.md" 2>/dev/null | sed -n 1p | tr '[:upper:]' '[:lower:]' | cut -c1-3)"
  for x in sun mon tue wed thu fri sat; do [[ "$x" == "${d:-sun}" ]] && s=$i; i=$((i + 1)); done
  node "$LIBJS" week-start "$s"
}
# ws_md <what> <file>: a committed .md file under specs/ (a verdict's note, a spec), read from the
# caller's folder or else the workspace; printed from the workspace root. Safe characters only: the
# path is written into files a shell later reads.
ws_md() {
  local f=$2 abs
  if [[ -f "$f" ]]; then abs="$(cd "$(dirname "$f")" && pwd -P)/$(basename "$f")"
  elif [[ "$f" != /* && -f "$WS/$f" ]]; then abs="$(cd "$(dirname "$WS/$f")" && pwd -P)/$(basename "$f")"
  else echo "$1 $f: no such file" >&2; return 1; fi
  f="${abs#"$WS"/}"
  [[ "$f" =~ ^specs/[A-Za-z0-9._/-]+\.md$ ]] || { echo "$1 must be a .md file under specs/ in the workspace, named with letters, digits, . _ - and / only" >&2; return 1; }
  git -C "$WS" ls-files --error-unmatch -- "$f" >/dev/null 2>&1 && [[ -z "$(git -C "$WS" status --porcelain -- "$f")" ]] \
    || { echo "$f is not committed: commit it first" >&2; return 1; }
  printf '%s\n' "$f"
}
# run_over_limit: true when a run with a cost limit (CABINET_RUN_LIMIT dollars, spent since
# CABINET_RUN_SINCE, both set by a scheduled run) has reached it; checked before each agent starts.
run_over_limit() {
  [[ -n "${CABINET_RUN_LIMIT:-}" ]] || return 1
  awk -v s="$(spend_since "${CABINET_RUN_SINCE:-0}")" -v l="$CABINET_RUN_LIMIT" 'BEGIN { exit !(s + 0 >= l + 0) }'
}
# spend_since <seconds> [<label>]: dollars spent since then, by every run or one label's, as "1.25".
# A row whose dollars are not such a number (written by hand or by an older kit) is not counted, so
# the sum never falls below what was really spent.
spend_since() { awk -F'\t' -v s="$1" -v l="${2:-}" '$1 >= s && (l == "" || $2 == l) && $4 ~ /^[0-9]*\.?[0-9]+([eE][-+]?[0-9]+)?$/ { t += $4 } END { printf "%.2f", t }' "$SPEND" 2>/dev/null || printf '0.00'; }

# Approvals: the three keys that are shell commands by design (CABINET_RUNNER_CMD, a job's COMMAND and
# AFTER) run only once their exact text is approved on this machine: a CABINET_APPROVED="<ID>" line in
# cabinet.local.env (never committed), the ID keyed with this machine's secret (lib.js approval-id), so a
# line from another machine never matches. The kit's own two need none.
kit_command() { [[ "$1|$2|$3" == "jobs/brief.job|AFTER|bin/manual.sh build" || "$1|$2|$3" == "jobs/pipeline.job|COMMAND|bin/handoff.sh run --scheduled" ]]; }
approval_id() { printf '%s' "$3" | node "$LIBJS" approval-id "$APPROVAL_KEY" "$1" "$2"; }   # approval_id <file> <KEY> <text>
# approved <file> <KEY> <text>: true when the text may run here. A tracked cabinet.local.env approves nothing.
approved() {
  local h="" i
  kit_command "$1" "$2" "$3" && return 0
  if [[ "$1" == cabinet.env && ( $SET_RUNNER_CMD_SET == 0 || "$3" != "$SET_RUNNER_CMD_FILE" ) ]]; then
    [[ -f "$APPROVAL_KEY" ]] && h="$(approval_id "$1" "$2" "$3")"   # a runner command from the environment
  else
    for ((i = 0; i < ${#APP_F[@]}; i++)); do [[ "${APP_F[i]}" == "$1" && "${APP_K[i]}" == "$2" ]] && h="${APP_H[i]}"; done
  fi
  [[ -n "$h" ]] && grep -qxF "CABINET_APPROVED=\"$h\"" "$LOCAL_ENV" 2>/dev/null || return 1
  if git -C "$WS" ls-files --error-unmatch cabinet.local.env >/dev/null 2>&1; then
    echo "cabinet.local.env is tracked by git, so no approval in it counts: git rm --cached cabinet.local.env, then approve again" >&2; return 1
  fi
}
not_approved() { echo "$2 in $1 is not approved on this machine: run cabinet bootstrap at a terminal to see it and approve it"; }

# writer_gone <ID read from a lock, or empty> <the lock folder>: true when the lock's writer is no longer
# running (the handoff lock and a job's lock). kill -0 also fails on a running process this user may not
# signal (another user's, or one outside an agent tool's sandbox), so the writer is gone only when ps cannot
# find it either. With no ID in it, the lock is gone once it is over a minute old.
writer_gone() {
  if [[ "$1" =~ ^[1-9][0-9]*$ ]]; then ! kill -0 "$1" 2>/dev/null && ! ps -p "$1" >/dev/null 2>&1
  else (( $(date +%s) - $(mtime "$2" 2>/dev/null || date +%s) > 60 )); fi
}

# The command (run_agent, or a job's COMMAND) runs in its own process group, so a run past its limit is
# stopped with everything it started: TERM, then KILL 10 seconds later. Exit 124, as timeout(1).
# Its own group misses Ctrl-C and launchd's stop, so those are passed on; it gets no
# terminal input, which a background group would stop on.
run_limited() {  # run_limited <minutes, 0 for none> <what set the limit> <command>...: the command, stopped at the limit
  local limit=$1 why=$2; shift 2
  ((limit)) || { "$@"; return; }
  local secs=$((limit * ${CABINET_TEST_MINUTE:-60})) st=0   # CABINET_TEST_MINUTE: tests only
  # Stopped means the watchdog stopped it (it writes the mark), never that the clock moved past the
  # limit: a machine that sleeps during a run moves the clock, not the watchdog's timer.
  local mark; mark="$(mktemp "${TMPDIR:-/tmp}/cabinet-run.XXXXXX")"
  set -m; "$@" </dev/null & pid=$!; set +m
  node "$LIBJS" watchdog "$secs" "$pid" "$mark" & dog=$!
  trap 'kill -TERM -- "-$pid" "$dog" 2>/dev/null; rm -f "$mark"; exit 130' INT TERM
  wait "$pid" || st=$?
  trap - INT TERM
  kill "$dog" 2>/dev/null || true
  wait "$dog" 2>/dev/null || true   # collected quietly: no "Terminated" line from the shell
  if [[ -s "$mark" ]]; then rm -f "$mark"; echo "stopped after $limit min: $why" >&2; return 124; fi
  rm -f "$mark"
  return "$st"
}

# Run $AGENT on $PROMPT headless with the configured agent tool, in the current folder:
# scheduled jobs, role drafts and the runs of handoff run and spec run.
run_agent() {  # run_agent [<model> <the file that set it>]: a job's MODEL, else the light model for a role in
  # CABINET_LIGHT_ROLES when CABINET_MODEL_LIGHT is set, else CABINET_MODEL, from cabinet.env. With RUN_TIER
  # set (handoff run, for the tier on its entry), RUN_MODEL and RUN_EFFORT as given, from RUN_KEY; empty
  # is the tool's default, never another setting's model.
  local model="${1:-}" from="${2:-}" setting=model effort=""
  if [[ -n "$RUN_TIER" ]]; then
    # A tier filled from --model or --model-light refuses in the words it always did (Rule 2).
    model="$RUN_MODEL" effort="$RUN_EFFORT" from=cabinet.env
    case "$RUN_KEY" in CABINET_TIER_*) from="cabinet.env ($RUN_KEY)" setting="tier $RUN_TIER" ;; CABINET_MODEL_LIGHT) setting=model-light ;; esac
  else
    [[ -n "$model" ]] || { model="$CABINET_MODEL"; from=cabinet.env; }
    [[ -n "${1:-}" || -z "$CABINET_MODEL_LIGHT" ]] || ! has "$CABINET_LIGHT_ROLES" "$AGENT" || { model="$CABINET_MODEL_LIGHT" setting=model-light; }
  fi
  # First, for every runner: a model and an effort reach a tool only as names, never as code or an option.
  [[ -z "$model" ]] || model_ok "$model" || { echo "the model '$(shown "$model")' in $from is not a model name (letters, digits and . _ : / @ -, up to 100, not starting with -): no agent was started. Fix it, or cabinet config --$setting off" >&2; return 2; }
  [[ -z "$effort" ]] || model_ok "$effort" || { echo "the effort '$(shown "$effort")' in $from is not an effort level (letters, digits and . _ : / @ -, up to 100, not starting with -): no agent was started. Fix it, or cabinet config --$setting off" >&2; return 2; }
  local -a mo eo
  mo=(); [[ -z "$model" ]] || mo=(--model "$model")
  # The effort, its own argument after the tool's option (docs/agent-setup.md); a tool with none gets none.
  eo=()
  if [[ -n "$effort" ]]; then
    case "$CABINET_RUNNER" in claude|antigravity) eo=(--effort "$effort") ;; grok) eo=(--reasoning-effort "$effort") ;; esac
  fi
  # Then the settings each tool reads, and the MCP servers it may load (docs/guardrails.md, "Outside the shell").
  run_dirs_ok || return 2
  if [[ -n "$CABINET_RUN_MCP_SERVERS" ]]; then
    run_mcp_ok "$CABINET_RUN_MCP_SERVERS" || { echo "CABINET_RUN_MCP_SERVERS in cabinet.env is \"$(shown "$CABINET_RUN_MCP_SERVERS")\": $RUN_MCP_BAD. No agent was started" >&2; return 2; }
    approved cabinet.env CABINET_RUN_MCP_SERVERS "$CABINET_RUN_MCP_SERVERS" || { not_approved cabinet.env CABINET_RUN_MCP_SERVERS >&2; return 1; }
  fi
  run_note "$AGENT" "$model" "$effort"
  # Tools without cabinet's named agents get the role file as their first instruction.
  # Every runner's prompt ends with the attribution sentence: the credit hook refuses such a line, this says so first.
  local prompt="$PROMPT Commit with no Co-authored-by, Generated with or other attribution line: Cabinet adds its own credit line."
  local as_role="Act as the $AGENT role: read agents/$AGENT.md and follow it as your instructions. $prompt"
  # Every runner gets the role in $CABINET_AGENT and the credit its commits carry (credit roles):
  # CABINET_CREDIT, on or off, and CABINET_CREDIT_ADDRESS, the email; the credit hook reads them.
  local credit address=""; credit="$(credit_mode)"
  [[ "$credit" == on ]] && address="${CABINET_CREDIT_EMAIL:-$CREDIT_KIT_EMAIL}"
  # Any other tool: CABINET_RUNNER_CMD runs with the prompt in $CABINET_PROMPT, the role name in
  # $CABINET_AGENT and, when the tier has one, the effort in $CABINET_EFFORT (else it is unset), for
  # example 'mytool --run "$CABINET_PROMPT"'.
  if [[ "$CABINET_RUNNER" == custom ]]; then
    [[ -n "${CABINET_RUNNER_CMD:-}" ]] || { echo "CABINET_RUNNER=custom needs CABINET_RUNNER_CMD in cabinet.env" >&2; return 2; }
    approved cabinet.env CABINET_RUNNER_CMD "$CABINET_RUNNER_CMD" || { not_approved cabinet.env CABINET_RUNNER_CMD >&2; return 1; }
    ( unset CABINET_EFFORT; [[ -z "$effort" ]] || export CABINET_EFFORT="$effort"
      CABINET_AGENT="$AGENT" CABINET_CREDIT="$credit" CABINET_CREDIT_ADDRESS="$address" CABINET_PROMPT="$as_role" CABINET_MODEL="$model" bash -c "$CABINET_RUNNER_CMD" ); return
  fi
  [[ "$CABINET_RUNNER" != gemini ]] || { echo "CABINET_RUNNER=gemini is no longer a runner (Gemini CLI users moved to Antigravity): cabinet config --runner antigravity" >&2; return 2; }
  has "$RUNNERS" "$CABINET_RUNNER" || { echo "unknown CABINET_RUNNER: $CABINET_RUNNER ($RUNNERS or custom)" >&2; return 2; }
  # Each built-in runner prints JSON, for the cost it reports: the reply goes on to the log as
  # before, the cost to $SPEND (spend_report).
  # rout, not out: a caller's EXIT trap (spec.sh) removes its own $out, which this name would hide.
  local rout st=0 sp=""; rout="$(mktemp)"
  # The run's subshell starts in the background and is waited on, so a TERM, INT or HUP to this shell is
  # passed on at once, with or without a time limit, and the claude runner removes its --mcp-config file.
  # Set before the subshell starts; the caller's EXIT trap (its lock) still runs on the exit. The file goes
  # first: under set -e (job.sh) a wait that returns the run's status ends the shell, and a tool deaf to TERM
  # keeps the wait going until the time limit's KILL.
  trap 'rm -f "$rout"; kill -TERM "$sp" 2>/dev/null; wait "$sp" 2>/dev/null || true; exit 143' TERM INT HUP
  # In a subshell, so the caller keeps none of the run's variables. The model, when there is one, is its
  # own argument right after the tool's --model option, before the prompt (docs/agent-setup.md); the
  # effort likewise after the model. CABINET_EFFORT is for a custom runner only.
  ( export CABINET_AGENT="$AGENT" CABINET_CREDIT="$credit" CABINET_CREDIT_ADDRESS="$address"; unset CABINET_EFFORT
  case "$CABINET_RUNNER" in
    # Only the approved MCP servers (none by default), in a file readable by this user only, named by its
    # path: a definition can hold a token. The file goes when the subshell ends or is stopped.
    claude)
      local cfg="" tp="" got ms=0
      trap 'rm -f "$cfg"' EXIT
      # On a signal: the file goes at once (the tool read it when it started), then the tool is waited for, so
      # one that ignores TERM keeps the run alive until a time limit's KILL ends the whole group.
      trap 'rm -f "$cfg"; [[ -z "$tp" ]] || { kill -TERM "$tp" 2>/dev/null; wait "$tp" 2>/dev/null; }; exit 143' TERM INT HUP
      got="$(node "$LIBJS" mcp-config "$HOME/.claude.json" "$CABINET_RUN_MCP_SERVERS" 2>/dev/null)" || ms=$?
      if ((ms == 3)); then
        echo "CABINET_RUN_MCP_SERVERS names $(shown "$got"), which is not configured in ~/.claude.json: no agent was started. Add it to Claude Code, or take it off the list" >&2; exit 2
      elif ((ms)) || [[ "$got" != /* ]]; then
        echo "~/.claude.json could not be read for CABINET_RUN_MCP_SERVERS: no agent was started. Fix the file, or take the list off" >&2; exit 2
      fi
      cfg="$got"
      # The prompt before --mcp-config: Claude Code reads every word after that option as another config file.
      claude -p --agent "$AGENT" --permission-mode auto --output-format json ${mo[@]+"${mo[@]}"} ${eo[@]+"${eo[@]}"} "$prompt" --strict-mcp-config --mcp-config "$cfg" & tp=$!
      wait "$tp" ;;
    codex)    codex exec --json ${mo[@]+"${mo[@]}"} "$as_role" ;;
    # Headless agy denies what it cannot ask (--mode auto needs a plan that has it); skipping the
    # prompts keeps its deny rules, as the owner saw with a denied command (docs/guardrails.md).
    antigravity) agy ${mo[@]+"${mo[@]}"} ${eo[@]+"${eo[@]}"} -p "$as_role" --output-format json --dangerously-skip-permissions ;;
    # Only the approved MCP servers: an empty value loads none.
    qwen)     qwen --approval-mode auto -o json --allowed-mcp-server-names "$CABINET_RUN_MCP_SERVERS" ${mo[@]+"${mo[@]}"} "$as_role" ;;
    grok)     grok ${mo[@]+"${mo[@]}"} ${eo[@]+"${eo[@]}"} -p "$as_role" --permission-mode auto --output-format json ;;
    opencode) opencode run --format json ${mo[@]+"${mo[@]}"} "$as_role" ;;
    # --force lets print mode write files (the brief); deny rules are the guardrail. Never --approve-mcps.
    cursor)   "$(cursor_bin || echo cursor-agent)" -p --force --output-format json ${mo[@]+"${mo[@]}"} "$as_role" ;;
  esac ) > "$rout" & sp=$!
  wait "$sp" || st=$?
  trap - TERM INT HUP
  spend_report "$rout" "$model" "$effort"; rm -f "$rout"; return "$st"
}

# Claude Code keeps per-folder memory under the folder's path with every non-alphanumeric as "-".
# One dash per character, whatever the locale (launchd runs without one).
claude_slug() {   # plain ASCII in bash; anything else through node, one character at a time
  if [[ "$1" =~ ^[\ -~]*$ ]]; then printf '%s' "${1//[^A-Za-z0-9]/-}"; else node "$LIBJS" slug "$1"; fi
}
CLAUDE_SLUG="$(claude_slug "$WS")"

# A workspace inside a project (cabinet init --inside) has the project as the folder above.
# An inside the disk does not confirm (inside_ok, platform.sh) is read as new; LAYOUT_NOTE then says so.
CABINET_LAYOUT="${CABINET_LAYOUT:-new}" LAYOUT_NOTE=""
if [[ "$CABINET_LAYOUT" == inside ]] && ! inside_ok "$WS"; then
  CABINET_LAYOUT=new
  LAYOUT_NOTE="cabinet.env says layout inside, but this is not a cabinet/ folder in a project with git, so it is read as new: a repo outside the workspace folder is not used"
fi
CABINET_VISIBILITY="${CABINET_VISIBILITY:-}"
HOST=""; [[ "$CABINET_LAYOUT" == inside ]] && HOST="$(cd "$WS/.." && pwd -P)"

# repos.tsv rows as "name url files link path", skipping comments and blanks.
# path is where the repo lives: absolute, ~/..., or relative to the workspace (default: its name).
# Windows line endings are tolerated; a row without tabs is skipped, and so is a
# name that is not a plain folder name (it becomes part of paths in local/ and backups).
# The local-only files (third column, space separated) keep only plain paths inside the repo: not empty,
# not starting with / or ~, parts joined by single /, none . or .., no * ? [ ] \ or control character.
# Each other entry is skipped with a line on stderr, so snapshot and bootstrap never copy outside.
# The same test as inside-file in lib.js (a job's RESULT): change both together.
repos() {
  [[ -f "$WS/repos.tsv" ]] || return 0
  LC_ALL=C awk -F'\t' -v OFS='\t' '{ sub(/\r$/, "") } !/^#/ && NF >= 2 {
    # The name is shown with each control character as ?: the row is skipped, so the name is only quoted.
    if ($1 !~ /^[A-Za-z0-9._-]+$/ || $1 == "." || $1 == "..") { n = $1; gsub(/[[:cntrl:]]/, "?", n); print "repos.tsv: skipped the row named \"" n "\" (not a plain folder name)" > "/dev/stderr"; next }
    if ($3 != "" && $3 != "-") {
      k = split($3, e, " "); keep = ""
      for (i = 1; i <= k; i++) {
        ok = e[i] !~ /^[\/~]/ && e[i] !~ /[][*?\\[:cntrl:]]/ && e[i] !~ /\/\// && e[i] !~ /\/$/ && e[i] !~ /(^|\/)\.\.?(\/|$)/
        if (ok) keep = keep (keep == "" ? "" : " ") e[i]
        else { n = e[i]; gsub(/[[:cntrl:]]/, "?", n); print "repos.tsv: " $1 ": skipped the local-only file \"" n "\" (not a plain path inside the repo)" > "/dev/stderr" }
      }
      $3 = keep
    }
    if ($3 == "") $3 = "-"; if ($4 == "") $4 = "no"; if ($5 == "") $5 = $1; print $1, $2, $3, $4, $5 }' "$WS/repos.tsv"
}
# Where the workspace's pre-commit hook goes, or "none" when the workspace has no git of its
# own (a shared cabinet/ inside a project). The common dir, so it is right in a worktree too.
secrets_hook() {
  local top; top="$(cd "$(git -C "$WS" rev-parse --show-toplevel 2>/dev/null || echo /nonexistent)" 2>/dev/null && pwd -P || true)"
  [[ "$top" == "$WS" ]] || { echo none; return 0; }
  echo "$(git -C "$WS" rev-parse --path-format=absolute --git-common-dir)/hooks/pre-commit"
}
# The hooks bootstrap gives the pass-through stub in the global hooks folder, and the doctor checks:
# one list for both. Not push-to-checkout or fsmonitor-watchman: git changes its behavior when those merely exist.
PASSTHROUGH_HOOKS="applypatch-msg pre-applypatch post-applypatch pre-commit pre-merge-commit commit-msg post-commit post-checkout post-merge post-rewrite pre-auto-gc reference-transaction post-index-change sendemail-validate"
# Where bootstrap places the MCP gate, whatever core.hooksPath says, and the matcher of its Claude Code entry: read by
# bootstrap and the doctor alike.
MCP_GATE="$HOME/.config/git/hooks/cabinet-mcp-gate.js" MCP_MATCHER='mcp__.*'
# Every file bootstrap places in the global hooks folder: the stubs, the kit's own hooks and their helpers.
# Antigravity's write_file denies name each one (agy_rules), since its rules hold on an exact path only: a file
# bootstrap starts placing there is added here in the same change, so it gets its deny.
KIT_HOOK_FILES="$PASSTHROUGH_HOOKS pre-push prepare-commit-msg pre-rebase cabinet-push-gate.js cabinet-mcp-gate.js"
# The SHA-256 of each released copy of guardrails/pre-commit-secrets that is not the current one: bootstrap
# replaces them, the doctor names them. 0.1.0 to 0.5.0 shipped one copy, which let a commit through when
# bin/secret.sh could not run. Add the current one's here when the hook changes in a release.
SECRETS_HOOK_RELEASED="9753cbfdb7be731658233a293c990627c970b911654d542b591ce3f3e0c54024"
repo_dir() { case "$1" in /*) echo "$1" ;; "~/"*) echo "$HOME/${1#"~/"}" ;; *) echo "$WS/$1" ;; esac; }
# linked <root> <path inside it>: true when a part of the path that exists is a symlink, so a copy, a
# placed file or a read there could leave the root. Snapshot, bootstrap and the doctor check both sides of
# each local-only file with it (a path from repos, already plain). Folders made after it are real ones.
linked() {
  local p="$1" rest="$2"
  while [[ -n "$rest" ]]; do
    p="$p/${rest%%/*}"
    [[ "$rest" == */* ]] && rest="${rest#*/}" || rest=""
    [[ -L "$p" ]] && return 0
    [[ -e "$p" ]] || return 1
  done
  return 1
}

# Sessions (bin/session.sh): each is a git worktree of a repo at $SESSIONS/<repo>/<name>/, on the branch
# session/<name>. sessions_of <repo name> <repo folder>: "<name>\t<folder>\t<branch>" for each, one whose
# folder is gone included (git keeps it until a prune), found the way git lists worktrees.
SESSIONS="$WS/sessions"
sessions_of() {
  [[ -e "$2/.git" ]] || return 0
  git -C "$2" worktree list --porcelain 2>/dev/null | awk -v pre="$SESSIONS/$1/" '
    function flush() { n = substr(p, length(pre) + 1); if (index(p, pre) == 1 && n != "" && n !~ /\//) print n "\t" p "\t" b; p = ""; b = "" }
    /^worktree / { flush(); p = substr($0, 10); next }
    /^branch refs\/heads\// { b = substr($0, 19) }
    END { flush() }'
}

# projects_root: the owner's projects folder, resolved (docs/layouts.md "Where a repo may live"): the workspace
# in the around and new layouts, the project around it in inside, and in beside the folder of the first row
# repos prints (the project cabinet init --beside lists first), cloned or not, only while it sits directly in
# the folder that holds the workspace, since a commit can change that row; otherwise nothing. Worked out on
# every call, never cached: a repo bootstrap has just cloned can bring a link that a later row goes through.
projects_root() {
  local p w name url files link path=""
  w="$(abspath "$WS")"
  case "$CABINET_LAYOUT" in
    inside) printf '%s' "$HOST" ;;
    beside) IFS=$'\t' read -r name url files link path < <(repos 2>/dev/null) || true
      [[ -n "$path" ]] || return 0
      p="$(abspath "$(repo_dir "$path")")"
      [[ "$p" == / || "${p%/*}" != "${w%/*}" ]] || printf '%s' "$p" ;;
    *) printf '%s' "$w" ;;
  esac
}
# projects_dir: projects_root as a folder without git needs it (no_git, the only caller): in beside only while
# it holds a .git, and nothing when it is /, the home folder or a folder holding it, so no folder is inside.
projects_dir() {
  local p h
  p="$(projects_root)" h="$(abspath "$HOME")"
  [[ "$CABINET_LAYOUT" != beside || -e "$p/.git" ]] || return 0
  [[ -z "$p" || "$p" == / || "$h" == "$p" || "$h" == "$p"/* ]] || printf '%s' "$p"
}
# no_git <folder> <clone URL>: 0 for a project folder without git: the folder is there with no .git, and
# holds anything at all, or its URL is -, or its URL is a local path to the folder itself, both resolved
# (cabinet repo add <path> writes that; a folder never clones into itself); and it is strictly inside the
# projects folder (projects_dir) and neither is nor holds the home folder or the workspace, all compared
# resolved. 2 for a folder of that shape that is not, which gets nothing (row_refused, below); 1 for anything
# else, a missing folder or one with a .git (no commits included). Under set -e, a caller that reads 2 asks it as no_git ... || rc=$?. The one test bootstrap,
# the doctor, repo, session, push-check, backup and handoff record ask (docs/layouts.md, "Folders without git").
no_git() {
  local d="$1" u="$2" a p h w
  [[ -d "$d" && ! -e "$d/.git" ]] || return 1
  if [[ -z "$(ls -A "$d" 2>/dev/null)" && "$u" != - ]]; then
    case "$u" in /*|"~/"*) ;; ./*|../*) u="$WS/$u" ;; *) return 1 ;; esac
    [[ "$(abspath "$u")" == "$(abspath "$d")" ]] || return 1
  fi
  a="$(abspath "$d")" p="$(projects_dir)" h="$(abspath "$HOME")" w="$(abspath "$WS")"
  [[ -n "$p" && "$a" == "$p"/* && "$h" != "$a" && "$h" != "$a"/* && "$w" != "$a" && "$w" != "$a"/* ]] || return 2
}

# git_part <path>: true when a part of the path is .git, in any case (macOS folders usually ignore case).
git_part() { [[ "/$1/" == */.[gG][iI][tT]/* ]]; }
# row_refused <name> <path column> <clone URL> <local-only files>: prints why a row of repos.tsv is not used
# and returns 0; prints nothing and returns 1 for a row that is. A teammate's commit can change repos.tsv or
# bring a symlink, so a row's folder is used only when it is the projects folder (projects_root) or inside it,
# or, in beside, strictly inside the workspace, compared resolved, whether or not it exists yet; it is not a
# symlink itself; and neither its path, its name (a part of local/<name>/) nor a local-only file has a .git
# part. Every command that writes to, copies from or archives a row's folder asks this just before it does:
# bootstrap, repo snapshot, session start, backup, the doctor and config --repo. Readers do not (handoff list,
# push-check, the push gate), so a refused row stays guarded. docs/layouts.md, "Where a repo may live".
row_refused() {
  local name="$1" path="$2" url="$3" files="$4" d a r w rc=0 in=0
  d="$(repo_dir "$path")"; a="$(abspath "$d")"
  if git_part "$name" || git_part "$path" || git_part "$a"; then echo "a .git part in its path"; return 0; fi
  # -L on app/ or app/. looks through the link, so those endings come off first.
  while [[ "$d" == */ || "$d" == */. ]]; do d="${d%.}"; d="${d%/}"; done
  if [[ -n "$d" && -L "$d" ]]; then echo "a symlinked folder (list the real folder)"; return 0; fi
  r="$(projects_root)" w="$(abspath "$WS")"
  [[ -n "$r" && ( "$a" == "$r" || "$a" == "${r%/}"/* ) ]] && in=1
  [[ "$CABINET_LAYOUT" == beside && "$a" == "${w%/}"/* ]] && in=1
  no_git "$d" "$url" || rc=$?
  if ((in == 0 || rc == 2)); then echo "outside the projects folder (move it inside)"; return 0; fi
  # The files are plain paths split by spaces (repos), so one test over all their parts is enough.
  if git_part "${files// //}"; then echo "a .git part in a local-only file"; return 0; fi
  return 1
}

# The folders the workspace holds data in: itself, its repos, and the project around it.
data_dirs() {
  local name url files link path d
  { echo "$WS"; [[ -n "$HOST" ]] && echo "$HOST"
    while IFS=$'\t' read -r name url files link path; do repo_dir "$path"; done < <(repos 2>/dev/null)
  } | while IFS= read -r d; do abspath "$d"; echo; done | awk '!seen[$0]++'
}

has() { [[ "$2" != *" "* && " $1 " == *" $2 "* ]]; }   # has "<words>" <word>: one word, so "a b" is never in "a b c"

# The kit's builder roles. Each is built when it owns a repo in the team table of AGENTS.md,
# so the table is the one record of who builds what; CABINET_ROLES holds the other roles.
BUILDERS="backend web mobile infrastructure"
ROLES_OPTIONAL="brand-designer dba code-reviewer auditor"   # kit roles a project turns on (ROLES_OPT in bin/cabinet)
builders() {
  awk -F'|' '/^## / {on = ($0 ~ /^## The team/)} on && NF >= 4 && $2 ~ /`/ {o = $4; gsub(/^ +| +$/, "", o); print o}' "$WS/AGENTS.md" 2>/dev/null \
    | while IFS= read -r o; do has "$BUILDERS" "$o" && ! has "$CABINET_ROLES" "$o" && echo "$o"; done | awk '!seen[$0]++' | tr '\n' ' ' | sed 's/ $//'
}
# The team's words, split with globbing off: a * or ../x from cabinet.env is never matched against files.
# team_roles: those that are role names; bad_roles: the others, one per line, which everything skips.
role_words() { ( set -f; for w in $CABINET_ROLES $(builders); do printf '%s\n' "$w"; done ) }
team_roles() { local w out=""; while IFS= read -r w; do role_ok "$w" && out+="${out:+ }$w"; done < <(role_words); echo "$out"; }
bad_roles() { local w; while IFS= read -r w; do role_ok "$w" || printf '%s\n' "$w"; done < <(role_words); return 0; }
# team_rows: "<area>\t<owner>" for each row of the team table in AGENTS.md whose area is in backticks
# (a repo or a path), without the backticks or a trailing /.
team_rows() {
  awk -F'|' '/^## / {on = ($0 ~ /^## The team/)} on && NF >= 4 && $2 ~ /`/ {
      a = $2; o = $4; gsub(/[ `]/, "", a); sub(/\/$/, "", a); gsub(/^ +| +$/, "", o); if (a != "" && o != "") print a "\t" o
    }' "$WS/AGENTS.md" 2>/dev/null
}
# owner_of <path>: the owner of the most specific area in the team table that holds the path, or
# nothing (CABINET.md, "Ownership": the most specific row wins).
owner_of() {
  local p="${1%/}" a o best="" who=""
  while IFS=$'\t' read -r a o; do
    if [[ "$p" == "$a" || "$p" == "$a/"* ]] && (( ${#a} > ${#best} )); then best="$a" who="$o"; fi
  done < <(team_rows)
  printf '%s' "$who"
}
# role_team <role> <Field>: a line of the "## Team" section of roles/<role>.md ("- Reports to: qa"),
# the value only, or nothing (.cabinet/rules/seats.md, "Sub-teams").
role_team() {
  awk -v f="- $2:" '/^## / {t = ($0 == "## Team"); next} t && index($0, f) == 1 { sub(/^- [^:]*: */, ""); gsub(/`/, ""); print; exit }' "$WS/roles/$1.md" 2>/dev/null || true
}
# delegates: "<role>\t<lead>\t<covers, comma separated>\t<trial until>" for each role on the team that
# reports to a lead and covers work for it: its verdicts count for its lead's on that work.
delegates() {
  local r lead cov
  for r in $(team_roles); do
    lead="$(role_team "$r" "Reports to")"; cov="$(role_team "$r" "Covers")"
    [[ -n "$lead" && -n "$cov" ]] || continue
    printf '%s\t%s\t%s\t%s\n' "$r" "$lead" "$(printf '%s' "$cov" | tr -d ' ' | tr '[:upper:]' '[:lower:]')" "$(role_team "$r" "Trial until")"
  done
}
# spec_areas <spec file>: the areas its front matter names, lower case, one per line (readiness, and the
# tier handoff add proposes). One area per comma, kept whole: a name can have spaces.
spec_areas() {
  awk '/^---$/ { f++; next } f == 1 && /^areas:/ {
      sub(/^areas: *\[?/, ""); sub(/\].*$/, ""); sub(/ *#.*$/, ""); k = split($0, x, ",")
      for (i = 1; i <= k; i++) { gsub(/^[ \t]+|[ \t]+$/, "", x[i]); if (x[i] != "") print tolower(x[i]) }
      exit }' "$1"
}
# readiness: {"<ID>": {verdicts, needs, missing, blocking, stale, ready, unread_verdicts}} for every
# entry. Needed: each reviewer the entry is addressed to, and for code (from a builder, or a verdict
# that names commits) qa, security and code-reviewer, with design-lead for a web or mobile builder,
# each when on the team. The work's commits are every commit a verdict names; a PASS counts only when
# it covers them all, so a fix after a PASS needs that reviewer again.
readiness() {
  local names builds ui n o
  names="$(repos 2>/dev/null | cut -f1 | tr '\n' ' ')"
  builds="$names $BUILDERS" ui="web mobile"
  while IFS=$'\t' read -r n o; do
    has "$names" "$n" || continue
    builds+=" $o"; [[ "$o" == web || "$o" == mobile ]] && ui+=" $n"
  done < <(team_rows)
  local -a arch
  arch=(); for n in "$WS"/handoffs/archive-*.md; do [[ -f "$n" ]] && arch+=("$n"); done
  # Critical areas, only when the project declares any: each named in the specs, and the areas the
  # commits of open entries' verdicts change, and those of each word on a "- Status: done" line that is 7
  # to 40 hex characters not joined to a letter, digit or - (buildCommits' rule: an ID or a date is never
  # one, and a word that is no commit gives no row).
  local areas="" touch="" sareas="" c a
  areas="$(critical_areas)"
  if [[ -n "$areas" ]]; then
    for c in $( { grep -hoE '^- Verdict: [a-z0-9-]+ [A-Z]+ [0-9-]+ [0-9a-f]+(,[0-9a-f]+)*' "$WS/HANDOFFS.md" 2>/dev/null | awk '{ print $NF }' | tr ',' '\n'
        grep -h '^- Status: done' "$WS/HANDOFFS.md" 2>/dev/null | tr -c '0-9A-Za-z-' '\n' | grep -xE '[0-9a-f]{7,40}'; } | sort -u); do
      while IFS= read -r a; do [[ -n "$a" ]] && touch+="$c"$'\t'"$a"$'\n'; done < <(areas_hit "$c")
    done
    for n in "$WS"/specs/*.md; do
      [[ -f "$n" ]] || continue
      while IFS= read -r c; do sareas+="specs/${n##*/}"$'\t'"$c"$'\n'; done < <(spec_areas "$n")
    done
  fi
  REPODIRS="$(repo_dirs)" WSDIR="$WS" TEAM="$(team_roles)" BUILDS="$builds" UI="$ui" DELEGATES="$(delegates)" AREAS="$areas" TOUCH="$touch" SAREAS="$sareas" node "$LIBJS" readiness "$SPEND" "$WS/HANDOFFS.md" ${arch[@]+"${arch[@]}"}
}
# repo_dirs: each repo's main folder, one per line, where the branch the owner pushes is checked out
# (readiness, and build_commits; sessions: lib.js readiness).
repo_dirs() { local name url files link path; while IFS=$'\t' read -r name url files link path; do printf '%s\n' "$(repo_dir "$path")"; done < <(repos 2>/dev/null); }
# agy_rules <guardrails folder>: Antigravity's rules for this machine (agy-rules in lib.js), as bootstrap merges them
# and the doctor checks them: the shell rules, the MCP denies, the file and read denies with HOME written out, and a
# write_file for each of KIT_HOOK_FILES and for the .git/config of the workspace and each repo it lists. A path left
# out is said on stderr; exit 1 when a rules file cannot be read.
agy_rules() {
  local h d
  local a=()
  for h in $KIT_HOOK_FILES; do a+=(--hook "$HOME/.config/git/hooks/$h"); done
  while IFS= read -r d; do a+=("$d"); done < <(printf '%s\n' "$WS"; repo_dirs)
  node "$LIBJS" agy-rules "$1/agy-permissions.json" "$1/agy-tools.json" "${a[@]}"
}
# build_commits <ID> [workspace]: the commits a build's status line names, and the ones no ready open review
# of it covers, as {"named": [...], "uncovered": [...]}, with readiness's JSON on stdin (lib.js build-commits).
# With workspace (work for a role that is not a builder), the workspace's commits count too, and the output
# gains "workspace": the named commits that are the workspace's.
build_commits() {
  local n dirs; local -a arch
  arch=(); for n in "$WS"/handoffs/archive-*.md; do [[ -f "$n" ]] && arch+=("$n"); done
  dirs="$(repo_dirs)"
  if [[ "${2:-}" == workspace ]]; then
    REPODIRS="$WS"$'\n'"$dirs" WSDIR="$WS" node "$LIBJS" build-commits "$1" "$WS/HANDOFFS.md" ${arch[@]+"${arch[@]}"}
  else
    REPODIRS="$dirs" WSDIR="" node "$LIBJS" build-commits "$1" "$WS/HANDOFFS.md" ${arch[@]+"${arch[@]}"}
  fi
}
# builds_repos <name>: true when the name is a repo in repos.tsv, a kit builder, or the owning agent of
# a repo in the team table: whoever it is, work sent to it is built (.cabinet/rules/ready-to-build.md).
builds_repos() {
  local n=$1 names
  names="$(repos 2>/dev/null | cut -f1 | tr '\n' ' ')"
  has "$names $BUILDERS" "$n" && return 0
  grep -qxF -- "$n" < <(awk -F'|' -v names=" $names " '/^## / {on = ($0 ~ /^## The team/)} on && NF >= 4 {
      a = $2; o = $4; gsub(/[ `]/, "", a); gsub(/^ +| +$/, "", o); if (index(names, " " a " ")) print o
    }' "$WS/AGENTS.md" 2>/dev/null)
}
# builds_git <name>: true when work sent to the name has commits to name (record --commits none): a repo in
# repos.tsv that is not a folder without git (no_git), a role owning a team-table repo that is not one, or a
# name that builds (builds_repos) and owns no team-table repo at all, a kit builder included. A repo not on
# this machine counts as git, and so does a team-table repo with no row in repos.tsv (security S2), other
# than a workspace folder such as specs/.
builds_git() {
  local n=$1 name url files link path a o mine="" owns=0 names
  builds_repos "$n" || return 1
  while IFS=$'\t' read -r a o; do [[ "$o" == "$n" ]] && mine+=" $a"; done < <(team_rows)
  names="$(repos 2>/dev/null | cut -f1 | tr '\n' ' ')"
  for a in $mine; do has "$names" "$a" || [[ -d "$WS/$a" && ! -e "$WS/$a/.git" ]] || return 0; done   # a workspace area is not a repo
  while IFS=$'\t' read -r name url files link path; do
    [[ "$name" == "$n" ]] || has "$mine" "$name" || continue
    owns=1
    no_git "$(repo_dir "$path")" "$url" || return 0
  done < <(repos 2>/dev/null)
  ((owns == 0))
}
# run_result: from a run's output on stdin, the line that says how it ended (Stopped, Paused, ready to
# push, or done for work with nothing to push), or nothing; for handoff run --scheduled and spec run.
run_result() { grep -E '^(Stopped|Paused|.* is ready to push|H-[0-9]+-[0-9]+ is done[:;])' | tail -1; }
# Run estimates (lib.js estimate): worked out from the log folder each time one is shown; nothing is stored,
# and a failure here prints nothing and never stops a run. A run's log gains "run started" before its first
# step and "<role> took <D>" after each; an Expected line goes into the log as it is, with no "=== ", so it is
# never read as a step. The run's start is RUN_T0, set by the run.
estimate() { node "$LIBJS" estimate "$WS" "$LOGDIR" "$@" 2>/dev/null || true; }
# est_begin <log> <small|spec|specrun>: once per run, before its first step: "run started" logged and the run's
# Expected line printed.
est_begin() { [[ -z "${EST_BEGUN:-}" ]] || return 0; EST_BEGUN=1; echo "=== $(date '+%F %T') run started" >>"$1"; estimate run "$2" "$CABINET_JOB_TIMEOUT"; }
# est_step <log, or empty in a dry run> <small|spec> <start> <step line>: the step's Expected line, printed and logged.
est_step() { local x; x="$(estimate step "$2" "$CABINET_JOB_TIMEOUT" "$3" "$4")"; [[ -n "$x" ]] || return 0; printf '%s\n' "$x"; [[ -z "$1" ]] || printf '%s\n' "$x" >>"$1"; }
# est_took <log> <role> <start>: after a step, "  took <D>" printed and "<role> took <D>" logged.
est_took() { local d; d="$(estimate took "$3")"; echo "  took $d"; echo "=== $(date '+%F %T') $2 took $d" >>"$1"; }
# run_time <line> <start>: the run's last line ending " Run time: <D>.", after a "." added when it has none.
run_time() { local l="$1"; [[ "$l" == *. ]] || l="$l."; printf '%s Run time: %s.' "$l" "$(estimate took "$2")"; }
# guarded_paths: "<repo>\t<path>" for every path a small task must not touch: the files contracts live
# in ("Source of truth" in the contracts table of AGENTS.md) and the paths under "Hard to undo", each
# written as `<repo>/<path>`.
guarded_paths() {
  awk -F'|' '/^## / {c = ($0 ~ /^## Contracts/); h = ($0 ~ /^## Hard to undo/); next}
    c && NF >= 5 {print $4} h && /^- / {print}' "$WS/AGENTS.md" 2>/dev/null \
    | grep -o '`[A-Za-z0-9._-]*/[^`[:space:]]*`' | tr -d '`' | sed 's#/#\t#' || true
}
# hard_paths: "<repo>\t<path>" for each path under "Hard to undo" only: a change there needs a way back.
hard_paths() {
  awk '/^## / {h = ($0 ~ /^## Hard to undo/); next} h && /^- /' "$WS/AGENTS.md" 2>/dev/null \
    | grep -o '`[A-Za-z0-9._-]*/[^`[:space:]]*`' | tr -d '`' | sed 's#/#\t#' || true
}
# hard_hit <hash,...>: the first file the commits change under a "Hard to undo" path, as <repo>/<file>.
hard_hit() {
  local touched gr gp r f
  touched="$(commit_files "$1")"
  while IFS=$'\t' read -r gr gp; do
    [[ -n "$gr" ]] || continue
    while IFS=$'\t' read -r r f; do
      [[ "$r" == "$gr" && ( "$f" == "$gp" || "$f" == "${gp%/}/"* ) ]] && { echo "$r/$f"; return 0; }
    done <<<"$touched"
  done < <(hard_paths)
  return 0
}
# commit_files <hash,...>: "<repo>\t<file>" for every file the commits change, each commit found in
# the workspace ("workspace") or a repo on this machine; "?\t<hash>" for one found nowhere. A commit
# belongs to the first of them with a local branch that contains it, so a copy fetched elsewhere does
# not take it; with no branch anywhere (a detached commit), to the first that has the object. A merge
# lists what it changes against its first parent: what it brought in.
commit_files() {
  local c name url files link path d found t=$'\t'
  local -a dirs
  dirs=("workspace$t$WS")
  while IFS=$'\t' read -r name url files link path; do dirs+=("$name$t$(repo_dir "$path")"); done < <(repos 2>/dev/null)
  for c in ${1//,/ }; do
    found=""
    for d in "${dirs[@]}"; do
      git -C "${d#*$t}" cat-file -e "$c^{commit}" 2>/dev/null || continue
      [[ -n "$found" ]] || found="$d"
      [[ -n "$(git -C "${d#*$t}" for-each-ref --count=1 --contains "$c" refs/heads 2>/dev/null)" ]] && { found="$d"; break; }
    done
    if [[ -n "$found" ]]; then
      git -C "${found#*$t}" diff-tree --root --no-commit-id --name-only -r -m --first-parent "$c" | sed "s#^#${found%%$t*}$t#"
    else printf '?\t%s\n' "$c"; fi
  done
  return 0
}
# critical_areas: "<area>\t<paths>\t<reviewers>\t<evidence>\t<check>" for each row of "Critical areas"
# in AGENTS.md: paths as <repo>/<path> and reviewers space separated, the check a command in tools/ or
# empty (.cabinet/rules/reviews.md, "Critical areas").
critical_areas() {
  awk -F'|' '/^## / {on = ($0 == "## Critical areas"); next} on && NF >= 7 {
      for (i = 2; i <= 6; i++) { gsub(/^ +| +$/, "", $i) }
      a = tolower($2); if (a == "" || a == "area" || a ~ /^-+$/ || a ~ /^none/) next
      p = ""; s = $3; while (match(s, /`[^`]+`/)) { p = p " " substr(s, RSTART + 1, RLENGTH - 2); s = substr(s, RSTART + RLENGTH) }
      r = tolower($4); gsub(/[`,]/, " ", r); gsub(/ +/, " ", r); gsub(/^ | $/, "", r)
      c = $6; gsub(/`/, "", c); if (tolower(c) ~ /^(none|-)?$/) c = ""
      print a "\t" substr(p, 2) "\t" r "\t" $5 "\t" c
    }' "$WS/AGENTS.md" 2>/dev/null
}
# areas_hit <hash,...>: the critical areas the commits change, one per line.
areas_hit() {
  local a p r e c x f files
  files="$(commit_files "$1" | awk -F'\t' '$1 != "?" { print $1 "/" $2 }')"
  while IFS=$'\t' read -r a p r e c; do
    for x in $p; do
      while IFS= read -r f; do [[ -n "$f" && ( "$f" == "${x%/}" || "$f" == "${x%/}/"* ) ]] && { echo "$a"; continue 3; }; done <<<"$files"
    done
  done < <(critical_areas)
  return 0   # the loop's last test is no failure (pipefail would make it one)
}
# small_problems <hash,...>: why commits are not a small task, or nothing: they must sit in one repo on
# this machine (the workspace counts as "workspace") and touch no guarded path.
small_problems() {
  local in="" touched gr gp f name
  touched="$(commit_files "$1")"
  name="$(awk -F'\t' '$1 == "?" { print $2; exit }' <<<"$touched")"
  [[ -z "$name" ]] || { echo "commit $name is in no repo on this machine"; return 0; }
  in="$(cut -f1 <<<"$touched" | sort -u | paste -sd ' ' -)"
  [[ "$in" != *" "* ]] || { echo "its commits span more than one repo ($in)"; return 0; }
  while IFS=$'\t' read -r gr gp; do
    [[ -n "$gr" && "$gr" == "$in" ]] || continue
    while IFS=$'\t' read -r name f; do
      [[ "$f" == "$gp" || "$f" == "${gp%/}/"* ]] && { echo "it changes $gr/$f, which a contract or the \"Hard to undo\" list in AGENTS.md names"; return 0; }
    done <<<"$touched"
  done < <(guarded_paths)
  return 0
}
# The builder a repo most looks like, from the files at its top (package.json is read as data only).
builder_for() {
  local d=$1 deps=""
  [[ -f "$d/package.json" ]] && deps="$(json -r '[...Object.keys($.dependencies ?? {}), ...Object.keys($.devDependencies ?? {})].join(" ")' "$d/package.json" 2>/dev/null)"
  if [[ -d "$d/ios" || -d "$d/android" || -f "$d/pubspec.yaml" ]] || ls -d "$d"/*.xcodeproj >/dev/null 2>&1 || has "$deps" react-native || has "$deps" expo; then echo mobile
  elif ls "$d"/*.tf >/dev/null 2>&1 || [[ -d "$d/terraform" || -f "$d/Pulumi.yaml" || -f "$d/Chart.yaml" || -f "$d/cdk.json" ]]; then echo infrastructure
  elif has "$deps" react || has "$deps" next || has "$deps" vue || has "$deps" svelte || has "$deps" @angular/core || has "$deps" astro || has "$deps" nuxt || [[ -f "$d/index.html" ]]; then echo web
  else echo backend; fi
}

# The Cursor CLI: `cursor-agent`, or an `agent` that really is Cursor's (the name is generic).
cursor_bin() {
  local b
  b="$(command -v cursor-agent 2>/dev/null)" && { echo "$b"; return 0; }
  b="$(command -v agent 2>/dev/null)" || return 1
  [[ "$(readlink -f "$b" 2>/dev/null || echo "$b")" == *[Cc]ursor* ]] && echo "$b"
}

# The program CABINET_RUNNER starts, by name: one mapping for bootstrap, the doctor and job_path. A custom runner's
# is the first word of CABINET_RUNNER_CMD, Cursor's the name cursor_bin finds, Antigravity's agy.
runner_prog() {
  case "$CABINET_RUNNER" in
    custom) printf '%s' "${CABINET_RUNNER_CMD%% *}" ;;
    cursor) basename "$(cursor_bin || echo cursor-agent)" ;;
    antigravity) printf agy ;;
    *) printf '%s' "$CABINET_RUNNER" ;;
  esac
}

# mine <schedule file>: the schedule runs a script of this workspace.
mine() { [[ "$(sched_ws "$1")" == "$WS" ]]; }

# PATH for scheduled jobs: the usual places plus wherever this machine keeps the
# runner, node (for tools that are node scripts) and the kit's own tools.
# Never a folder of the workspace, its project or any node_modules (path_ok, platform.sh), even when it comes first on
# this PATH (npx puts one there): a commit could place a node in it, which would run before the check of the
# kit files. The next folder on PATH that holds the program is taken.
job_path() {
  local p="" t d root; root="$(projects_root)"
  safe_dir() { path_ok "$1" && kit_outside "$1" "$root"; }
  for d in "$HOME/.local/bin" "$HOME/.bun/bin" /opt/homebrew/bin /usr/local/bin /usr/bin /bin; do
    safe_dir "$d" && p+="${p:+:}$d"
  done
  for t in "$(runner_prog)" node git openssl; do
    [[ -n "$t" ]] || continue
    while IFS= read -r d; do
      [[ "$d" == /* ]] && d="$(dirname "$d")" && safe_dir "$d" || continue
      [[ ":$p:" == *":$d:"* ]] || p="$d:$p"
      break
    done < <(hash -r; type -aP "$t" 2>/dev/null)   # hash -r: bash 3.2 lists only the one it has run
  done
  printf '%s' "$p"
}

# The installed kit, which checks the workspace's kit files before a scheduled run (SCHED_LINE, platform.sh).
# kit_outside <folder> [<projects folder>]: true when it is not in the workspace nor in its projects folder.
kit_outside() {
  local r="${2-$(projects_root)}"
  ! under_disk "$1" "$WS" && { [[ -z "$r" ]] || ! under_disk "$1" "$r"; }
}
# kit_why <kit's folder, resolved>: why a schedule cannot use this kit, or 1 when it can.
kit_why() {
  local p n=""
  # An npm whose global folder is there would install the next one to the same place.
  [[ "$1" != */lib/node_modules/* ]] || n=" (if that is npm's global folder, choose one outside it first: npm config set prefix <folder>)"
  if ! kit_outside "$1"; then echo "inside this workspace or its project$n"
  elif p="$(project_copy "$1")"; then echo "in the git repo $p, which a commit can change$n"
  elif [[ "$1/" == */_npx/* ]]; then echo "in npx's cache, which npm clears"
  elif ! grep -qF '"kit-check"' "$1/scripts/lib.js" 2>/dev/null; then echo "too old to check the kit files"
  else return 1; fi
}
# installed_kit [<version>]: finds the package of the cabinet command: the copy that was called (CABINET_KIT, set
# by bin/cabinet), then each cabinet on PATH, links followed, then the one this workspace's schedules name (a
# version manager's cabinet on PATH is a wrapper, not the kit); with a version, only a kit of exactly that one.
# Sets KIT_FOUND, or returns 1; KIT_SKIPPED holds a line for each kit passed over, and why.
KIT_FOUND="" KIT_SKIPPED=""
installed_kit() {
  local c f k why seen=$'\n'
  KIT_FOUND="" KIT_SKIPPED=""
  while IFS= read -r c; do
    [[ -n "$c" ]] && k="$(cd "$(dirname "$(readlink -f "$c" 2>/dev/null || echo "$c")")/.." 2>/dev/null && pwd -P)" || continue
    [[ -f "$k/scripts/lib.js" && -f "$k/core/kit-files" && "$seen" != *$'\n'"$k"$'\n'* ]] || continue   # a version manager's wrapper is no kit
    seen+="$k"$'\n'
    if why="$(kit_why "$k")"; then KIT_SKIPPED+="  not used: the cabinet in $k is $why"$'\n'; continue; fi
    [[ -z "${1:-}" || "$(sed -n 's/^  "version": "\(.*\)",$/\1/p' "$k/package.json" 2>/dev/null)" == "$1" ]] || continue
    KIT_FOUND="$k"; return 0
  done < <([[ -z "${CABINET_KIT:-}" ]] || printf '%s\n' "$CABINET_KIT/bin/cabinet"; hash -r; type -aP cabinet 2>/dev/null || true
    for f in "$SCHED_DIR/$LABEL".*"$SCHED_EXT"; do [[ -f "$f" ]] && mine "$f" && k="$(sched_kit "$f")" && [[ -n "$k" ]] && printf '%s\n' "$k/bin/cabinet"; done)
  return 1
}
# record_kit <kit that was called> <version>: the kit that may write this machine's record of the kit files: that
# one, unless a commit can change it; then an installed one of the same version. Prints its folder, or returns 1.
record_kit() {
  if kit_outside "$1" && ! project_copy "$1" >/dev/null; then printf '%s' "$1"
  else installed_kit "$2" && printf '%s' "$KIT_FOUND"; fi
}
# job_sched <name> <when> <script> <verb> <argument>: a schedule's file as bootstrap writes it, with the kit in
# KIT_FOUND (empty: every run says there is none) and JOB_PATH; 1 when <when> is not a schedule time.
job_sched() {
  sched_render "$LABEL.$1" "$2" "$LOGDIR/$1.log" "$JOB_PATH" /bin/sh -c "$SCHED_LINE" "$1" "$KIT_FOUND" "$(node "$LIBJS" kit-record "$LOGROOT" "$WS")" "$3" "$4" "$5"
}
