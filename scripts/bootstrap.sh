#!/usr/bin/env bash
# Set up this machine for the workspace: clone the repos, restore their
# local-only files, link CLAUDE.md, build the roles, install the push and
# publish guardrails for every agent tool, and install the schedules.
#
#   bin/bootstrap.sh --dry-run        show what would happen
#   bin/bootstrap.sh                  do it
#   bin/bootstrap.sh --no-schedules   and from now on, schedule no jobs on this machine (another machine
#                                     runs them; remembered in cabinet.local.env); --schedules undoes it
#
# Safe to run again at any time. It never overwrites an existing file: a file
# that differs from the kit's copy is reported and left alone. Live configs are
# backed up before a merge, and a merge only adds rules, so several workspaces
# (or kits) installing the same guardrails never undo each other.
set -euo pipefail
source "$(dirname "$0")/lib.sh"
G="$K/guardrails"
DRY=0 failures=0 set_schedules=""
for a in "$@"; do
  case "$a" in
    --dry-run) DRY=1 ;;
    --no-schedules) set_schedules=off ;;
    --schedules) set_schedules=on ;;
    *) echo "usage: bootstrap.sh [--dry-run] [--no-schedules | --schedules]" >&2; exit 2 ;;
  esac
done

run() { if ((DRY)); then echo "  would: $*"; else "$@"; fi; }
[[ -z "$LAYOUT_NOTE" ]] || { echo "$LAYOUT_NOTE"; failures=1; }

# Place a file only when the destination does not exist yet.
place() {
  local src=$1 dst=$2
  [[ -f "$src" ]] || return 0
  if [[ -e "$dst" || -L "$dst" ]]; then
    cmp -s "$src" "$dst" || echo "  differs, left as is: $dst"
  else
    if ((DRY)); then echo "  would place $dst"; return 0; fi
    mkdir -p "$(dirname "$dst")"
    cp -p "$src" "$dst"
    echo "  placed $dst"
  fi
}

# A copy beside a config before it changes. A copy that fails leaves the file: backup says why (the words add_rules
# uses), sets the run's failures and returns 1, and every caller then leaves that file as it is and goes on to the
# next step. No file, nothing to copy.
backup() {
  local bak err
  [[ -f "$1" ]] || return 0
  bak="$1.bak.$(date +%Y%m%d%H%M%S)"
  if ((DRY)); then echo "  would: cp -p $1 $bak"; return 0; fi
  if ! err="$(cp -p "$1" "$bak" 2>&1)"; then
    rm -f "$bak" 2>/dev/null
    echo "  $1 was not changed: its backup could not be written beside it (${err:-cp failed}). Free the folder, then run cabinet bootstrap again"
    failures=1; return 1
  fi
}

# Write new content into an existing config in place, so its permissions, owner
# and any symlink (dotfiles) stay as they were. The new content reaches the file
# only when the command succeeded and its output is non-empty (and, for JSON, valid):
# a failed merge never empties a config. Usage: write_into <file> json|text <command...>
write_into() {
  local target=$1 kind=$2 tmp; shift 2
  tmp="$(mktemp)"
  if "$@" > "$tmp" 2>/dev/null && [[ -s "$tmp" ]] && { [[ "$kind" != json ]] || json -e '$' "$tmp" >/dev/null 2>&1; }; then
    if { cat "$tmp" > "$target"; } 2>/dev/null; then rm -f "$tmp"; return 0; fi
    rm -f "$tmp"
    echo "  $target could not be written, so it may be cut short: restore it from its newest .bak copy beside it, then run cabinet bootstrap again"
    failures=1; return 1
  fi
  rm -f "$tmp"
  echo "  $target: the merge did not produce a valid file (its shape is not what the kit expects), left as is: add the kit's rules by hand"
  failures=1; return 1
}

# A config that is not plain JSON (comments, trailing commas), or holds a value that a rewrite would
# change (json --exact: 1.0, 1e3, a number beyond a double, a whole-number key), is never rewritten.
json_ok() { [[ ! -f "$1" ]] || json --exact -e '$' "$1" >/dev/null 2>&1; }

# Union-merge a {permissions:{deny,ask}} snippet into a JSON settings file. With a gate path (Claude Code's file), the
# kit's MCP gate hook too (hook-merge in lib.js), in the same write: one backup, and never one half without the other.
# When the file's hooks have a shape the kit does not expect, the rules still go in and the hook is named.
merge_permissions() {  # merge_permissions <snippet> <file> [<gate path>]
  local snippet=$1 target=$2 gate=${3:-} missing made=0 st=0
  [[ -f "$snippet" ]] || return 0
  json_ok "$target" || { echo "  $target is not plain JSON, or a rewrite would change one of its values, left as is: add the rules in $snippet by hand"; failures=1; return 0; }
  missing="$(json -s '((a, b) => ["deny", "ask"].map((k) => list(b[k]).filter((x) => !list(a[k]).includes(x)).length).reduce((x, y) => x + y))
    (obj(obj($[0]).permissions), obj(obj($[1]).permissions))' "$target" "$snippet" 2>/dev/null)" \
    || missing="$(json 'list(obj($.permissions).deny).length + list(obj($.permissions).ask).length' "$snippet")"
  if [[ -n "$gate" ]]; then
    node "$LIBJS" hook-merge claude "$target" "$MCP_MATCHER" "$gate" --check 2>/dev/null || st=$?
    ((st == 1)) || gate=""   # 0: there already
    ((st < 2)) || { echo "  the hooks in $target are not in the shape the kit expects, left as is: correct them by hand, then run cabinet bootstrap again to add the kit's MCP gate hook (docs/guardrails.md, \"Outside the shell\")"; failures=1; }
  fi
  [[ "$missing" == "0" && -z "$gate" ]] && return 0
  if ((DRY)); then
    [[ "$missing" == "0" ]] || echo "  would add $missing permission rule(s) to $target"
    [[ -z "$gate" ]] || echo "  would add the kit's MCP gate hook to $target"
    return 0
  fi
  [[ -f "$target" ]] || { mkdir -p "$(dirname "$target")"; echo '{}' > "$target"; made=1; }
  ((made)) || backup "$target" || return 0
  write_into "$target" json merged_permissions "$snippet" "$target" "$gate" || return 0
  [[ "$missing" == "0" ]] || echo "  added $missing permission rule(s) to $target"
  [[ -z "$gate" ]] || echo "  added the kit's MCP gate hook to $target"
  return 0
}
# merged_permissions <snippet> <file> <gate path or nothing>: the file's new content, for merge_permissions.
merged_permissions() {
  local t rc=0; t="$(mktemp)" || return 1
  { json -s '((a, b) => ({...obj($[0]), permissions: {...a, ...Object.fromEntries(["deny", "ask"].map((k) =>
      [k, [...list(a[k]), ...list(b[k]).filter((x) => !list(a[k]).includes(x))]]))}}))(obj(obj($[0]).permissions), obj(obj($[1]).permissions))' \
    "$2" "$1" > "$t" && if [[ -n "$3" ]]; then node "$LIBJS" hook-merge claude "$t" "$MCP_MATCHER" "$3"; else cat "$t"; fi; } || rc=1
  rm -f "$t"; return $rc
}

# Add the kit's PreToolUse entry for the MCP gate to Antigravity's hooks file (hook-merge in lib.js), beside every hook
# already there, with the same steps as merge_permissions: a file that is not plain JSON or not in the shape the kit expects
# is left as is and named, nothing changes when the entry is there, and a backup comes first.
merge_hook() {  # merge_hook claude|agy <file> <matcher> <gate path>
  local kind=$1 target=$2 matcher=$3 gate=$4 st=0
  json_ok "$target" && { node "$LIBJS" hook-merge "$kind" "$target" "$matcher" "$gate" --check 2>/dev/null || st=$?; } || st=4
  ((st == 0)) && return 0
  if ((st != 1)); then
    echo "  $target is not plain JSON, or not in the shape the kit expects, left as is: add the kit's MCP gate hook by hand (docs/guardrails.md, \"Outside the shell\")"
    failures=1; return 0
  fi
  if ((DRY)); then echo "  would add the kit's MCP gate hook to $target"; return 0; fi
  if [[ -f "$target" ]]; then backup "$target" || return 0
  else mkdir -p "$(dirname "$target")" || { echo "  $target could not be created: add the kit's MCP gate hook by hand"; failures=1; return 0; }; fi
  write_into "$target" json node "$LIBJS" hook-merge "$kind" "$target" "$matcher" "$gate" && echo "  added the kit's MCP gate hook to $target"
  return 0
}

# Complete an older copy of the Codex rules or the Gemini policy with the kit's rules it lacks (counted as
# the doctor counts them): the result is built and checked first, then the file is backed up (a plain copy
# beside the path given), then written in place; it only adds lines at the end, after a comment line. A file
# that holds every rule is not touched; a check or a backup that fails leaves it as it is, with the reason.
add_rules() {  # add_rules codex|gemini <file> <kit's file>
  local kind=$1 f=$2 kit=$3 n tmp bak err
  n="$(node "$LIBJS" rules-missing "$kind" "$f" "$kit" 2>/dev/null)" || { echo "  $f could not be read, left as is: add the rules in $kit by hand"; failures=1; return 0; }
  [[ "$n" == 0 ]] && return 0
  if ((DRY)); then echo "  would add $n kit rule(s) to $f, after a backup"; return 0; fi
  tmp="$(mktemp)"
  if ! node "$LIBJS" rules-add "$kind" "$f" "$kit" > "$tmp" 2>/dev/null || [[ ! -s "$tmp" ]] ||
     { [[ "$kind" == gemini ]] && [[ "$(node "$LIBJS" rules-missing gemini "$tmp" "$kit" 2>/dev/null)" != 0 ]]; } ||
     { [[ "$kind" == codex ]] && command -v codex >/dev/null &&
       [[ "$(codex execpolicy check --rules "$tmp" git push origin main 2>/dev/null | json -r '$.decision' 2>/dev/null)" != "forbidden" ]]; }; then
    rm -f "$tmp"
    echo "  $f lacks $n kit rule(s), and with them added it no longer checks out, so it is left as is. Add these lines by hand:"
    node "$LIBJS" rules-missing "$kind" "$f" "$kit" --list 2>/dev/null | sed 's/^/    /'
    failures=1; return 0
  fi
  bak="$f.bak.$(date +%Y%m%d%H%M%S)"
  if ! err="$(cp -p "$f" "$bak" 2>&1)"; then
    rm -f "$tmp" "$bak" 2>/dev/null
    echo "  $f was not changed: its backup could not be written beside it (${err:-cp failed}). Free the folder, then run cabinet bootstrap again"
    failures=1; return 0
  fi
  write_into "$f" text cat "$tmp" && echo "  added $n kit rule(s) to $f (a newer kit has them; the file was backed up to $bak)"
  rm -f "$tmp"
  return 0
}

# A clone URL from repos.tsv: a plain git URL, never an option or a line with control characters.
# A relative path (./x, ../x) is relative to the workspace.
url_ok() { [[ "$1" =~ ^(https://|http://|ssh://|git://|file://|git@[A-Za-z0-9.-]+:|/|\./|\.\./)[^[:space:][:cntrl:]]*$ ]]; }

echo "== Product repos"
while IFS=$'\t' read -r name url files link path; do
  # Asked before anything is cloned, placed or linked: a refused row gets nothing (row_refused in lib.sh).
  if why="$(row_refused "$name" "$path" "$url" "$files")"; then echo "  $name: $why, not used"; failures=1; continue; fi
  repo="$(repo_dir "$path")"
  if no_git "$repo" "$url"; then
    echo "  $name: a folder without git, kept as it is"
  elif [[ ! -e "$repo/.git" ]]; then
    [[ "$url" == - ]] && { echo "  $name: no repo at $(printf '%s' "$repo" | term_text) and no clone URL in repos.tsv"; continue; }
    url_ok "$url" || { echo "  $name: '$(printf '%s' "$url" | term_text)' is not a git URL, not cloned"; failures=1; continue; }
    # One repo that cannot be reached never stops the rest of the setup.
    [[ "$url" == ./* || "$url" == ../* ]] && url="$WS/$url"
    run git clone -- "$url" "$repo" || { echo "  $name: clone failed (see above); everything else continues"; failures=1; continue; }
  fi
  [[ -d "$repo" ]] || continue
  if [[ "${files:--}" != "-" ]]; then
    set -f; fl=($files); set +f   # checked plain paths (repos in lib.sh), never matched against files
    for f in "${fl[@]}"; do
      # Nothing is read or placed through a symlink on either side (linked in lib.sh): the doctor names it.
      if linked "$WS" "local/$name/$f" || linked "$repo" "$f"; then echo "  skipped $name/$f: a symlink on the way, in local/ or in the repo"; continue; fi
      place "$WS/local/$name/$f" "$repo/$f"
    done
  fi
  ex_src="$WS/local/$name/git-info-exclude"
  if [[ -f "$ex_src" && -d "$repo/.git" ]] && ! linked "$WS" "local/$name/git-info-exclude"; then
    while IFS= read -r line; do
      grep -qxF "$line" "$repo/.git/info/exclude" 2>/dev/null || {
        ((DRY)) && echo "  would exclude in $name: $line" || { echo "$line" >> "$repo/.git/info/exclude"; echo "  excluded in $name: $line"; }
      }
    done < "$ex_src"
  fi
  if [[ "${link:-}" == "yes" && -f "$repo/AGENTS.md" && ! -e "$repo/CLAUDE.md" ]]; then
    run ln -s AGENTS.md "$repo/CLAUDE.md"
    echo "  linked $name/CLAUDE.md"
  fi
done < <(repos)

echo "== Builders"
# A repo whose owning agent is TBD in the team table gets the builder it most looks like.
# The owner may change the row to another builder, a project role or owner; a row that is
# not TBD is never touched.
assigned=0
# What a new builder changes. Committed below when the workspace has its own git and none of it
# held uncommitted changes before, so the owner's own edits are never swept into the commit.
built=(AGENTS.md ORG.md agents .claude/agents)
own_git=0
[[ "$(secrets_hook)" != none && -z "$(git -C "$WS" status --porcelain -- "${built[@]}" 2>/dev/null)" ]] && own_git=1
while IFS=$'\t' read -r name url files link path; do
  ! row_refused "$name" "$path" "$url" "$files" >/dev/null || continue
  repo="$(repo_dir "$path")"
  [[ -e "$repo/.git" ]] || continue
  N="$name" node "$LIBJS" has "$WS/AGENTS.md" '/^\| `${N}` \|[^|]*\|\s*TBD\s*\|\s*$/' 2>/dev/null || continue
  b="$(builder_for "$repo")"
  if ((DRY)); then echo "  would make $b the owner of $name"; continue; fi
  N="$name" B="$b" node "$LIBJS" sub "$WS/AGENTS.md" -- '/^(\| `${N}` \|[^|]*\|)\s*TBD\s*\|\s*$/' '$1 ${B} |'
  echo "  $name: owned by the $b builder, from what the repo holds (change its row in AGENTS.md to choose another)"
  assigned=1
done < <(repos)

echo "== Shared instructions and roles"
[[ -e "$WS/CLAUDE.md" ]] || { run ln -s AGENTS.md "$WS/CLAUDE.md"; echo "  linked CLAUDE.md"; }
run "$WS/bin/role.sh" build
if ((assigned)); then
  if ((own_git)) && git -C "$WS" add -A -- "${built[@]}" 2>/dev/null &&
     git -C "$WS" -c commit.gpgsign=false commit -q -m "roles: builders for new repos, from bootstrap" -- "${built[@]}" >/dev/null 2>&1; then
    echo "  committed the new builders (AGENTS.md, ORG.md, agents/, .claude/agents/)"
  else
    echo "  review and commit AGENTS.md, ORG.md and the built roles (agents/, .claude/agents/)"
  fi
fi

echo "== Git push gate"
# A global core.hooksPath makes git skip every repo's own .git/hooks, so every other
# hook gets a stub that passes the call on to the repo's own hook (pre-commit
# secret scanners keep working). pre-push is the gate itself, and passes on too.
# The names are PASSTHROUGH_HOOKS in lib.sh, which the doctor reads too.
hooks="$HOME/.config/git/hooks"
for h in $PASSTHROUGH_HOOKS; do
  place "$G/hook-passthrough" "$hooks/$h"
done
# Three hooks are the kit's own, and pass the call on too: pre-push is the push gate, prepare-commit-msg
# is the credit hook (credit roles), which also refuses an amend in a Cabinet run, and pre-rebase refuses
# a rebase there. Each replaces only what the kit put there: no file, the pass-through stub, an earlier
# version of the same hook (its line 2, "# cabinet <what> v<N>", with a lower N and no leading zero), or a released kit copy,
# known by its SHA-256 (the push gate's from before line 2 too). An earlier version that is no released
# copy was edited: it is kept first as <hook>.cabinet-v<N>, where git never runs it, and when that name
# holds something else, the hook is left as it is. Anything else is yours, and left as it is.
hook_v() { sed -En "2s/^# cabinet $2 v(0|[1-9][0-9]*)\$/\\1/p" "$1" 2>/dev/null; }
kit_hook() {  # kit_hook <hook> <what> <what is lost when it is left as is> [<SHA-256 of a released kit copy>...]
  local h="$hooks/$1" src="$G/$1" what="$2" lost="$3" old="" kit=0 keep="" taken="" sum s
  shift 3
  if [[ -f "$h" && ! -L "$h" ]]; then
    old="$(hook_v "$h" "$what")"; sum="$(sha256 "$h")"
    for s in "$@"; do [[ "$sum" != "$s" ]] || kit=1; done
    cmp -s "$G/hook-passthrough" "$h" && kit=1
    if ((kit == 0)) && [[ -n "$old" && "$old" -lt "$(hook_v "$src" "$what")" ]]; then
      keep="$h.cabinet-v$old"
      [[ ! -e "$keep" && ! -L "$keep" ]] || cmp -s "$h" "$keep" || { taken="$keep"; keep=""; }
    fi
  fi
  if [[ -f "$h" && ! -L "$h" ]] && cmp -s "$src" "$h"; then :
  elif [[ -z "$taken" ]] && { [[ ! -e "$h" && ! -L "$h" ]] || ((kit)) || [[ -n "$keep" ]]; }; then
    if ((DRY)); then [[ -z "$keep" ]] || echo "  would keep your edited copy of the earlier $what as $keep"; echo "  would place the $what at $h"
    else
      mkdir -p "$hooks"
      if [[ -n "$keep" ]]; then
        cp -p "$h" "$keep" || { echo "  could not keep your edited copy as $keep, so left as is: $h (your edited v$old of the $what stays in use)"; return 0; }
        echo "  kept your edited copy of the earlier $what as $keep"
      fi
      cp "$src" "$h.cabinet-new" && chmod +x "$h.cabinet-new" && mv -f "$h.cabinet-new" "$h" && echo "  placed the $what at $h"
    fi
  elif [[ -n "$taken" ]]; then
    echo "  left as is: $h, since $taken holds something else (move it, then run bin/bootstrap.sh again; until then your edited v$old of the $what stays in use)"
  else
    echo "  differs, left as is: $h ($lost on this machine; cabinet doctor says why)"
  fi
}
# The push gate's 0.1.0 copy had no line 2; v2 in 0.3.0 is the current one. Add its SHA-256 here when it changes.
# Left as is, a gate of your own still asks before every push, in every repo.
kit_hook pre-push "push gate" "the gate asks in every repo, not only Cabinet's," de138ae20c0786fd3125a7202e900b1bb49085b8963265f57473a0825ea8cfc5
# Its helper, beside it, whenever the gate there is the kit's: it finds Cabinet's repos.
if cmp -s "$G/pre-push" "$hooks/pre-push" && ! cmp -s "$G/cabinet-push-gate.js" "$hooks/cabinet-push-gate.js"; then
  if ((DRY)); then echo "  would place the push gate's helper at $hooks/cabinet-push-gate.js"
  else cp "$G/cabinet-push-gate.js" "$hooks/cabinet-push-gate.js.cabinet-new" && mv -f "$hooks/cabinet-push-gate.js.cabinet-new" "$hooks/cabinet-push-gate.js" && echo "  placed the push gate's helper at $hooks/cabinet-push-gate.js"; fi
fi
# The MCP gate, beside it (inside the folder the file denies cover), before any hook that runs it is written: Claude
# Code's, which Grok reads too, and Antigravity's. A folder at its path, or at the copy's, may be the owner's: cp and
# mv would put the file inside it or move it, so nothing is written, and the message names it.
if ! cmp -s "$G/cabinet-mcp-gate.js" "$MCP_GATE"; then
  if ((DRY)); then echo "  would place the MCP gate at $MCP_GATE"
  else
    gate_dir=""
    for d in "$MCP_GATE.cabinet-new" "$MCP_GATE"; do if [[ -d "$d" ]]; then gate_dir="a folder is at $d: move it, then "; fi; done
    [[ -z "$gate_dir" ]] && mkdir -p "$hooks" && cp "$G/cabinet-mcp-gate.js" "$MCP_GATE.cabinet-new" && mv -f "$MCP_GATE.cabinet-new" "$MCP_GATE" &&
      cmp -s "$G/cabinet-mcp-gate.js" "$MCP_GATE" && echo "  placed the MCP gate at $MCP_GATE" ||
      { echo "  could not place the MCP gate at $MCP_GATE, so Claude Code, Grok and Antigravity refuse every MCP call: ${gate_dir}run cabinet bootstrap again"; failures=1; }
  fi
fi
# The credit hook as released: v3 in 0.2.0 and 0.2.1, v4 in 0.3.0; v5 and v6 only on main before 0.3.1, never in
# a package, listed since machines that build the kit run them; v7 in 0.3.1 to 0.4.0; v8 in 0.4.1 to 0.8.2. Add the current one's here when it changes.
kit_hook prepare-commit-msg "credit hook" "credit roles cannot add their line, runs are not refused an amend, and foreign attribution is not refused," \
  7184259644c63e37567e8b7d41b278f6534cfac98a05afcee543cf69b868c706 7f3e0132d1f4b10b9b5a76e6d3e3863714fd8e71ad762c4efd9d97ca4320bbca \
  14a81cff4ba50bdf15ac42ce5a8ae881fb87bc64bc784f26c9d160e88060e933 3a637a27d1f7867449f5f158c662533d169051d1cc3d7c692646fe0c36c669f4 \
  ea20fda3866fd4a8992ce443fc06ab1d8ad16cdbb00013b91d465222bc75746c 622571b7e3004701adcc5b24a197ec759ac48f3edcb9b8e014ed66bb151ad0cc
# The pre-rebase hook as released: v1 in 0.3.0 is the current one. Add its SHA-256 here when it changes.
kit_hook pre-rebase "pre-rebase hook" "runs are not refused a rebase"
for h in "$hooks"/*; do [[ -f "$h" && ! -x "$h" ]] && run chmod +x "$h"; done
current="$(git config --global core.hooksPath || true)"
if [[ -z "$current" ]]; then
  run git config --global core.hooksPath "$hooks"
elif [[ "$current" != "$hooks" ]]; then
  echo "  core.hooksPath is $current, not $hooks. Left as is: check the gate there (bin/doctor.sh)."
fi
echo "  The strongest guardrail is a key that asks you on every push: see \"A hard boundary\" in the kit's docs/guardrails.md."

echo "== Secrets check"
# The workspace's own pre-commit hook refuses a commit that adds a likely secret. Only in a
# workspace with its own git: a shared cabinet/ is committed with the project, whose hooks
# are the project's. An existing hook is left as is (place never overwrites), unless it is a released
# copy of the kit's that is not the current one (SECRETS_HOOK_RELEASED in lib.sh): that one is replaced,
# the way kit_hook replaces a hook. A link is left as is, as kit_hook leaves one.
if [[ "$(secrets_hook)" == none ]]; then
  echo "  the workspace is committed with the project, whose own hooks run; bin/doctor.sh still checks"
else
  sh_hook="$(secrets_hook)"
  if [[ -f "$sh_hook" && ! -L "$sh_hook" ]] && has "$SECRETS_HOOK_RELEASED" "$(sha256 "$sh_hook" 2>/dev/null || true)"; then
    if ((DRY)); then echo "  would replace the kit's earlier secret hook at $sh_hook"
    else cp "$G/pre-commit-secrets" "$sh_hook.cabinet-new" && chmod +x "$sh_hook.cabinet-new" && mv -f "$sh_hook.cabinet-new" "$sh_hook" &&
      echo "  replaced the kit's earlier secret hook at $sh_hook (it let a commit through when bin/secret.sh could not run)"; fi
  else place "$G/pre-commit-secrets" "$sh_hook"; fi
  [[ -f "$sh_hook" && ! -x "$sh_hook" ]] && cmp -s "$G/pre-commit-secrets" "$sh_hook" && run chmod +x "$sh_hook"
fi

echo "== Claude Code"
# The shell rules, and the MCP, file-tool and read denies of claude-tools.json with one for each repo's .git/config
# on this machine (tool-rules in lib.js), and the MCP gate's hook, in one merge, so the file gets one backup. Grok
# reads the same file.
cl_dirs=()
while IFS= read -r d; do cl_dirs+=("$d"); done < <(printf '%s\n' "$WS"; repo_dirs)
# A folder tool-rules leaves out, and why it could not read a file, come on its stderr and are printed.
cl_snip="$(mktemp)" cl_err="$(mktemp)"
if node "$LIBJS" tool-rules "$G/claude-permissions.json" "$G/claude-tools.json" "${cl_dirs[@]}" > "$cl_snip" 2> "$cl_err"; then
  merge_permissions "$cl_snip" "$HOME/.claude/settings.json" "$MCP_GATE"
  sed 's/^/  /' "$cl_err"
else
  echo "  the kit's MCP and file rules could not be read, so only its shell rules were added: run cabinet bootstrap again"; failures=1
  sed 's/^/    /' "$cl_err"
  merge_permissions "$G/claude-permissions.json" "$HOME/.claude/settings.json" "$MCP_GATE"
fi
rm -f "$cl_snip" "$cl_err"

echo "== Codex"
# The rules file, then approval_policy = "on-request" at the top level of config.toml, so Codex asks before
# running anything its sandbox does not allow. config.toml is read by one line scan (toml-top in lib.js) and
# changed only when it sets no top-level approval_policy; a value of yours, a profile selected, or a file the
# scan cannot read is left as is and said. No step here ends the run when it fails.
if [[ -d "$HOME/.codex" ]] || command -v codex >/dev/null; then
  cdir="$HOME/.codex" cfg="$HOME/.codex/config.toml" cx=1
  if [[ -e "$cdir" || -L "$cdir" ]]; then
    [[ -d "$cdir" ]] || { echo "  $cdir is not a folder, left as is: Codex's rules and approval_policy were not placed"; failures=1; cx=0; }
  elif ((DRY)); then echo "  would create $cdir"
  elif ! mkdir -m 700 "$cdir" 2>/dev/null; then echo "  $cdir could not be created, so Codex's rules and approval_policy were not placed"; failures=1; cx=0; fi
  if ((cx)); then
    if [[ -e "$cdir/rules/default.rules" ]]; then add_rules codex "$cdir/rules/default.rules" "$G/codex-default.rules"
    else place "$G/codex-default.rules" "$cdir/rules/default.rules"; fi
    if [[ ! -e "$cfg" && ! -L "$cfg" ]]; then
      # Made at 600 from the start, through a new name (never one left over), and linked in only while no
      # config.toml is there: one that appeared meanwhile is never replaced.
      if ((DRY)); then echo "  would create $cfg with approval_policy = \"on-request\""
      else
        rm -f "$cfg.cabinet-new"
        if ( umask 077; set -C; printf 'approval_policy = "on-request"\n' > "$cfg.cabinet-new" ) 2>/dev/null && ln "$cfg.cabinet-new" "$cfg" 2>/dev/null; then
          rm -f "$cfg.cabinet-new"; echo "  created $cfg with approval_policy = \"on-request\" (Codex asks before commands outside its sandbox)"
        else rm -f "$cfg.cabinet-new"; echo "  $cfg could not be created: add approval_policy = \"on-request\" to it by hand"; failures=1; fi
      fi
    else
      ans="$(node "$LIBJS" toml-top "$cfg" 2>/dev/null)" || ans=unreadable
      top="${ans%%$'\n'*}" prof=""
      if [[ "$ans" == *$'\n'profile$'\t'* ]]; then prof="${ans#*$'\n'profile$'\t'}"; prof="$(printf '%s' "${prof%%$'\n'*}" | term_text)"; fi
      case "$top" in
        on-request) ;;
        unset)
          if ((DRY)); then echo "  would add approval_policy = \"on-request\" to $cfg"
          else backup "$cfg" && write_into "$cfg" text node "$LIBJS" toml-top --add "$cfg" && echo "  added approval_policy = \"on-request\" to $cfg (Codex asks before commands outside its sandbox)"
          fi ;;
        other$'\t'*)
          val="$(printf '%s' "${top#*$'\t'}" | term_text)"
          echo "  $cfg sets approval_policy = $val, left as is: the kit's guardrail is approval_policy = \"on-request\" (change it by hand)"; failures=1 ;;
        *) echo "  $cfg could not be read safely, left as is: add approval_policy = \"on-request\" above its first [table] by hand"; failures=1 ;;
      esac
      if [[ -n "$prof" ]]; then
        echo "  $cfg selects the profile $prof, whose approval_policy Codex before 0.134.0 uses in place of the top-level one: remove that line by hand (Codex 0.134.0 and later ignore it)"; failures=1
      fi
    fi
  fi
  if [[ -n "${CODEX_HOME:-}" ]] && ! [[ "$CODEX_HOME" -ef "$cdir" ]]; then
    echo "  CODEX_HOME is $(printf '%s' "$CODEX_HOME" | term_text), so Codex reads its settings and rules there, not in $cdir where the kit placed them: unset CODEX_HOME, or copy them there by hand"; failures=1
  fi
fi

echo "== Antigravity CLI (agy)"
if [[ -d "$HOME/.gemini/antigravity-cli" ]] || command -v agy >/dev/null; then
  # The shell rules, and the MCP, file and read denies of agy-tools.json written for this machine (agy_rules in
  # lib.sh), in one merge, so the file gets one backup. A path agy-rules leaves out comes on its stderr and is printed.
  ag_snip="$(mktemp)" ag_err="$(mktemp)"
  if agy_rules "$G" > "$ag_snip" 2> "$ag_err"; then
    merge_permissions "$ag_snip" "$HOME/.gemini/antigravity-cli/settings.json"
    sed 's/^/  /' "$ag_err"
  else
    echo "  the kit's MCP and file rules for Antigravity could not be read, so only its shell rules were added: run cabinet bootstrap again"; failures=1
    sed 's/^/    /' "$ag_err"
    merge_permissions "$G/agy-permissions.json" "$HOME/.gemini/antigravity-cli/settings.json"
  fi
  rm -f "$ag_snip" "$ag_err"
  # The MCP gate's hook entry (the gate itself: "Git push gate", above).
  merge_hook agy "$HOME/.gemini/config/hooks.json" '' "$MCP_GATE"
fi

echo "== Gemini CLI"
if [[ -d "$HOME/.gemini" ]] || command -v gemini >/dev/null; then
  if [[ -e "$HOME/.gemini/policies/owner-control.toml" ]]; then add_rules gemini "$HOME/.gemini/policies/owner-control.toml" "$G/gemini-owner-control.toml"
  else place "$G/gemini-owner-control.toml" "$HOME/.gemini/policies/owner-control.toml"; fi
  g="$HOME/.gemini/settings.json"
  if ! json_ok "$g"; then
    echo "  $g is not plain JSON, or a rewrite would change one of its values, left as is: set context.fileName to [\"AGENTS.md\", \"GEMINI.md\"] by hand"; failures=1
  elif [[ ! -f "$g" ]]; then
    place "$G/gemini-context.json" "$g"
  elif [[ "$(json 'obj(obj($).context).fileName ?? undefined' "$g" 2>/dev/null)" == "" ]]; then
    # The kit's file merged in, an object inside an object key by key; anything else is replaced.
    ((DRY)) && echo "  would set context.fileName in $g" || { backup "$g" && write_into "$g" json json -s '(function m(a, b) {
      const o = (x) => x !== null && typeof x == "object" && !Array.isArray(x);
      return o(a) && o(b) ? Object.keys(b).reduce((r, k) => ({...r, [k]: k in a ? m(a[k], b[k]) : b[k]}), a) : b;
    })(obj($[0]), $[1])' "$g" "$G/gemini-context.json" && echo "  set context.fileName in $g (Gemini reads AGENTS.md)"; }
  fi
fi

echo "== Qwen Code"
# Same rule format as Claude Code (permissions.deny / ask), so the same rules.
if [[ -d "$HOME/.qwen" ]] || command -v qwen >/dev/null; then
  merge_permissions "$G/claude-permissions.json" "$HOME/.qwen/settings.json"
fi

echo "== Cursor CLI"
# Cursor's format (~/.cursor/cli-config.json, permissions.deny, Shell(command:args) globs;
# deny wins). Probed live on Cursor CLI 2026.10.16: it drops a leading VAR= before
# matching but does not look inside wrappers, hence the wrapper rules. The Cursor
# editor's agent keeps its command rules in the editor's own settings, which the kit
# does not change: there only the git push gate applies.
if [[ -d "$HOME/.cursor" ]] || cursor_bin >/dev/null; then
  merge_permissions "$G/cursor-permissions.json" "$HOME/.cursor/cli-config.json"
fi

echo "== Grok"
# Grok reads ~/.claude/settings.json, so the Claude Code rules above cover it.
command -v grok >/dev/null && echo "  covered by the Claude Code rules (bin/doctor.sh checks with grok inspect)"

echo "== opencode"
# opencode keeps bash rules as {pattern: action} under permission.bash, and the
# last matching rule wins. So the kit's rules go last: after any catch-all,
# with bash after any tool-wide "*". They go in opencode.json even when
# opencode.jsonc exists: opencode reads both (the .jsonc after), and a commented
# file is never rewritten. bin/doctor.sh checks the order opencode resolves.
merge_opencode() {
  local snippet=$1 target=$2 rules missing made=0
  rules="$(json -c '((p) => Object.fromEntries([...list(p.deny).map((r) => [r, "deny"]), ...list(p.ask).map((r) => [r, "ask"])]
    .filter(([r]) => r.startsWith("Bash(")).map(([r, a]) => [r.replace(/^Bash\((.*)\)$/, "$1"), a])))(obj(obj($).permissions))' "$snippet")"
  if ! json_ok "$target"; then
    echo "  $target is not plain JSON, or a rewrite would change one of its values, left as is: add these under permission.bash by hand: $rules"; failures=1; return 0
  fi
  if [[ ! -f "$target" ]]; then
    if ((DRY)); then echo "  would create $target with $(json 'Object.keys($).length' <<<"$rules") bash rule(s)"; return 0; fi
    mkdir -p "$(dirname "$target")"; echo '{"$schema": "https://opencode.ai/config.json"}' > "$target"; made=1
  fi
  # Missing: any kit rule absent, different, or not among the last entries.
  missing="$(json --argjson r "$rules" '((p, n) => ((b) => (b === null || typeof b != "object" || Array.isArray(b) ? n
    : ((tail) => Object.keys($r).filter((k) => tail[k] !== $r[k]).length)(Object.fromEntries(Object.entries(b).slice(-n)))))
    (p !== null && typeof p == "object" && !Array.isArray(p) ? p.bash : null))(obj($).permission, Object.keys($r).length)' "$target")"
  [[ "$missing" == 0 ]] && return 0
  ((made)) || backup "$target" || return 0
  if ((DRY)); then echo "  would add or reorder $missing bash rule(s) in $target"; return 0; fi
  # A rule set as one string ("permission": "ask") is the catch-all "*"; the kit's rules go last.
  write_into "$target" json json --argjson r "$rules" '((p) => ((b) => ({...obj($), permission: {
      ...Object.fromEntries(Object.entries(p).filter(([k]) => k != "bash")),
      bash: {...Object.fromEntries(Object.entries(b).filter(([k]) => !Object.hasOwn($r, k))), ...$r}}}))
    (typeof p.bash == "string" ? {"*": p.bash} : obj(p.bash)))(typeof obj($).permission == "string" ? {"*": $.permission} : obj($.permission))' \
    "$target" && echo "  added or reordered $missing bash rule(s) in $target"
  return 0
}
if [[ -d "$HOME/.config/opencode" ]] || command -v opencode >/dev/null; then
  merge_opencode "$G/claude-permissions.json" "$HOME/.config/opencode/opencode.json"
fi

echo "== Commands in the workspace's files"
# CABINET_RUNNER_CMD and each job's COMMAND and AFTER run only once their exact text is approved on this
# machine (lib.sh, approved). Only here, with a person at a terminal: each is shown in full, escaped, on the
# terminal, then asked. Without one (an agent's shell, a schedule, a file of answers) nothing is approved.
asking=0
if ((DRY == 0)) && [[ -t 0 ]] && { exec 4<>/dev/tty; } 2>/dev/null; then asking=1; fi
# CABINET_RUN_MCP_SERVERS is approved the same way: a list of servers, not a command (its fourth argument: list).
cmd_review() {  # cmd_review <file> <KEY> <text> [list]
  approved "$1" "$2" "$3" 2>/dev/null && return 0
  local what="this command, which would run on this machine" no="so it does not run on this machine"
  [[ "${4:-}" != list ]] || what="the MCP servers the kit's runs would load" no="so the kit's runs start no agent until it is approved"
  if ((asking)); then
    { echo "  $2 in $1 is $what:"; printf '%s' "$3" | node "$LIBJS" show-command; printf '  Approve it on this machine? [y/N]: '; } >&4
    local ans="" h
    read -r -u 4 ans || true
    if [[ "$ans" == y || "$ans" == Y ]] && h="$(approval_id "$1" "$2" "$3")" && [[ -n "$h" ]]; then
      [[ -s "$LOCAL_ENV" && -n "$(tail -c1 "$LOCAL_ENV")" ]] && echo >> "$LOCAL_ENV"   # a hand-edited last line kept whole
      printf 'CABINET_APPROVED="%s"\n' "$h" >> "$LOCAL_ENV"; echo "  approved $2 in $1 on this machine"; return 0
    fi
  fi
  echo "  not approved: $2 in $1, $no. Its text:"; printf '%s' "$3" | node "$LIBJS" show-command
}
reviewed=0
[[ "$CABINET_RUNNER" != custom || -z "$CABINET_RUNNER_CMD" ]] || { cmd_review cabinet.env CABINET_RUNNER_CMD "$CABINET_RUNNER_CMD"; reviewed=1; }
# A list with a name the kit does not accept is never shown for approval: named here, and bootstrap exits 1 at the
# end, once everything else is installed.
if [[ -n "$CABINET_RUN_MCP_SERVERS" ]]; then
  reviewed=1
  if run_mcp_ok "$CABINET_RUN_MCP_SERVERS"; then cmd_review cabinet.env CABINET_RUN_MCP_SERVERS "$CABINET_RUN_MCP_SERVERS" list
  else echo "  CABINET_RUN_MCP_SERVERS in cabinet.env is \"$(shown "$CABINET_RUN_MCP_SERVERS")\": $RUN_MCP_BAD. Not approved, so the kit's runs start no agent until it is fixed"; failures=1; fi
fi
for jf in "$WS"/jobs/*.job; do
  j="$(basename "$jf" .job)"
  [[ -f "$jf" ]] && job_name_ok "$j" && ! job_bad "$j" >/dev/null || continue
  for k in COMMAND AFTER; do
    v="$(job_get "$j" "$k")"
    [[ -z "$v" ]] || { cmd_review "jobs/$j.job" "$k" "$v"; reviewed=1; }
  done
done
((reviewed)) || echo "  none"
((asking)) && exec 4>&-

echo "== Schedules ($SCHEDULER)"
# Remember the choice for this machine in cabinet.local.env (only the one line; other lines are kept).
if [[ -n "$set_schedules" && "$set_schedules" != "$CABINET_SCHEDULES" ]]; then
  if ((DRY)); then echo "  would set CABINET_SCHEDULES=\"$set_schedules\" in $LOCAL_ENV"
  else
    { grep -v '^CABINET_SCHEDULES=' "$LOCAL_ENV" 2>/dev/null || true; [[ "$set_schedules" == off ]] && echo 'CABINET_SCHEDULES="off"'; } > "$LOCAL_ENV.new"
    if [[ -s "$LOCAL_ENV.new" ]]; then mv "$LOCAL_ENV.new" "$LOCAL_ENV"; else rm -f "$LOCAL_ENV.new" "$LOCAL_ENV"; fi
    echo "  this machine: jobs scheduled $set_schedules (saved in cabinet.local.env, which git does not track)"
  fi
fi
[[ -n "$set_schedules" ]] && CABINET_SCHEDULES="$set_schedules"
# Days and times: when_norm and the scheduler's own form (bin/when.sh), shared with the doctor and the digest.
JOB_PATH="$(job_path)"
wanted=" "
# The installed kit, looked for once, with the first schedule: each run has it check the kit files first. With
# none, the schedules are still written, and each run says so in its log and runs nothing.
kit_looked=0
find_kit() {
  ((kit_looked == 0)) || return 0; kit_looked=1
  if ! installed_kit; then
    printf '%s' "$KIT_SKIPPED"
    echo "  no installed cabinet to check the kit files with, so scheduled runs are refused until you run this and then cabinet bootstrap: npm i -g @tarekraafat/cabinet"
    failures=1
  else checkout_note "$KIT_FOUND" "  scheduled runs are checked by" "the check"; fi
  [[ -s "$(node "$LIBJS" kit-record "$LOGROOT" "$WS")" ]] || echo "  this machine has no record of the kit files, so scheduled runs are refused until you run cabinet update"
}
# Install, replace or keep one schedule, so an edited WHEN or backup time takes effect.
schedule() {  # schedule <name> <program> <verb> <arg> <when>
  local name=$1 label="$LABEL.$1" live new
  live="$(sched_file "$label")"
  wanted+="$name "   # wanted even when its WHEN is wrong, so a typo never removes a working schedule
  local when=$5 long
  find_kit
  if ! new="$(job_sched "$name" "$when" "$2" "$3" "$4")"; then
    echo "  $label: bad schedule '$when' (use a time like 7 AM for every day, or days and a time like fri 4 PM or sun,mon,tue,wed,thu 8 AM); the current one, if any, is kept"; failures=1; return 0
  fi
  if [[ -f "$live" ]] && ! mine "$live"; then
    echo "  $label already runs another workspace, left as is: give this one its own slug (cabinet config --slug)"; failures=1; return 0
  fi
  if long="$(cron_long "$new")"; then
    echo "  $label: its command is $long characters and cron takes $CRON_MAX, so it is not scheduled$( [[ ! -f "$live" ]] || { echo "; the current schedule is kept"; sched_kit "$live" >/dev/null || echo ", and it still runs without the check of the kit files"; } | tr -d '\n'). Shorten the workspace's folder path, or run cabinet bootstrap from a shell with a shorter PATH"; failures=1; return 0
  fi
  [[ -f "$live" && "$(cat "$live")" == "$new" ]] && sched_loaded "$label" && return 0
  local verb=install past=installed; [[ -f "$live" ]] && verb=update past=updated
  if ((DRY)); then echo "  would $verb $label ($when)"; return 0; fi
  if sched_load "$label" "$new"; then echo "  $past $label ($when)"
  else echo "  $label could not be loaded by $SCHEDULER (see above); nothing installed"; failures=1; fi
}
# The log folder records which workspace owns this slug, whatever the scheduler: the push gate reads it.
# Claimed only when it is free, already ours, or its workspace folder is gone. A workspace that finds it held
# by another is listed in its shared file instead, so the gate still asks in this workspace's repos.
# Compared as real paths, as the doctor compares them, so a claim naming this workspace through a link is its own.
if ((DRY == 0)) && ! mkdir -p -m 700 "$LOGDIR"; then
  echo "  the log folder $LOGDIR could not be made, so the push gate may not ask in this workspace's repos"; failures=1
elif ((DRY == 0)); then
  owner_ws="$(head -1 "$LOGDIR/workspace" 2>/dev/null || true)"
  if [[ -z "$owner_ws" || ! -d "$owner_ws" || "$(cd "$owner_ws" && pwd -P)" == "$WS" ]]; then
    printf '%s\n' "$WS" > "$LOGDIR/workspace" || { echo "  $LOGDIR/workspace could not be written, so the push gate may not ask in this workspace's repos"; failures=1; }
  else
    grep -qxF "$WS" "$LOGDIR/shared" 2>/dev/null || printf '%s\n' "$WS" >> "$LOGDIR/shared" || { echo "  $LOGDIR/shared could not be written, so the push gate may not ask in this workspace's repos"; failures=1; }
    echo "  the log folder $LOGDIR belongs to the workspace at $owner_ws: give this one its own slug (cabinet config --slug); until then the push gate still asks in this workspace's repos"; failures=1
  fi
fi
if [[ "$SCHEDULER" == none ]]; then
  echo "  no scheduler found (a running systemd user session, or cron): install cron, or run cabinet job run <job> by hand"
else
  # Every job runs the runner with this PATH: say so now if it cannot find it there.
  runner="$(runner_prog)"
  if [[ -n "$runner" ]] && ! env -i HOME="$HOME" PATH="$JOB_PATH" /bin/sh -c 'command -v "$0"' "$runner" >/dev/null 2>&1; then
    echo "  scheduled jobs will not find '$runner' (install it, or run bin/bootstrap.sh from a shell where it is on PATH)"; failures=1
  fi
  if [[ "$CABINET_SCHEDULES" == off ]]; then
    echo "  jobs are not scheduled on this machine (another machine runs them; cabinet bootstrap --schedules turns them on). cabinet job run <job> still runs one by hand."
  else
    for jf in "$WS"/jobs/*.job; do
      [[ -f "$jf" ]] || job_bad "$(basename "$jf" .job)" >/dev/null || continue   # a link to nothing keeps its schedule too
      j="$(basename "$jf" .job)"
      # A file whose name is not a job name is never scheduled; an unreadable job keeps the schedule it has.
      job_name_ok "$j" || { echo "  jobs/$(shown "$j").job: not a job name (letters, digits and . _ -, not starting with -), not scheduled"; failures=1; continue; }
      if m="$(job_bad "$j")"; then echo "  $(shown "$m"): not scheduled, and a schedule it has is kept"; wanted+="$j "; failures=1; continue; fi
      WHEN="$(job_get "$j" WHEN)"
      [[ -z "$WHEN" ]] || schedule "$j" "$WS/bin/job.sh" run "$j" "$WHEN"
    done
  fi
  [[ -z "$CABINET_BACKUP_DIR" ]] || schedule backup "$WS/bin/backup.sh" create "$CABINET_BACKUP_DIR" "$CABINET_BACKUP_TIME"
  # Remove this workspace's schedules that are no longer wanted: a job with an
  # empty WHEN or no job file, every job when this machine schedules none, or the
  # backup with CABINET_BACKUP_DIR empty.
  # Only schedules that run this workspace: another workspace's are never touched.
  for live in "$SCHED_DIR/$LABEL".*"$SCHED_EXT"; do
    [[ -f "$live" ]] && mine "$live" || continue
    name="$(sched_label "$live")"; name="${name#"$LABEL."}"
    [[ "$wanted" == *" $name "* ]] && continue
    if ((DRY)); then echo "  would remove $LABEL.$name (no longer scheduled)"; continue; fi
    sched_unload "$LABEL.$name"
    echo "  removed $LABEL.$name (no longer scheduled)"
  done
fi

cat <<EOF

== Manual steps
1. Sign in: gh auth login (and each agent tool you use).
2. Backups (if CABINET_BACKUP_DIR is set): put the passphrase, kept in your password manager, in the $PASS_STORE:
   $(pass_add_cmd "$KEYCHAIN_ITEM")$( [[ -n "$CABINET_BACKUP_DIR" && -n "$(deps_backups)" ]] && printf '\n   Backups need %s first: %s' "$(deps_backups)" "$(deps_hint "$(deps_backups)")")
3. Restoring after a loss: cabinet backup restore <newest archive> before step 4.
4. Run cabinet doctor and fix anything it reports (cabinet doctor --fix runs the fixes it knows).
EOF
((failures == 0)) || { echo; echo "Some steps did not complete: see the messages above."; exit 1; }
