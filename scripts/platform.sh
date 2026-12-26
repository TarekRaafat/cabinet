# This machine: the one place that knows macOS from Linux. Where logs go, how dates and a
# file's age are read, where the backup passphrase is kept, how a notification is shown, and
# how schedules are installed: launchd on macOS, systemd user timers on Linux, cron where the
# user's systemd is not running. Sourced after when.sh by lib.sh and by the cabinet command,
# never run.

LIBJS="${LIBJS:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/lib.js}"   # the JavaScript beside this file, run with node
json() { node "$LIBJS" json "$@"; }   # reads and writes JSON: options for input and output, and a JavaScript expression (lib.js, json)

# Styled output for people (brand/BRAND.md, "Status colors"): the one place in the shell that
# writes escape codes. A stream is styled only when it is a terminal, NO_COLOR is unset or empty
# and TERM is not dumb; unstyled output is the plain text, byte for byte. styles <fd>|off sets
# S_B bold, S_D dim, S_R red, S_G green, S_Y yellow (what waits on the owner), S_U blue and
# S_Z reset, all empty when not styled; it runs once for stdout here. ERR_TAG starts an error.
styled() { [[ -t $1 && -z "${NO_COLOR:-}" && "${TERM:-}" != dumb ]]; }
styles() {
  if [[ "$1" != off ]] && styled "$1"; then
    S_B=$'\033[1m' S_D=$'\033[2m' S_R=$'\033[31m' S_G=$'\033[32m' S_Y=$'\033[33m' S_U=$'\033[34m' S_Z=$'\033[0m'
  else S_B="" S_D="" S_R="" S_G="" S_Y="" S_U="" S_Z=""; fi
}
styles 1
ERR_TAG="cabinet:"; styled 2 && ERR_TAG=$'\033[31m'"cabinet:"$'\033[0m'
# The failure trace: a script under set -e that stops on a failed command it did not handle says which one, on
# stderr, in one line: the file, the line, the command as written (never its values) and its exit status. -E
# carries the trap into functions. It prints only while set -e is on and in the script's own shell, so a handled
# failure (if, ||, &&, !), a command substitution (no -e inside) and a subshell whose status nothing reads (a
# process substitution) print nothing, and die or exit is not a failed command. A stop inside ( ... ) names the
# line that started it under bash 4 and later, and prints nothing under bash 3.2, which also gives the line where
# the function or block holding the command starts. A function that returns a status on purpose ends with an
# explicit exit or return, not a failing test. trace_stop <status> <command> <line>. The script's own shell is
# the one whose process sh's parent is ($$ stays the script's in every subshell; bash 3.2 has no BASHPID, and its
# BASH_SUBSHELL is 0 in a process substitution).
trace_stop() {
  [[ $- == *e* && "$(exec sh -c 'echo $PPID')" == "$$" ]] || return 0
  echo "$ERR_TAG stopped at ${BASH_SOURCE[1]:-?} line $3: ${2//$'\n'/ } exited $1" >&2
}
set -E; trap 'trace_stop $? "$BASH_COMMAND" $LINENO' ERR
# The absolute, symlink-free form of a path that may not exist yet, walked part by part as the system does:
# a link to a folder is followed before the next part is read, so link/.. is the folder above the link's
# target, and a .. after a missing part takes that part off. Parts are cut with %%, never read, so a name
# holding a newline stays whole; a folder that cannot be entered keeps its name as written.
abspath() {
  local p="$1" a="" part t
  case "$p" in "~") p="$HOME" ;; "~/"*) p="$HOME/${p#"~/"}" ;; /*) ;; *) p="$PWD/$p" ;; esac
  while [[ -n "$p" ]]; do
    part="${p%%/*}"
    [[ "$p" == */* ]] && p="${p#*/}" || p=""
    case "$part" in
      ""|.) ;;
      ..) a="${a%/*}" ;;
      *) a="$a/$part"
        if [[ -L "$a" && -d "$a" ]]; then t="$(cd -P "$a" 2>/dev/null && pwd -P)" && a="${t%/}"; fi ;;
    esac
  done
  printf '%s' "${a:-/}"
}
# within <path> <folder>: true when path is the folder or inside it.
within() { local a b; a="$(abspath "$1")" b="$(abspath "$2")"; [[ "$a" == "$b" || "$a" == "$b"/* ]]; }
# inside_ok <workspace folder, resolved>: true when the disk confirms the layout inside: a folder named cabinet, in
# any letter case, with a .git (a folder, or a worktree's file) in the folder above. cabinet.env is committed, so
# its word alone could point Cabinet at any folder that holds the workspace. lib.sh and bin/cabinet read an
# inside that fails this as new.
inside_ok() { [[ "${1##*/}" == [Cc][Aa][Bb][Ii][Nn][Ee][Tt] && -e "${1%/*}/.git" ]]; }
# under <path> <folder>: as within, by the folders on the disk, so another letter case of a name is the same folder
# where the disk says so (macOS). For what is refused when it is inside; within stays for what is let in.
under() { local p; p="$(abspath "$1")"; while [[ -n "$p" ]]; do [[ ! "$p" -ef "$2" ]] || return 0; p="${p%/*}"; done; return 1; }
# path_ok <folder>: may it be on a schedule's PATH? Absolute, and in no node_modules, neither as written nor as
# resolved: a committed node_modules can be a link, and a clean name can be a link into one.
path_ok() { local r; r="$(abspath "$1")"; [[ "$1" == /* && "$1/" != */node_modules/* && "$r/" != */node_modules/* ]]; }
# project_copy <kit folder>: true when a commit can change the kit: a folder above it holds a .git (a folder or a
# file), however a project pins it. Prints that folder. One exception, since nvm's and Homebrew's folders are git
# clones: a kit npm installed globally, at <prefix>/lib/node_modules/..., whose <prefix>/bin/cabinet is its own,
# when each .git is at the prefix or above it and git tracks nothing of it there (npm_untracked). The layout alone
# proves nothing, since a repo can commit it.
project_copy() {
  local k h g=""
  k="$(cd "$1" 2>/dev/null && /bin/pwd -P)" || k="$1"   # /bin/pwd: the names as the disk has them
  h="${k%/*}"
  if [[ "$k" == */lib/node_modules/* ]]; then
    g="${k%/lib/node_modules/*}"
    [[ "$g/bin/cabinet" -ef "$k/bin/cabinet" && ! -L "$g/bin" && ! -e "$g/bin/.git" ]] || g=""
  fi
  while :; do
    if [[ -e "$h/.git" ]]; then
      [[ -n "$g" && "$g/" == "$h/"* ]] && npm_untracked "$h" "${g#"$h"}" || { printf '%s' "${h:-/}"; return 0; }
    fi
    [[ -n "$h" ]] || return 1
    h="${h%/*}"
  done
}
# npm_untracked <folder with the .git> </path from it to the npm prefix, or nothing>: git tracks nothing in the
# prefix's lib/ (a package.json there could install the kit from anywhere), nor its bin/cabinet. When git fails, no.
# Nothing the repo or the environment sets may turn the answer: --git-dir and --work-tree are given, git's own
# variables are unset, no file system monitor is started, and names match in any letter case.
npm_untracked() {
  local r="${2#/}" out; r="${r:+$r/}"
  out="$(unset GIT_LITERAL_PATHSPECS $(git rev-parse --local-env-vars) && git -c safe.directory='*' -c core.fsmonitor=false \
    --git-dir="$1/.git" --work-tree="$1/" ls-files -- ":(top,literal,icase)${r}lib" ":(top,literal,icase)${r}bin/cabinet" 2>/dev/null)" && [[ -z "$out" ]]
}
# checkout_note <kit folder> <what it does> <what a commit changes>: the line for a kit that is a git checkout itself:
# it is used, and the owner is told.
checkout_note() { [[ ! -e "$1/.git" ]] || echo "$2 the kit in $1, a git checkout, so a commit there changes $3: npm i -g @tarekraafat/cabinet installs one that no commit changes"; }
# term_text: text from a workspace or project file on stdin, made safe to print: when stdout was a
# terminal as this file was sourced (with color or without), each C0 control but tab and newline, DEL, and each C1 control (U+0080 to U+009F, as UTF-8;
# never a raw byte, so UTF-8 text is unchanged) becomes '?', so it cannot move the cursor, clear the
# screen or rename the window. Otherwise as it is. The kit's own codes are added after it.
TERM_OUT=0; [[ -t 1 ]] && TERM_OUT=1
term_text() {
  if ((TERM_OUT == 0)); then cat; return 0; fi
  # A \r before a line end ends the line (a file saved with CRLF); any other \r shows as '?'.
  LC_ALL=C sed $'s/\r$//' | LC_ALL=C tr '\000-\010\013-\037\177' '?' | LC_ALL=C sed $'s/\xc2[\x80-\x9f]/?/g'
}
# term_width: the width to wrap at: COLUMNS when it is above 0, else the terminal's own (stty on
# fd 3, the stream being written, else on stdin; never tput, which can miss a change), else 80.
term_width() {
  local w="${COLUMNS:-}"
  [[ "$w" =~ ^[1-9][0-9]*$ ]] || { w="$(stty size 2>/dev/null <&3 || stty size 2>/dev/null)"; w="${w#* }"; }
  [[ "$w" =~ ^[1-9][0-9]*$ ]] || w=80
  printf '%s' "$w"
}
# changelog_show: changelog text on stdin, rendered for the terminal (lib.js, changelog-render)
# only when stdout is styled; otherwise as it is. Should the renderer fail (it prints only at its
# end), the text is printed as it is: a display helper never stops a command such as update.
changelog_show() {
  if [[ -z "$S_Z" ]]; then cat; return 0; fi
  local t; t="$(cat; echo .)"; t="${t%.}"
  { printf '%s' "$t" | node "$LIBJS" changelog-render "$(term_width)" 2>/dev/null; } 3>&1 || printf '%s' "$t"
}

USER="${USER:-$(id -un)}"   # cron and containers can leave it unset
if [[ "$(uname)" == Darwin ]]; then
  OS=mac LOGROOT="$HOME/Library/Logs/cabinet" PASS_STORE="keychain"
else
  OS=linux LOGROOT="${XDG_STATE_HOME:-$HOME/.local/state}/cabinet" PASS_STORE="secret store"
fi
TILDE="~"   # a path shown from the home folder: "${p/#$HOME/$TILDE}" (bash 5 would expand a bare ~)
LOGROOT_SHOWN="${LOGROOT/#$HOME/$TILDE}"

# Dates people read, in the house format (18 Oct 2026, 1:00 PM), English on every machine.
human_mtime() { LC_ALL=C date -r "$1" "+%-d %b %Y, %-I:%M %p" 2>/dev/null; }
mtime() { if [[ $OS == mac ]]; then stat -f %m "$1"; else stat -c %Y "$1"; fi; }
# stamp_epoch <YYYYmmdd-HHMMSS>: the time in a backup archive's name, in seconds.
stamp_epoch() {
  if [[ $OS == mac ]]; then date -j -f %Y%m%d-%H%M%S "$1" +%s
  else date -d "${1:0:4}-${1:4:2}-${1:6:2} ${1:9:2}:${1:11:2}:${1:13:2}" +%s; fi 2>/dev/null
}
# epoch_date <seconds> <format>: that time in a date(1) format.
epoch_date() { if [[ $OS == mac ]]; then LC_ALL=C date -r "$1" "$2"; else LC_ALL=C date -d "@$1" "$2"; fi; }
human_stamp() {
  local e; e="$(stamp_epoch "$1")" || { printf '%s' "$1"; return 0; }
  epoch_date "$e" "+%-d %b %Y, %-I:%M %p"
}
sha256() { if command -v shasum >/dev/null; then shasum -a 256 "$1"; else sha256sum "$1"; fi | cut -d' ' -f1; }

# The backup passphrase, by the item's name: the keychain on macOS, the secret store
# (secret-tool) on Linux, or a file only the user can read in PASS_DIR, which comes first
# when it exists. Where cron runs the schedules the file is the store: a cron run reaches
# neither the secret store's session nor systemd's environment. CABINET_BACKUP_PASSPHRASE,
# when set, comes first for the callers.
PASS_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/cabinet/passphrases"
pass_file() { printf '%s/%s' "$PASS_DIR" "$1"; }
pass_file_ok() {  # readable by its owner only
  local m; if [[ $OS == mac ]]; then m="$(stat -f %Lp "$1")"; else m="$(stat -c %a "$1")"; fi 2>/dev/null
  [[ "$m" == [46]00 ]]
}
pass_get() {
  local f; f="$(pass_file "$1")"
  if [[ -f "$f" ]]; then pass_file_ok "$f" && cat "$f"; return; fi   # never read one others can
  if [[ $OS == mac ]]; then security find-generic-password -a "$USER" -s "$1" -w
  else secret-tool lookup service "$1" account "$USER"; fi 2>/dev/null
}
# pass_has: a scheduled run can read it. It never reads the passphrase on macOS, so it never
# asks for keychain access; under cron only the file counts.
pass_has() {
  local f; f="$(pass_file "$1")"
  if [[ -f "$f" ]]; then pass_file_ok "$f"
  elif [[ "$SCHEDULER" == cron ]]; then return 1
  elif [[ $OS == mac ]]; then security find-generic-password -a "$USER" -s "$1" >/dev/null 2>&1
  else [[ -n "$(pass_get "$1")" ]]; fi
}
pass_del() {
  local f gone=1; f="$(pass_file "$1")"
  [[ -f "$f" ]] && rm -f "$f" && gone=0
  if [[ $OS == mac ]]; then security delete-generic-password -a "$USER" -s "$1" >/dev/null 2>&1 && gone=0
  elif [[ -n "$(secret-tool lookup service "$1" account "$USER" 2>/dev/null)" ]]; then secret-tool clear service "$1" account "$USER" 2>/dev/null && gone=0; fi
  return $gone
}
pass_add_cmd() {  # the command a person runs to store it
  if [[ "$SCHEDULER" == cron ]]; then
    printf "bash -c 'umask 077 && mkdir -p \"\${0%%/*}\" && read -rsp \"Passphrase: \" p && echo && printf \"%%s\\\\n\" \"\$p\" > \"\$0\"' %s" "$(sh_q "$(pass_file "$1")")"
  elif [[ $OS == mac ]]; then printf 'security add-generic-password -a "$USER" -s %s -w' "$1"
  else printf 'secret-tool store --label=%s service %s account "$USER"' "$1" "$1"; fi
}

# notify <text> <subtitle>: a desktop notification; the text is an argument, never code.
notify() {
  if [[ $OS == mac ]]; then
    osascript -e 'on run argv' -e 'display notification (item 1 of argv) with title "cabinet" subtitle (item 2 of argv)' -e 'end run' "$1" "$2"
  else notify-send cabinet "$1${2:+ ($2)}"; fi
}

# Schedules. CABINET_SCHEDULER names one (launchd, systemd, cron or none) where the guess is wrong.
# systemd when the machine booted with it, not when this shell reaches the user's session bus,
# so a shell without one (su, sudo -u, a container exec) still reads the same schedules.
SCHEDULER="${CABINET_SCHEDULER:-}"
if [[ -z "$SCHEDULER" ]]; then
  if [[ $OS == mac ]]; then SCHEDULER=launchd
  elif [[ -d /run/systemd/system ]] && command -v systemctl >/dev/null; then SCHEDULER=systemd
  elif command -v crontab >/dev/null; then SCHEDULER=cron
  else SCHEDULER=none; fi
fi
# Under cron the backup passphrase lives in a file (pass_get).
if [[ "$SCHEDULER" == cron ]]; then PASS_STORE="passphrase file"; fi
# Each schedule is one file named for its label, so every caller finds them the same way.
case "$SCHEDULER" in
  launchd) SCHED_DIR="$HOME/Library/LaunchAgents" SCHED_EXT=.plist ;;
  systemd) SCHED_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user" SCHED_EXT=.service
    # systemctl --user finds the user's manager through this; su and sudo -u leave it unset.
    [[ -n "${XDG_RUNTIME_DIR:-}" || ! -d "/run/user/$(id -u)" ]] || export XDG_RUNTIME_DIR="/run/user/$(id -u)" ;;
  *)       SCHED_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/cabinet/cron" SCHED_EXT=.cron ;;
esac
sched_file() { printf '%s/%s%s' "$SCHED_DIR" "$1" "$SCHED_EXT"; }
sched_label() { local b="${1##*/}"; printf '%s' "${b%"$SCHED_EXT"}"; }

xml() { local s=$1; s="${s//&/&amp;}"; s="${s//</&lt;}"; s="${s//>/&gt;}"; printf '%s' "$s"; }
sd_q() { local s=$1; s="${s//\\/\\\\}"; s="${s//\"/\\\"}"; s="${s//%/%%}"; printf '"%s"' "$s"; }   # systemd, no $ expansion
# The replacement is held in a variable: bash 3.2 removes quotes from one written inline, so 'co'\''s' came out wrong.
sh_q() { local q="'\\''"; printf "'%s'" "${1//\'/$q}"; }

# sched_render <label> <when> <log> <path> <program> <arg>...: the schedule's file, as written.
# Returns 1 when <when> is not a schedule time.
sched_render() {
  local label=$1 when=$2 log=$3 path=$4 a; shift 4
  when_parse "$when" || return 1
  when="$(when_norm "$when")"
  case "$SCHEDULER" in
  launchd)
    printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?>' \
      '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">' \
      '<plist version="1.0">' '<dict>' \
      "  <key>Label</key><string>$(xml "$label")</string>" \
      "  <key>CabinetWhen</key><string>$(xml "$when")</string>" \
      '  <key>ProgramArguments</key>' '  <array>'
    for a in "$@"; do printf '    <string>%s</string>\n' "$(xml "$a")"; done
    printf '%s\n' '  </array>' '  <key>EnvironmentVariables</key>' '  <dict>' \
      "    <key>PATH</key><string>$(xml "$path")</string>" '  </dict>' \
      '  <key>StartCalendarInterval</key>' "  <array>$(when_calendar "$when")</array>" \
      "  <key>StandardOutPath</key><string>$(xml "$log")</string>" \
      "  <key>StandardErrorPath</key><string>$(xml "$log")</string>" '</dict>' '</plist>'
    return 0 ;;
  esac
  # systemd and cron: what the doctor and the digest read back, as comments first.
  printf '# cabinet-when: %s\n# cabinet-path: %s\n# cabinet-command: %s\n' "$when" "$path" "$(json -n -c '$args' --args "$@")"
  if [[ "$SCHEDULER" == systemd ]]; then
    local cmd=""; for a in "$@"; do cmd+="${cmd:+ }$(sd_q "$a")"; done
    printf '%s\n' "[Unit]" "Description=cabinet $label" "" "[Service]" "Type=oneshot" \
      "Environment=$(sd_q "PATH=$path")" "ExecStart=${cmd//\$/\$\$}" \
      "StandardOutput=append:${log//%/%%}" "StandardError=append:${log//%/%%}"
  else
    local cmd="PATH=$(sh_q "$path")"; for a in "$@"; do cmd+=" $(sh_q "$a")"; done
    cmd+=" >>$(sh_q "$log") 2>&1"
    printf '%s %s\n' "$(when_cron "$when")" "${cmd//%/\\%}"   # cron reads a bare % as a line break
  fi
}

# What a workspace's schedule starts: never a file of the workspace, which a commit can change, but this line,
# the same text in every schedule, run as
#   /bin/sh -c "$SCHED_LINE" <name> <installed kit's folder> <record> <ws>/bin/<script>.sh <verb> <argument>
# It has the installed kit compare the workspace's kit files with this machine's record of them (lib.js
# kit-check), and only then runs the script. Every value is an argument, so none is read as code. Schedules
# already installed hold this text and those arguments: with kit-check's arguments and the record's place and
# format they are one contract, changed only with a new schedule form that bootstrap and the doctor tell apart.
SCHED_LINE='[ -f "$1/scripts/lib.js" ]||{ echo "$0: not run: no installed cabinet to check the kit files against (run npm i -g @tarekraafat/cabinet at a terminal, then cabinet bootstrap)";exit 1;};node "$1/scripts/lib.js" kit-check "$2" "$3" "$0"||exit 1;shift 2;exec "$@"'
# sched_kit <file>: the installed kit's folder a schedule of that form names (empty when it has none); 1 for any
# other form, such as the one before 0.8.7, which starts the workspace's own script.
sched_kit() { local k; k="$(sched_get "$1" command | json -e -r '$[0] == "/bin/sh" && $[1] == "-c" ? $[4] : null' 2>/dev/null)" || return 1; printf '%s' "$k"; }
# cron_long <a schedule's text, as sched_render gives it>: under cron, true when its command is longer than cron
# takes, and prints the length. Counted in bytes, without the time fields: Debian's cron runs 998, and crontab
# refuses the whole table for one of 999, every other schedule in it too.
CRON_MAX=998
cron_long() {
  local LC_ALL=C c; [[ "$SCHEDULER" == cron ]] || return 1
  c="${1##*$'\n'}"; c="${c#* * * * * }"
  ((${#c} > CRON_MAX)) && printf '%s' "${#c}"
}
# sched_get <file> when|path|command: what a schedule runs (command as a JSON array).
sched_get() {
  if [[ "$SCHEDULER" == launchd ]]; then
    case "$2" in
      when) plutil -extract CabinetWhen raw "$1" ;;
      path) plutil -extract EnvironmentVariables.PATH raw "$1" ;;
      command) plutil -extract ProgramArguments json -o - "$1" ;;
    esac 2>/dev/null
  else sed -n "s/^# cabinet-$2: //p" "$1" 2>/dev/null | sed -n 1p; fi
}
# sched_ws <file>: the workspace whose script it runs, if any.
sched_ws() {
  local p
  if [[ "$SCHEDULER" == launchd ]]; then
    p="$(sed -n 's#.*<string>\(.*\)/bin/[a-z]*\.sh</string>.*#\1#p' "$1" 2>/dev/null | sed -n 1p)"
    p="${p//&lt;/<}"; p="${p//&gt;/>}"; p="${p//&amp;/&}"
  else
    p="$(sched_get "$1" command | json -r '$.find((a) => /\/bin\/[a-z]*\.sh$/.test(a)) ?? ""' 2>/dev/null)"
    p="${p%/bin/*}"
  fi
  printf '%s' "$p"
}

# sched_load <label> <text>: write the schedule and start it; 1 (and nothing left installed) when it will not load.
sched_load() {
  local label=$1 f; f="$(sched_file "$1")"
  mkdir -p "$SCHED_DIR"
  [[ -f "$f" ]] && sched_stop "$label"
  printf '%s\n' "$2" > "$f"
  case "$SCHEDULER" in
    launchd) launchctl bootstrap "gui/$(id -u)" "$f" && return 0 ;;
    systemd)
      printf '%s\n' "[Unit]" "Description=cabinet $label" "" "[Timer]" \
        "OnCalendar=$(when_oncalendar "$(sched_get "$f" when)")" "Persistent=true" "" "[Install]" "WantedBy=timers.target" > "${f%.service}.timer"
      systemctl --user daemon-reload && systemctl --user --quiet enable --now "$label.timer" && return 0 ;;
    cron) cron_sync && return 0 ;;
  esac
  sched_unload "$label"; return 1
}
sched_stop() {
  case "$SCHEDULER" in
    launchd) launchctl bootout "gui/$(id -u)/$1" ;;
    systemd) systemctl --user disable --now "$1.timer" ;;
  esac >/dev/null 2>&1 || true
}
# sched_unload <label>: stop it and delete its files.
sched_unload() {
  local f; f="$(sched_file "$1")"
  sched_stop "$1"
  rm -f "$f"
  case "$SCHEDULER" in
    systemd) rm -f "${f%.service}.timer"; systemctl --user daemon-reload >/dev/null 2>&1 || true ;;
    cron) cron_sync || true ;;
  esac
}
sched_loaded() {
  case "$SCHEDULER" in
    launchd) launchctl print "gui/$(id -u)/$1" ;;
    systemd) systemctl --user is-active --quiet "$1.timer" ;;
    cron) grep -qxF "# cabinet schedule: $1" < <(crontab -l 2>/dev/null) ;;
    *) false ;;
  esac >/dev/null 2>&1
}
# How a person runs one now, and stops one by hand.
sched_start_cmd() {
  case "$SCHEDULER" in
    launchd) printf 'launchctl kickstart -k gui/$(id -u)/%s' "$1" ;;
    systemd) printf 'systemctl --user start %s.service' "$1" ;;
    *) printf '%s' "$2" ;;
  esac
}
sched_stop_cmd() {
  case "$SCHEDULER" in
    launchd) printf 'launchctl bootout gui/$(id -u)/%s, then delete %s' "$1" "$(sched_file "$1")" ;;
    systemd) printf 'systemctl --user disable --now %s.timer, then delete %s and its .timer' "$1" "$(sched_file "$1")" ;;
    *) printf 'delete %s, then run cabinet bootstrap in any workspace (it rewrites the crontab)' "$(sched_file "$1")" ;;
  esac
}

# The crontab holds one block cabinet writes from SCHED_DIR's files; every other line is kept.
cron_sync() {
  local cur f
  cur="$(crontab -l 2>/dev/null || true)"
  {
    # Drop the old block; a BEGIN with no END keeps everything (a hand edit is never lost).
    printf '%s\n' "$cur" | awk '/^# BEGIN cabinet/ && !skip { skip = 1; held = $0 "\n"; next }
      skip && /^# END cabinet/ { skip = 0; next } skip { held = held $0 "\n"; next } { print }
      END { if (skip) printf "%s", held }' | sed '/./,$!d'
    local block=""
    for f in "$SCHED_DIR"/*.cron; do
      [[ -f "$f" ]] && block+="# cabinet schedule: $(sched_label "$f")"$'\n'"$(cat "$f")"$'\n'
    done
    [[ -z "$block" ]] || printf '%s\n%s%s\n' "# BEGIN cabinet: written by cabinet bootstrap from $SCHED_DIR; edits here are replaced" "$block" "# END cabinet"
  } | crontab -
}

# Tools cabinet needs, and how this machine installs them (brew, apt, dnf or pacman).
# Optional tools are checked where their feature is turned on: openssl and secret-tool for
# backups, notify-send for digest notifications.
DEPS_REQUIRED="git node npm"
NODE_MIN=18   # the oldest Node.js the scripts' JavaScript runs on (package.json, engines; lib.js says so too)
# node_old: the version of a Node.js older than NODE_MIN, and 0; 1 when it is new enough or not found
# (deps_missing reports that). CABINET_TEST_NODE_VERSION stands in for the version in the tests.
node_old() {
  command -v node >/dev/null || return 1
  local v="${CABINET_TEST_NODE_VERSION:-$(node -p process.versions.node 2>/dev/null)}"
  [[ "${v%%.*}" =~ ^[0-9]+$ ]] && ((${v%%.*} < NODE_MIN)) || return 1
  echo "$v"
}
node_hint() {  # how to get a newer Node.js here
  if [[ $OS == mac ]]; then printf 'brew upgrade node'
  else printf "install a current Node.js from https://nodejs.org, since the system's package can be older"; fi
}
# deps_missing [<tools>]: the ones not found (CABINET_TEST_MISSING makes the tests miss some).
deps_missing() {
  local t out=""
  for t in ${1:-$DEPS_REQUIRED}; do
    if ! command -v "$t" >/dev/null || [[ " ${CABINET_TEST_MISSING:-} " == *" $t "* ]]; then out+="${out:+ }$t"; fi
  done
  printf '%s' "$out"
}
# The backup tools this machine lacks: openssl, and on Linux secret-tool unless the passphrase comes from the environment or cron runs the schedules (a file then).
deps_backups() {
  local t="openssl"; [[ $OS == linux && $SCHEDULER != cron && -z "${CABINET_BACKUP_PASSPHRASE:-}" ]] && t+=" secret-tool"
  deps_missing "$t"
}
pkg_manager() {
  local m order="apt-get dnf pacman brew"; [[ $OS == mac ]] && order="brew"
  for m in $order; do command -v "$m" >/dev/null && { echo "$m"; return 0; }; done
  return 1
}
pkg_for() {  # pkg_for <manager> <tool>: the package that brings the tool
  case "$1:$2" in
    brew:node|brew:npm) echo node ;; brew:secret-tool) echo libsecret ;; brew:notify-send) echo libnotify ;;
    *:node) echo nodejs ;;
    apt-get:secret-tool) echo libsecret-tools ;; *:secret-tool) echo libsecret ;;
    apt-get:notify-send) echo libnotify-bin ;; *:notify-send) echo libnotify ;;
    *) echo "$2" ;;
  esac
}
# deps_cmd <tools>: the command that installs them here, as a person types it; 1 with no package manager.
deps_cmd() {
  local m t p pk="" su="sudo "; m="$(pkg_manager)" || return 1
  [[ "$(id -u)" == 0 ]] && su=""   # root (a container) needs no sudo, and often has none
  for t in $1; do p="$(pkg_for "$m" "$t")"; [[ " $pk " == *" $p "* ]] || pk+="${pk:+ }$p"; done
  case "$m" in
    brew) echo "brew install $pk" ;; apt-get) echo "${su}apt-get install -y $pk" ;;
    dnf) echo "${su}dnf install -y $pk" ;; pacman) echo "${su}pacman -S --needed $pk" ;;
  esac
}
deps_hint() {  # deps_hint <tools>: "install: <command>", or where to get a package manager
  local c; c="$(deps_cmd "$1")" && { printf 'install: %s' "$c"; return 0; }
  if [[ $OS == mac ]]; then printf 'install Homebrew (https://brew.sh), then: brew install %s' "$1"
  else printf "install %s with this system's package manager" "$1"; fi
}
# deps_install <tools>: run that command; sudo asks for the password in this terminal.
# The words come from DEPS_REQUIRED and pkg_for, never from a user, so they are split as written.
deps_install() {
  local c; c="$(deps_cmd "$1")" || return 1
  echo "== $c"
  # shellcheck disable=SC2086
  $c
}

# The release notice: the newest version this machine has seen on the registry, kept in
# $LOGROOT/latest-version by a check at most once a day in the background (lib.js, release-latest).
# The environment's CABINET_UPDATE_CHECK as it was before any cabinet.env was read (lib.sh keeps it).
UPDATE_ENV="${CABINET_UPDATE_ENV-${CABINET_UPDATE_CHECK-}}"
# update_on <workspace>: the notice and its check are on: not off in the environment (CABINET_UPDATE_CHECK,
# NO_UPDATE_NOTIFIER, CI), nor in cabinet.local.env or else cabinet.env, read as text and only compared.
update_on() {
  [[ "$UPDATE_ENV" != off && -z "${NO_UPDATE_NOTIFIER:-}" && -z "${CI:-}" ]] || return 1
  local f v=""
  for f in "$1/cabinet.local.env" "$1/cabinet.env"; do
    grep -q '^CABINET_UPDATE_CHECK=' "$f" 2>/dev/null || continue
    v="$(sed -n "s/^CABINET_UPDATE_CHECK=[\"']\{0,1\}\([^\"']*\)[\"']\{0,1\}\$/\1/p" "$f" | tail -1)"; break
  done
  [[ "$v" != off ]]
}
# update_latest <workspace>: the newer version out, or nothing (also when off); starts the day's check when due.
update_latest() {
  update_on "$1" || return 0
  mkdir -p -m 700 "$LOGROOT" 2>/dev/null || return 0
  node "$LIBJS" release-latest "$LOGROOT" "$1/.cabinet/version" 2>/dev/null || true
}
# pin_dir <workspace>: the folder whose package.json pins the kit (the workspace's own package.json, else the
# project's above a cabinet/ workspace), or nothing. The one rule for where a pin lives.
pin_dir() {
  local d="$1"; [[ -f "$1/package.json" ]] || d="$(dirname "$1")"
  ! grep -q '"@tarekraafat/cabinet"' "$d/package.json" 2>/dev/null || printf '%s\n' "$d"
}
# update_cmd <workspace> <latest> <installed kit version>: "<folder>\t<command>" that takes the newer kit
# (the folder: pin_dir), or nothing. In a pinned project the installed kit is the pin's (pin_kit in bin/cabinet).
update_cmd() {
  local pin run="cabinet update"; pin="$(pin_dir "$1")"
  # A pinned project runs its own copy with npx: the cabinet command never runs a workspace's node_modules.
  [[ -z "$pin" ]] || run="npx cabinet update"
  if [[ -n "$2" ]] && node "$LIBJS" version-newer "$2" "$3"; then
    if [[ -n "$pin" ]]; then printf '%s\t%s\n' "$pin" "npm install @tarekraafat/cabinet@latest && $run"
    else printf '\t%s\n' "npm i -g @tarekraafat/cabinet@latest && $run"; fi
  elif node "$LIBJS" version-newer "$3" "$(ws_version "$1/.cabinet/version" 2>/dev/null)"; then printf '\t%s\n' "$run"; fi
  return 0
}
# ws_version <file>: a workspace's .cabinet/version, its first line within the first 64 bytes; exits as head
# does when the file cannot be read. No pipe: under pipefail, "head -c 64 | head -1" could stop with exit 141
# when head -1 was done before the writer, which then died of SIGPIPE (timing-dependent).
ws_version() { local v; v="$(head -c 64 "$1")" || return; printf '%s' "${v%%$'\n'*}"; }
