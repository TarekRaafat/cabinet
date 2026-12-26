# Commands

Every command Cabinet has, its options and defaults, what it changes, and its exit codes. `cabinet help` (or `cabinet` alone) lists them; `cabinet <command> --help` (or `cabinet help <command>`) shows one command's usage and options, and a noun alone (`cabinet role`) shows its verbs. Agents and scripts: `cabinet help --json` gives every command and option, and every command that reports prints JSON (see [Output for agents and scripts](#output-for-agents-and-scripts)).

## Contents

- [How commands are named](#how-commands-are-named)
- Start: [cabinet new](#cabinet-new), [cabinet init](#cabinet-init)
- Daily: [cabinet next](#cabinet-next), [cabinet brief](#cabinet-brief), [cabinet digest](#cabinet-digest), [cabinet list](#cabinet-list), [cabinet doctor](#cabinet-doctor)
- Team: [cabinet role](#cabinet-role), [cabinet handoff](#cabinet-handoff)
- Work: [cabinet repo](#cabinet-repo), [cabinet session](#cabinet-session), [cabinet job](#cabinet-job)
- Safety: [cabinet secret](#cabinet-secret), [cabinet backup](#cabinet-backup)
- Setup: [cabinet bootstrap](#cabinet-bootstrap), [cabinet config](#cabinet-config), [cabinet move](#cabinet-move), [cabinet remove](#cabinet-remove)
- Kit: [cabinet update](#cabinet-update), [cabinet status](#cabinet-status), [cabinet outdated](#cabinet-outdated), [cabinet changelog](#cabinet-changelog), [cabinet completion](#cabinet-completion), [cabinet version](#cabinet-version)
- [Which copy of Cabinet runs](#which-copy-of-cabinet-runs)
- [Workspace scripts](#workspace-scripts): the same commands without the `cabinet` command
- [Output for agents and scripts](#output-for-agents-and-scripts): `--json`
- [Files you can edit](#files-you-can-edit): `cabinet.env`, `jobs/<job>.job`, `cabinet.local.env`, `repos.tsv`
- [Environment variables](#environment-variables)
- [Removing a workspace](#removing-a-workspace)

## How commands are named

Once you know one command, you can guess the next:

- **One word** acts on the workspace as a whole, or on this machine: `cabinet doctor`, `cabinet update`.
- **A noun, then a verb** acts on something the workspace holds: `cabinet role add`, `cabinet repo list`, `cabinet handoff archive`. The nouns are `role`, `handoff`, `spec`, `manual`, `repo`, `session`, `job`, `secret` and `backup`, always singular.
- **The verbs** mean the same on every noun: `add` (put one in, or turn on one the kit has), `remove` (take one out), `list` (show them), `check` (look for problems), and a few a noun needs: `role draft`, `role build`, `handoff attach`, `handoff record`, `spec record`, `handoff archive`, `repo snapshot`, `session start`, `session end`, `job run`, `backup create`, `backup verify`, `backup restore`.
- **The same options everywhere:** `--json` on every command that reports, `--dry-run` on every command that changes the setup or deletes anything, `--yes` (`-y`) on every command that asks.
- **Any workspace, from anywhere:** every command finds the workspace from the folder you are in, upward, so it works anywhere inside the workspace or the project around a `cabinet/` workspace. `cabinet -C <dir> <command>` runs it as if started in `<dir>`, as git does.
- **Exit codes:** 0 done (or nothing found), 1 failed or found a problem, 2 wrong usage (an unknown command or option, a missing value). An unknown command gets one short answer, with the closest command when one is near, never the whole help.
- **The same words without the `cabinet` command:** every workspace has its scripts in `bin/`, named the same way (`bin/role.sh build`, `bin/handoff.sh list qa`), for agents, schedules and machines without the command ([Workspace scripts](#workspace-scripts)).

## cabinet new

```sh
cabinet new [dir] [options]
```

Creates a workspace in an empty or missing folder. In a terminal it asks a question for each setting; options set the defaults, and `--yes` skips the questions.

**Tools first.** `new`, `init` and `bootstrap` first check for the tools Cabinet needs (git, node, npm). When one is missing, they name it and the command that installs it here (`brew install`, or `sudo apt-get`, `dnf` or `pacman` on Linux). In a terminal they offer to run it and go on once it worked; with `--yes` or `--dry-run` they never install, and stop with that command (exit 1).

| Option | Default | Notes |
|---|---|---|
| `[dir]` | asked (`~/dev/<name>`) | Must not exist, or be empty. |
| `--name "Name"` | the folder name | The project's display name. |
| `--slug <slug>` | the folder name, made lowercase with dashes | Lowercase letters, digits and dashes. Refused when another workspace on this machine holds it. |
| `--owner "Name"`, `--email you@example.com` | `git config --global user.name` / `user.email` | The commit author written into `AGENTS.md`. With no identity, setup does not commit. |
| `--roles "qa security ..."` | the seven core roles, and `code-reviewer` when the workspace starts with repos | `chief-of-staff` is always added. `code-reviewer` is on by default when setup starts with product repos (`--repo`, `init` in a project, or a folder of repos), since nothing else reviews the code itself; the chief-of-staff proposes it later for a workspace that gains repos without it. The other optional kit roles, `brand-designer`, `dba` and `auditor`, are off unless named. Builders are never listed here: they come with the repos they own. |
| `--runner <tool>` | the first installed of `claude`, `codex`, `antigravity` (`agy`), `qwen`, `grok`, `opencode`, `cursor`, else `claude` | The agent tool for scheduled jobs. `cursor` means the Cursor CLI, never the editor's `cursor` command. `custom` needs `--runner-cmd`. |
| `--runner-cmd '<command>'` | none | With `--runner custom`: the command to run, using `"$CABINET_PROMPT"` (and `$CABINET_AGENT`). No single quotes. |
| `--model <name>\|off` | off: the tool's own default | The model every run asks the agent tool for, passed with the tool's own `--model` option (`custom` gets it in `$CABINET_MODEL`). A name is letters, digits and `. _ : / @ -`, up to 100, not starting with `-`; anything else is refused. After writing it, setup says whether the tool lists the model ([which tools can](agent-setup.md#models)); a model it does not list is still written. Setup asks for it right after the runner, then for a [light model](#a-light-model-for-some-roles) (Enter keeps none). |
| `--brief-time <when>` | `7:00 AM` | When the brief is written: a time every day (`"7 AM"`), or days and a time, one day (`"fri 4 PM"`) or several (`"sun,mon,tue,wed,thu 8 AM"`), or `off`. See [Schedule times](#schedule-times). |
| `--week-start <day>` | `sunday` | Written into `AGENTS.md` house rules. |
| `--budget <dollars>\|off` | off | A weekly budget in US dollars for the agent runs Cabinet starts, in `cabinet.env`. Asked for every built-in runner ([what agent runs cost](concepts.md#what-agent-runs-cost)). |
| `--price "<input> <output> [<cached>]"\|off` | off | Dollars per million tokens, for a runner that reports only tokens (`codex`, `cursor`, `qwen`, `antigravity`), in `cabinet.env`. Asked after the budget for those runners. |
| `--writing short\|standard` | `standard` | How agents write to you, written into `AGENTS.md` house rules. `short` gives the shortest briefs, questions and answers: answer first, one point per line, three points at most, a decision in three lines. See [writing to the owner](concepts.md#writing-to-the-owner). |
| `--credit-roles off\|on` | `on` | [Credit roles](concepts.md#credit-roles): each commit a role makes in a Cabinet run ends with one line crediting that role beside you, `Co-authored-by: Cabinet <role> <email>`, which shows the Cabinet Team avatar on GitHub. Exactly `off` or `on`. Written into `cabinet.env`; the "Commits." house rule in `AGENTS.md` follows it. |
| `--credit-email <email>\|off` | none | With `--credit-roles on`: your own GitHub noreply email (`<user ID>+<login>@users.noreply.github.com` for a user account, with any capitals GitHub shows in the login; `<user ID>+<app>[bot]@users.noreply.github.com` for a GitHub App, in lower case) in place of the Cabinet Team account's; `off` goes back to it. Refused with credit off. |
| `--backup-dir <folder>` | `off` | Made absolute. Refused when it is inside the workspace or any repo it lists. |
| `--repo <git url>` | none | Repeatable. `https://`, `http://`, `ssh://`, `git://`, `file://`, `git@host:path`, an absolute path, or `./` / `../` (relative to the workspace). Two repos with the same name are refused. |
| `--dry-run` | | Prints everything setup would write and change, then stops: `Nothing was written.` |
| `--yes`, `-y` | | No questions: defaults and options only. |

In a shared `cabinet/` (`init --inside --shared`), the credit roles answer is also kept in this machine's `cabinet.local.env`: each teammate answers for their own machine.

Values written into `cabinet.env` (name, owner, email, backup folder) cannot contain `$`, a backtick, a backslash, a double quote or a line break.

**What it writes:** the project files from the kit's templates (`AGENTS.md`, `cabinet.env`, `HANDOFFS.md`, `OPERATIONS.md`, `README.md`, `repos.tsv`, `jobs/brief.job`, `roles/`, `guides/`, `specs/`, `notes/`, `package.json`, `.gitignore`), the kit files (`CABINET.md`, `bin/`, `.cabinet/`), the built roles (`agents/`, `.claude/agents/`), and `CLAUDE.md` as a link to `AGENTS.md`. Then `git init` and one commit of those files. It records the slug in `~/Library/Logs/cabinet/<slug>/workspace`.

**In a terminal, afterwards:** it offers `npm install` (to download the pinned kit) and `bin/bootstrap.sh` (shown as a dry run first, and applied only when you say yes).

**If it fails part way:** it removes the folder it created, or empties the empty folder it was given, and nothing else.

## cabinet init

```sh
cabinet init [dir] [options]
```

Adds Cabinet to an existing folder (default: the current one). It takes every option of `cabinet new`, and these:

| Option | Notes |
|---|---|
| `--inside` | In a project repo: the workspace is `cabinet/` inside it (the default there). |
| `--private` | With `--inside` (the default): `cabinet/` has its own git; the project's git ignores it and no tracked project file changes. |
| `--shared` | With `--inside`: `cabinet/` is part of the project's repo. Nothing is committed in the project; you review and commit. |
| `--beside` | In a project repo: the workspace is a folder next to it (default `<project>-hq`). |
| `--workspace <folder>` | With `--beside`: where that folder goes. The workspace must sit next to its project: a folder elsewhere is refused with `a beside workspace goes next to its project: choose a folder in <the project's parent folder>` (exit 1, nothing written). |

What it does depends on where it runs (see [layouts](layouts.md)):

| Run in | Result |
|---|---|
| The top folder of a project repo | Inside (private or shared) or beside, asked or from the options. |
| A subfolder of a repo | Refused: run it at the repo's top folder. |
| A folder that is not a repo | The folder becomes the workspace, "around" what is there. The repos it finds in subfolders are listed in `repos.tsv`. |
| A folder that already has a workspace | Refused: use `cabinet update`. |

In every case, existing files are kept and reported, never replaced. Around a folder, a file of its own at a path the kit uses (such as `bin/doctor.sh`) stops setup before anything is written.

**What it reads from a project** (as defaults you can change):

- From `package.json`: the name (scope dropped: `@acme/shop` becomes `shop`), the description (quoted as the project's own words), the repository URL (when the repo has no `origin`), and the `test`, `dev`, `start`, `build`, `lint` and `typecheck` scripts (run with bun, pnpm or yarn when their lockfile is there). A value with shell characters, or a URL that is not a plain git URL, is not used.
- The project's own `AGENTS.md`, `CLAUDE.md` and `README.md`, named as where its rules live.
- The repo's own git `user.name` and `user.email` as the owner.

## cabinet next

```sh
cabinet next [--json]
```

Says what to do next in the workspace you are in, as a numbered list, and changes nothing: missing tools Cabinet needs (step `deps`, with the install command), the `TBD` headings left in `AGENTS.md`, a workspace with no commits, a pinned kit not yet downloaded, a newer Cabinet on the registry (step `update`, with the command that takes it and the folder to run it in when that is not the workspace; see [the release notice](#the-release-notice)), a machine without the push gate or schedules (`cabinet bootstrap`), the credit roles question while it is not answered (`cabinet config --credit-roles`), handoffs waiting on the owner, today's brief (with when it was written) or when the first one comes, and how many problems the doctor finds. Outside a workspace it says how to start one. When nothing waits: `Nothing waits on you.` Each step ends with the command that does it, when there is one.

## cabinet brief

```sh
cabinet brief
```

Writes the brief now: the same as `cabinet job run brief`, which runs `jobs/brief.job` as chief-of-staff and writes `BRIEF.md`, the sign-off queue first. It prints nothing until the agent tool finishes.

## cabinet digest

```sh
cabinet digest [--json]
cabinet digest --write <file> [--notify]
cabinet digest --schedule [<when>|off] [--file <file>] [--notify]
```

One morning read for every workspace on this machine: from each one's latest `BRIEF.md`, the "Sign-off queue" and "Actions for the owner" parts, by their `## ` headings (the chief-of-staff role writes them with these names), and how many handoffs wait on you. It flags a brief older than a day and a half (is the brief job running?), a workspace with no brief yet, and a brief without the "## Sign-off queue" heading. It also shows what each workspace's agent runs cost this week against its budget ([what agent runs cost](concepts.md#what-agent-runs-cost)), each by its own week start, with no line for a workspace whose runner does not report cost, and the week's agent time, the sum of this week's `took` lines in its log folder (every step of `handoff run` and `spec run`, and each agent job's run; a `COMMAND` job such as the pipeline is not counted, since its steps are): `Agent runs this week: $12.40 of the $50 budget (24%), 3 h 10 min of agent time.` (no part for it while there is no such line this week). It reads only, and runs nothing of any workspace: each is read as text with the installed kit's own code (none of its `bin/` scripts, its `bin/lib.sh` or its `node_modules`), so a workspace you did not make cannot run anything on your machine through the digest. A workspace whose `cabinet.env` is not [literal values](#how-cabinetenv-and-job-files-are-read) shows no project name and the rest as usual. You still answer each queue in its own workspace, to that workspace's agent. It starts with one line of counts (decisions, actions and handoffs waiting, briefs late, missing or unreadable, and projects at 80% of their budget or more) and the week's total cost across them, and ends by saying whether it is scheduled.

| Option | Notes |
|---|---|
| `--write <file>` | Write the digest to that file (replaced each time) instead of the screen. |
| `--notify` | Also show a desktop notification with the counts line (`notify-send` on Linux). |
| `--schedule [<when>]` | Write it on a schedule. With no time: every day at 10:00 AM. Or any [schedule time](#schedule-times): `"8 AM"`, `"fri 10 AM"`, `"sun,mon,tue,wed,thu 8 AM"`. Run again to change it. `--schedule off` stops it and keeps the last file. |
| `--file <file>` | With `--schedule`: where it is written. Default `digest.md` in the log folder (`~/Library/Logs/cabinet/` on macOS, `~/.local/state/cabinet/` on Linux), which a scheduled job can always write. macOS may block a scheduled job from writing to Documents, Desktop, Downloads or iCloud Drive until you allow it (System Settings > Privacy & Security > Files and Folders); Cabinet says so when you choose one. |
| `--json` | The digest as JSON (below). |

The schedule is one job for the whole machine, `ai.cabinet-digest` ([launchd, systemd or cron](concepts.md#macos-and-linux)), apart from every workspace's `ai.cabinet.<slug>.*` jobs; it runs this `cabinet` (so install it globally, not only through npx, whose cache can be cleared; run from a copy inside a git repo, such as one pinned in a project, which a commit can change, `--schedule` is refused, except `--schedule off`; from a git checkout of the kit itself it says that a commit there changes what runs) and logs to `digest.log` in the log folder. On macOS the first notification may need you to allow notifications for Script Editor, which macOS uses to show them. Exit 0, or 1 for a bad time, no scheduler, no `node` outside a `node_modules` folder, or a schedule the scheduler would not load.

## cabinet list

```sh
cabinet list [--json]
```

Every workspace on this machine, from anywhere: its slug, project name, kit version (marked `*` when it is not the installed kit), how many handoffs wait on you, what its doctor found when it last ran on this machine, when the latest brief was written, and its folder. It runs nothing of any workspace: each is read as text with the installed kit's own code, as `cabinet digest` reads them. The DOCTOR column is the record each doctor run leaves on this machine (`doctor.tsv` in that workspace's log folder, outside the workspace, so no git sees it): `all good` or `<n> to fix`, with the time of that run, or `not run yet`; `cabinet doctor`, `cabinet next` and the brief run the doctor, so it is usually a day old at most. A workspace is listed once setup or bootstrap has claimed its slug on this machine; `cabinet remove` takes it off the list. A workspace whose folder is gone shows as `folder gone`, with how to free its slug. Changes nothing. Exit 0.

## cabinet push-check

```sh
cabinet push-check [--json]
```

What is ready to push, per repo, before you push: one part for the workspace (when it has its own git) and one for each repo in `repos.tsv`, where it lives. Each part gives the branch and its upstream, every commit not pushed yet (`git log @{u}..HEAD`: short hash and subject) with the handoffs whose Verdict lines name it, `coordination`, or `no handoff`, the size of the change (`git diff --shortstat @{u}..HEAD`), and each of those handoffs as `handoff list --json` sees it: `ready`, or the reviewers `missing`, `blocking` or `stale`, by name. A part ends `ready to push` only when every unpushed commit is on a ready handoff, else `not ready` with the first reason: a commit on no handoff, a handoff not ready, nothing to push, no upstream, a detached HEAD, a repo not on this machine, or `no git` for a [folder without git](layouts.md#folders-without-git); the other parts still print. In the workspace's part only, a coordination commit needs no handoff: one that is not a merge, changes at least one file, and changes only `HANDOFFS.md`, `BRIEF.md`, or files under `handoffs/`, `notes/`, `specs/evidence/`, `specs/qa/`, `specs/security/`, `specs/reviews/`, `specs/design/` or `specs/adr/` (both paths of a rename count). Any other commit, such as a spec, `specs/ROADMAP.md`, `AGENTS.md` or a script, still needs one, and a coordination commit a Verdict line names still waits for that handoff to be ready. It reads local refs only, so run `git fetch` first for an up-to-date upstream: it fetches nothing, pushes nothing and changes nothing. In a terminal, `ready to push` is green and `not ready` red. Exit 0.

## cabinet doctor

```sh
cabinet doctor [--fix [--yes]] [--json]
```

Checks everything: repos, kit files, roles, guardrails for every installed tool, the manual, handoff IDs, secrets in the workspace's files, uncommitted work, schedules, backups. It starts with a summary (`N thing(s) need attention:` and the list, or `All good.`), then the full report. In a terminal the report colors each result's label: `ok` green, `note` blue, `FIX` red. Output to a script or a file has no colors, and none are printed when `NO_COLOR` is set or `TERM` is `dumb` ([color in a terminal](#output-for-agents-and-scripts)); section headings show in bold. Changes nothing in the workspace or your settings (it runs `opencode debug` and `grok inspect`, which may write their own caches). `--fix` then runs the fixes it knows (`bin/bootstrap.sh`, `bin/role.sh build`, `bin/repo.sh snapshot`, and installing missing tools), asking before each unless `--yes`, and checks again. Installing tools always asks in a terminal, even with `--yes`: it changes the machine and can need your password. `--json` prints the results for scripts (see [Output for agents and scripts](#output-for-agents-and-scripts)). Every message is explained in [troubleshooting](troubleshooting.md). Exit 0, or 1 when anything says FIX.

## cabinet role

```sh
cabinet role add <name> [--does "..."] [--owns "..."] [--decides "..."] [--escalates "..."] [--reports-to <role> [--covers "<builders or repos>"]] [--title "..."] [--name "..."] [--function "..."] [--draft] [--dry-run] [--yes]
cabinet role remove <name> [--dry-run]
cabinet role list [--json]
cabinet role draft <name>
cabinet role build [--check]
```

**`add`** turns on a kit role (`cabinet role add dba`), or adds a role of the project's own from as little as its name (lowercase letters, digits and dashes, not a builder's name). For a role of its own, in a terminal with no option given, it asks what the role should do, what it owns, what it may decide on its own and what it must bring to you; Enter skips any of them, and `--does`, `--owns`, `--decides` and `--escalates` give those answers instead. It writes `roles/<name>.md` with your answers word for word under "The owner's brief" (`not said yet` for the rest) and a `TBD` description. Either way the role is turned on through `cabinet config --roles`, which adds its rows to the team tables and builds it. `--owns` (or the answer to "What does it own") is checked against the team table: a repo or path that is already another role's row is refused (exit 1), naming who owns it; a path inside another role's area (`specs/seo/` inside `specs/`) is accepted with a note, since drafting gives the new role its own row there and the most specific row wins. A new role does only what the brief asks until it is drafted. `--draft`, or yes to the question that follows in a terminal, drafts it at once; `--yes` asks nothing; `--dry-run` says what it would do.

When a [light model](#a-light-model-for-some-roles) is set, `add` ends with one line saying which model the role runs on: for a role not in `CABINET_LIGHT_ROLES`, `<name> runs on the main model. To put it on the light one: cabinet config --light-roles "<the current list> <name>"`; for a role in it, `<name> runs on the light model.` With no light model it prints nothing more.

**`remove`** turns a role off: its built files and its rows in the team tables go. It leaves `CABINET_LIGHT_ROLES` as it is: a listed role that is not on the team is a doctor note (`model-light.roles`). A role of the project's own keeps `roles/<name>.md`; delete it to drop the role for good. chief-of-staff is always on. Builders come and go with the repos they own in the team table, not through `role add` or `remove`.

**Committing a role change.** In a workspace with its own git, `add` and `remove` commit what they changed (`roles: <name> on`, `off`, or `added from the owner's brief`), unless the files they touch (`AGENTS.md`, `OPERATIONS.md`, `ORG.md`, `cabinet.env`, `roles/`, `agents/`, `.claude/agents/`) held uncommitted edits of yours: then, and in a shared `cabinet/`, they leave the change for you to review and commit, and say so.

**Sub-teams.** `--reports-to <lead>` adds a role to a lead's sub-team ([concepts](concepts.md#sub-teams)): its lead, on the team, owns its onboarding and settles its disagreements. `--covers "<builders or repos>"` names whose work it reviews for its lead: on a handoff from one of them, its verdict counts for its lead's, and `cabinet handoff run` runs it instead of the lead. It starts with a 30-day trial, during which the lead's PASS is needed too. Both go into a "## Team" section of `roles/<name>.md` (`- Reports to:`, `- Covers:`, `- Trial until:`), kept when the role is drafted; edit it there later. Refused (exit 1): a lead not on the team, the role itself as its lead, `--covers` without `--reports-to`, or a name in `--covers` that is no builder or repo.

**Titles.** `--title "Head of Product"` and `--name "Product Agent"` give a role the title and display name decisions name it by (the sign-off format names each expert by its title where it has one) and the org page shows; `--function "Growth"` places a role in a function of its own on the org page (by default, its lead's, or a kit role's own, or Other). They go into the role's "## Team" section, and they work when turning on a kit role too, written to its notes in `roles/<name>.md`. Plain words only. Edit them there later, then `cabinet role build`.

**`list`** shows every role on the team (kit, optional, builder or project; a project role not yet drafted is marked; its title and display name; for a sub-team role, its lead, what it covers and its trial) and the optional kit roles that are off.

**`draft`** has an agent write the whole role for this project, as `.cabinet/rules/seats.md`, "Drafting a role", says: it keeps your brief, learns the rest from the project, writes the role, lists what it assumed for you to confirm, fills the team table rows and commits. It runs the configured agent tool as chief-of-staff (a few minutes; it may cost money), logging to `~/Library/Logs/cabinet/<slug>/role-<name>.log`. In an agent session, asking the agent to draft the role does the same. Add to the brief at any time and draft again.

**`build`** writes `ORG.md`, the org page (each function with its lead and members; each role's title, what it does, what it owns in the team table, who it reports to, what it covers and its trial), and builds `agents/<role>.md` and `.claude/agents/<role>.md` for every role (and, inside a project, the project's `.claude/agents/` and pointer files); `--check` only reports. Setup, config, update and bootstrap run it for you. It never writes or removes through a link: `ORG.md` and each role file are written to `<file>.cabinet-new` and renamed into place, so an `ORG.md` that is a link becomes a plain file and the file it pointed to is untouched; a role file that is a link, or a file it did not generate, is left as it is (`kept <file>: it is not generated by cabinet`); and an `agents`, `.claude` or `.claude/agents` folder that is a link gets nothing (`kept <folder>: it is a link or inside one, so cabinet writes nothing there`).

Exit 0; 1 when the role could not be added, removed or drafted, or `build --check` finds a role missing or out of date; 2 for a name that is not valid.

## cabinet handoff

```sh
cabinet handoff add --from <name> --to <name> --changed "..."|--changed-file <file> --needed "..."|--needed-file <file> [--depends-on "..."] [--spec <file> | --small] [--model <tier>] [--way-back "..."|--way-back-file <file>] [--evidence <file or URL>]... "<title>"
cabinet handoff attach <ID> [<file or URL>...] [--way-back "..."|--way-back-file <file>] --from <name>
cabinet handoff record <ID> --role <role> <PASS|BLOCK|CHANGES> --commits <hash,...>|none --note <file>
cabinet handoff list [name] [--ready] [--json]
cabinet handoff run <ID> [--retries <n>] [--dry-run]
cabinet handoff run --scheduled
cabinet handoff archive
```

**`add`** files one handoff: appends the entry at the bottom of "Open" in `HANDOFFS.md` with the next free ID for today (`H-20261019-01`, unique across `HANDOFFS.md` and the archives), today's date, status `open` and the template's lines, then commits it on its own (`handoffs: <ID> <title>`). `--depends-on` defaults to `none`. Each value is kept on one line. Text holding `$`, a backtick or a backslash goes in single quotes or a quoted here-document, never double quotes: the shell would run it first. Or write it to a file and give `--changed-file <file>`, `--needed-file <file>` or `--way-back-file <file>`: the value is read from the file byte for byte, with one trailing newline dropped, so no shell ever sees it, and then kept on one line as `--changed`, `--needed` and `--way-back` are. A file path is read from the folder you run it in, else from the workspace. A file that is missing or cannot be read, or a file option given with its plain twin (`--changed` with `--changed-file`, and so on), is refused (exit 2), naming it, and nothing is written. It prints the new ID first. `--to` writes `owner` and `founder` in lower case however they are given (`Owner`, `FOUNDER`, `Owner and qa`), so every command finds the entry; other names are written as given. When `HANDOFFS.md` already has someone else's uncommitted lines, `add`, `attach` and `record` still commit only their own change, with their usual summary: the other lines stay on disk as they were, and what someone staged stays staged and out of the commit. While they make that commit they hold git's own index lock (`.git/index.lock`), so a commit started in the same folder meanwhile is refused, as git refuses any commit while another runs, and goes in when run again. If a commit made another way still lands in that moment, they stop with exit 1 and name both commits. When the lock stays held for 10 seconds (another git command, or a lock file left by a git that was stopped), they leave their change written and uncommitted, and name the lock file. They do the same, saying `not committed`, when the entry they change is itself not committed yet. Two agents filing at once get different IDs: each write takes a lock (`.cabinet/handoff.lock`, holding the writer's process ID). A lock whose writer was stopped (its process has ended, or, for a lock with no process ID, after a minute) is taken over; a writer still running keeps it, even one this user may not signal (another user's, or one outside the agent tool's sandbox). A command that has waited 10 seconds for a lock held by a running writer stops with exit 1, naming the lock, and changes nothing. Entries are filed only this way, never by hand, so no two take the same ID. Two copies of a workspace (a teammate's clone) do not share the lock; `cabinet doctor` flags an ID used twice after they are merged (`handoffs.unique-ids`).

`--model light|standard|strong` sets the entry's tier by hand on its `- Model:` line, which `add` otherwise proposes for every entry to a role ([model and effort per task](#model-and-effort-per-task)); any other word is refused (exit 2) and nothing is written.

`--spec specs/<feature>.md` names the spec the handoff builds, on a `Spec:` line, and refuses (exit 1) unless the spec is committed, `ready` or `building`, and passes `cabinet spec check`: work bigger than a small task is routed only from a spec that is ready to build ([concepts](concepts.md#ready-to-build)). `--small` instead marks a small task (one repo, no contract change, no decision for you, easy to undo) with a `Size: small` line. A handoff to a repo, a kit builder, or a role that owns a repo in the team table needs one of the two (exit 2 with neither, or both). A review entry is not a small task: `--small` with a `--depends-on` holding a handoff ID, addressed to qa, security, design-lead, code-reviewer or dba, is refused (exit 2) and nothing is written, since `run` would not count it as the review. `--small` with `--depends-on` still works for a builder, and for a reviewer with `--depends-on none`. `--small` to a role whose row in the team table holds a path of a [critical area](concepts.md#critical-areas), or lies inside one (`specs/design/` and `workspace/specs/design/`, compared part by part; a row's path is the workspace's unless it starts with a repo), files the entry as usual and prints on stderr, once per area: `<role>'s work under <path> is in critical area <area>, reviewed by <reviewers>: <role> hands on with --depends-on <ID>`.

`--way-back "..."` says how to undo the change once it is pushed, released or published (a down migration, the previous release to put back, a backup ID), or why there is none, on a `Way back:` line. A change to a path under "Hard to undo" in `AGENTS.md` needs it before anyone can pass it (see `record`). It is one line: an empty value or one with a line break is refused (exit 2) and nothing is written; the same holds for the text of `--way-back-file`.

`--evidence`, once for each, attaches what shows the work, so you can check it without reading code: a file (a screenshot, a short recording, saved command output) is copied to `specs/evidence/<ID>/` with a name safe in a link and committed with the entry; an `http` or `https` link is kept as it is. A file named `check-<area>.txt` for an area under "Critical areas" in `AGENTS.md` is refused (exit 2), since that is the name `record` gives the area check's output. The entry gets an `Evidence:` line of links from the workspace root, which open with a click from `HANDOFFS.md` and `BRIEF.md` in an editor or on GitHub. `archive` rewrites them to open from `handoffs/`, and `cabinet digest` to full paths. A file path is read from the folder you run it in, else from the workspace.

**`attach`** adds evidence to an open handoff after it was filed (after a BLOCK, a fix, a missed screen), the same way `--evidence` does: files copied to `specs/evidence/<ID>/`, every link added to the entry's `Evidence:` line, committed. The entry's sender or an addressee may: `--from` must match its `From:` or a name on its `To:` line, so a role attaches what shows the work it was asked for, and a reviewer attaches to the review addressed to it. Anyone else is refused (exit 1) with `<ID> was filed by <sender> to <addressees>: only its sender or an addressee adds evidence or a way back`, and nothing changes. `--way-back "..."` (or `--way-back-file <file>`, read as `add` reads it) adds the entry's `Way back:` line, before its first verdict, or replaces the one it has, with or without files. Only the sender adds a way back, since a reviewer's PASS on a "Hard to undo" path depends on it: from an addressee it is refused (exit 1) with `<ID> was filed by <sender>: only its sender adds a way back`, and nothing changes, files included.

**`record`** writes a reviewer's verdict on an open handoff as one line, `- Verdict: <role> <PASS|BLOCK|CHANGES> <YYYY-MM-DD> <commits> <note>`, with today's date, replacing that role's earlier verdict, and commits it (`handoffs: <ID> <role> <verdict>`). The verdict may be in any case; commits may be joined by commas or spaces. `--commits none` is for work that changes no repo (copy, research, a campaign), and is refused when the handoff is addressed to a repo or a role that builds one, unless every repo it is for is a [folder without git](layouts.md#folders-without-git): the folder itself, or a role whose every repo in the team table is one. A role that builds but owns no repo in the team table is still refused. For a reviewer a [critical area](concepts.md#critical-areas) the work touches names, a PASS first runs that area's check, a command in `tools/`, in the workspace with `CABINET_AREA`, `CABINET_HANDOFF` and `CABINET_COMMITS` set and the run's time limit, never through a shell; a failing check refuses the PASS (exit 1, with its last lines), and a passing one's output is saved as `specs/evidence/<ID>/check-<area>.txt`, or `check-<area>-2.txt` and on when that name is taken, never over a file already there, linked on the entry and committed with the verdict. It refuses when the note is not a committed `.md` file under `specs/` (read from the folder you run it in, else from the workspace), when the role is the entry's sender (the builder never verifies its own work), and a qa PASS on an entry with no evidence: qa records BLOCK instead, or attaches it when the entry is addressed to qa, and the refusal names who may attach (`--from <sender> or --from <addressee>`, each name on `To:`). On a small task, it refuses a PASS whose commits are in more than one repo (or in none on this machine), or change a path `AGENTS.md` guards: a contract's files, written as `` `<repo>/<path>` `` under "Source of truth" in the contracts table, or a path under "Hard to undo". The work goes back to be routed from a spec. A commit counts as the repo's where a local branch contains it (a copy fetched into the workspace does not move it there), and a merge as the files it brings in against its first parent; the same holds for the critical areas and the "Hard to undo" paths below. On any handoff, it refuses a PASS whose commits change a path under "Hard to undo" while the entry has no `Way back:` line, naming the file and the command that adds one (`attach <ID> --way-back "..."`); a BLOCK or CHANGES is recorded as always. `cabinet doctor` names each verdict line in `HANDOFFS.md` that no commit of `record` added (`handoffs.verdict-origin`), as a note.

**How handoffs are read.** One reader in the kit decides, for every command (`list`, `archive`, `run`, `spec run`, the doctor): an entry starts at a `### H-` line under "## Open" and ends at the next line starting `### ` or `## `, so a `## ` section after the entries is no entry's; its status word is the first word of its first `- Status:` line, up to a space or `(`, and is known only as `open`, `acknowledged`, `done` or `rejected`, in lower case (`Done`, `closed`, `in-progress` or no status line are unknown, never closed); the owner is `owner` or `founder` as a whole word of `To:`, in any case (not `owners`); and IDs sort by their date, then their number as a number, so `H-20261107-100` comes after `H-20261107-99`. `cabinet doctor` names each entry with an unknown status word (`handoffs.status`).

**`list`**, without a name: every open handoff with its age in days, oldest first (`?` when it has no date), then by status and ID; an entry with an unknown status word shows too, with its word as written. With a repo or role name (`qa`, `owner`): every entry addressed to it that is not `done` or `rejected`, in full; this is the start-of-session read. `--ready`: only the work ready for you to push (`No handoffs ready to push.` when there is none; with a name, only with `--json`). `--json` gives each entry its readiness too, with `addressees` (the names on its `To:` line, in lower case), `areas` (the critical areas its verdicts' commits or its spec change) and `unreviewed` (`[]` for every entry it lists). `list` shows no done entry, so done work that no review depends on is found by the doctor instead: `handoffs.unreviewed` names each done entry in `HANDOFFS.md` in the shape `run` takes for a role that is not a builder (one addressee on the team, not the owner, filed `--small` or `--spec`, not itself a review) whose status line's commits change a critical area, with that area and its reviewers, and `archive` keeps it under Open.

**Readiness** is computed from the verdicts. An entry needs a verdict from each reviewer it is addressed to, from every reviewer of a critical area it touches, and, for code (sent by a builder, or with a verdict that names commits in a product repo), from qa, security and code-reviewer, and design-lead when a web or mobile builder sent it, each only when on the team; a builder addresses dba (or any other reviewer) when the change touches its subject. The work's commits are every commit any verdict on the entry names (short and full hashes match), and a PASS counts only when it covers them all: after a fix, a reviewer whose PASS names only the earlier commits is `stale` until it records again. An entry is ready when every reviewer it needs has a PASS that counts and none has BLOCK or CHANGES. An entry that needs no review (a decision for you, say) is neither ready nor waiting. PASS, BLOCK or CHANGES written outside a `- Verdict:` line is reported as unread and never counted; the title and the lines the sender wrote (From, Changed, Needed, Depends on, Way back, Evidence, Spec, Size) are not read, so a line asking for a verdict is not one; the status line and any other line are read.

**`run`** moves one piece of work through the steps the team already has, each an agent run with the configured agent tool, so you start no agent by hand. It takes a handoff to one builder (a repo, or the role that owns it), or to one role on the team that is not a builder (design-lead, product-manager, a role of the project's own), filed with `--small` or with `--spec` for a spec that still passes `cabinet spec check`. For work that is not a builder's, that role does the work in the same steps, its step `<role>: works on <ID>`, with the same fix rounds, cost limit, log and spend rows; its commits count in the workspace or in a repo. It refuses, starting no agent: an entry to the owner (`<ID> is addressed to the owner: run takes work for one role on the team`), to more than one name (`<ID> is addressed to <names>: run takes work for one role`), to a name not on the team (`<ID> is addressed to <name>, which is not a role on the team`), and a review of another entry (`<ID> is a review of <work ID>: run <work ID>`). It reads the state (`handoff list --json`) and runs whoever is next:

1. Nothing built yet: no review handoff for the work, or its status line names no commit while it is `open` or `acknowledged`: the builder builds it, hands it on for review with `--depends-on <ID>`, then closes the work entry, naming on its status line each commit it made (`done (2026-11-14) Built in app 1a2b3c4.`), and no commit it did not make, such as a base it built on, which another entry's review covers. A passed review of a plan, a spec or a note that depends on the work never stands in for the build. If the builder ran and the status line still names no commit, the run stops: `<builder> ran but <ID>'s status line names no commit`. One case goes on: the work is filed `--spec` and `spec check` says the plan needs an architect's plan review it has not passed, because the builder wrote or changed the plan and stopped there. Then the run does as `spec run` does: `architect: reviews the plan in <spec>`, and on a PASS the builder's step runs again. It stops when the spec has a problem by then, or is no longer `ready` or `building` (`<spec> is no longer ready to build: <status>: <problems> (bin/spec.sh check <spec>)`), on a BLOCK (`architect blocked the plan in <spec>: the builders revise it (its note says why) and set the spec to ready, then run again`), with no review recorded (`architect recorded no review of the plan in <spec>`), or when a repo has no plan (`<role> wrote no plan for <repo> in <spec>`).
2. Reviewers missing, or stale after a fix: each verifies and records its verdict. A reviewer asked again is told the commits its last verdict covers and the ones made since, and reads only those, as the rules for reviews say; the step it prints names both, as does the builder's fix step for each blocking reviewer. It works them out in each repo: the commits after those the verdict names there, or, in a repo of the builder's that the verdict does not name, the ones made after its newest commit. When it cannot tell (a commit in no repo, or not on its repo's current branch, a product repo whose history git cannot read, or new commits in another product repo that no verdict names), it says so, and the reviewer reads the whole change. Which reviewers run, and what counts as ready, are the same as before.
3. A BLOCK or CHANGES: the builder fixes it, then the blocking reviewers check again. Its prompt asks it to run only the checks the fix touches and attach those logs; the full checks run once, on the last commit before a push. After `--retries` fix rounds (default 2) it stops and leaves it to you. The same reviewer's BLOCK or CHANGES on the work are also counted over every run, from the history of `HANDOFFS.md` (`blocks` in `handoff list --json`): once one reviewer has blocked it more times than `--retries` allows (with 2, at its third), the run stops before another fix round, even a run that has fixed nothing yet, naming the reviewer and the count (`--dry-run` shows it). A scheduled run then skips it until you run it by hand, and `PIPELINE.md` says why; the brief puts it in your sign-off queue: fix it another way, change the work, override the BLOCK, or drop it.
4. Ready: every open review of the work is ready (as `handoff list --ready` says). Its reviews are the entries that depend on it, are not done or rejected, need review, and are neither filed `--small` nor addressed to one builder (`builder` in `handoff list --json`), so a review filed `--spec` counts and a later builder handoff in a spec's chain does not. While one is not ready, the run works on the first such, then looks again. The work is ready to push only when its status line names at least one commit and a ready review covers each one it names (short and long hashes match): a commit is a word of 7 to 40 hex characters on the status line that git finds in a repo in `repos.tsv` as the start of the commit's own ID (a handoff ID, a date, a workspace commit, or a branch or tag named in hex, is never one). It then stops, names every review, and tells you to push, with what the runs cost. Work of a role that is not a builder whose commits are all in the workspace has nothing to push: it ends `<ID> is done: every reviewer passed <reviews>; its commits are in the workspace, so there is nothing to push`. A commit of such work in a repo ends with the ready to push line, as a build does. Otherwise it stops and says why: `<ID> is done but its status line names no commit in a product repo, so nothing was built to push`, or `<ID> names <commits>, which no passed review covers: the builder hands on with --depends-on <ID>; a commit this work did not make, such as a base it built on, comes off its status line`, naming only the commits not covered.

Each agent runs at the tier on the work's `Model:` line, moved up after a BLOCK or CHANGES, and the log names its tier, model and effort before it starts ([model and effort per task](#model-and-effort-per-task)). One run of a piece of work at a time: the run holds `.cabinet/run-<ID>.lock` (`spec run`: `.cabinet/run-spec-<name>.lock`), which holds the file `run` that [cabinet status](#cabinet-status) reads and a `.gitignore` that keeps it out of git; another run of it prints `<ID> is already being run (<lock>; remove the folder, rm -r, if no run is)` and exits 1.

For work of a role that is not a builder, done and naming a commit, with no open review: when its commits are all in the workspace and change no [critical area](concepts.md#critical-areas), it ends `<ID> is done; no review is expected for it`; when they change one, it stops, `<ID> is done, its commits change <area> (<reviewers>), and no review handoff depends on it: <role> hands on with --depends-on <ID>`; when one is in a product repo, it stops as a build does, `<ID> is done, but no review handoff depends on it: the builder hands on with --depends-on <ID>`, since a commit waiting for your push always gets its review. Done naming no commit, it stops: `<ID> is done but its status line names no commit, so nothing was made to review`. A project gets reviews on work in the workspace through a row in "Critical areas" in `AGENTS.md` with a `workspace/...` path: `` | design | `workspace/specs/design/` | qa | the draft | none | `` asks qa to review design-lead's drafts.

It decides nothing itself: it also stops when an agent fails or hits its time limit (`CABINET_JOB_TIMEOUT`), when a builder files no review handoff or sends the work back, or when a reviewer records no verdict. An entry filed `--small` never counts as a review, since a small task may follow another: when the work is done and only such an open entry depends on it, the stop names that entry and says so. Each run is logged in `run-<ID>.log` in the workspace's log folder and recorded in the spend file under the work's ID, so `handoff list --json` gives its `cost_usd`. One run at a time per piece of work. `--dry-run` prints the next step and runs nothing. It may cost money, like any agent run. On an entry whose status word is unknown (`Done`, `closed`, no status line), it runs no agent: it stops, naming the ID and the status line as written, and says to rewrite it as one of `open`, `acknowledged`, `done` or `rejected`.

**How long it takes.** Before its first step, a run prints `Expected for this run: about <D1>, up to <D2>; done about <T1>, by <T2> at the latest (<source>). Each step stops at its time limit, <limit>.`; right after each step's line (and its `Model:` line), `  Expected: about <D1>, up to <D2>; done about <T1>, by <T2> at the latest (<source>).`, with `, the time limit` after `<D2>` when the limit caps it; and after each step, `  took <D>`. Its last line (ready to push, `Stopped:` or `Paused:`) ends with ` Run time: <D>.`, after a `.` added when the line has none. The log gets `run started` before the first step, `<role> took <D>` after each, and the Expected lines as printed. The estimates are worked out each time from this workspace's own logs on this machine, nothing stored and no setting: the typical time and the upper end (the median and the 90th percentile) of the last 20 steps or runs of the same kind, once there are 5, kind being the role, what it does (`builds`, `fixes`, `verifies`, `verifies again`, `routes`, `plans`, `reviews the plan`) and whether the run is a small task's or a spec's, so a review and a fix round count with the work they are for (`from the last <n> like it here`). Below 5, the kit's typical times, measured on Cabinet's own runs: a build about 9 min, up to 1 h; a fix round 15, up to 45 min; qa 4, up to 8; code-reviewer 2, up to 6; security 2, up to 47; design-lead 2; asked again, qa 3, up to 29, code-reviewer 2, up to 4, security 37, up to 56; a small task's run 28 min, up to 2 h 26 min (`the kit's typical time; none like it here yet`, or `<n> like it here so far`). With neither, `Expected: no estimate yet (nothing like it here); it stops at the time limit, <limit>, by <T>.` (`, and no time limit is set.` with none). A step stopped at its time limit counts at its time; one that failed any other way, or that has no took line because its run was cut off, is not counted. `--dry-run` prints the next step's Expected line under it, counted from now: what an agent reads to say how long a role run started by hand should take. Durations read `under 1 min` (a took line or run time), `<n> min` or `<h> h <m> min`; a time on another day shows its date. The doctor notes a kind whose estimates often miss (`runs.estimates`).

**`run --scheduled`** is what the pipeline job runs (see `cabinet config --pipeline`). It takes the work `CABINET_PIPELINE` allows, oldest first (by ID, as above): with `all`, each spec ready to build and not released (as `spec run`), then each handoff filed `--small` that is open or waiting on its review (as `handoff run`). It writes what happened to `PIPELINE.md` in the workspace (untracked, like `BRIEF.md`; the brief reports it): each piece of work and how it ended, its run's last line with its run time, then what the run spent of its limit and how long it took: `Spent $<X> of the $<L> limit for one run, in <D>.` Before each agent it checks the limit, `CABINET_PIPELINE_LIMIT` dollars: once reached, the work is paused, not stopped, and the next run goes on from there. Work whose last run stopped for you (still blocked after its fix rounds, sent back, an agent that left no trace) is skipped, so a run never pays for the same stop twice, until you run it by hand (`cabinet handoff run <ID>`, or `spec run`), which clears it. It runs nothing when the runner is off, when it has no limit, when this week's budget (`CABINET_BUDGET`) is spent, or when the agent tool's cost cannot be counted.

**`archive`** moves every committed `done` or `rejected` handoff to `handoffs/archive-YYYY-MM.md` and commits the move; chief-of-staff runs it daily. An entry with an unknown status word stays, and so does done work the doctor notes as `handoffs.unreviewed` (above): archive prints `<ID> stays under Open: done, its commits change <area> (<reviewers>), and no review handoff depends on it` and moves it once a review entry depends on it. A `## ` section after the entries stays in `HANDOFFS.md` where it is, as written. It commits only `HANDOFFS.md` and the archive files it wrote, never anything else in `handoffs/`. It refuses while `HANDOFFS.md` has uncommitted lines.

`add`, `attach` and `record` write one at a time, and with someone else's uncommitted lines in `HANDOFFS.md` they write but do not commit.

Exit 0 (for `run`: the work is ready to push, or done with nothing to push); 3 when `run` pauses at a scheduled run's cost limit; 1 when `run` stops before that, `add` could not commit (the entry is written), `attach` or `record` refuses (no such open entry, not its sender, a note not committed, the builder's own verdict, a qa PASS with no evidence, a PASS on a small task that was not), or `archive` meets uncommitted lines; 2 for a missing value, an unknown option, a value in the wrong form, or evidence that is neither a file nor an `http(s)` link.

## cabinet manual

```sh
cabinet manual build [--check]
```

**`build`** writes `OPERATIONS.html`, the owner's manual (`OPERATIONS.md`) as one page you open in a browser: a table of contents, a search box that narrows the page to the sections that match, light and dark themes, and each `- [ ]` line as a tick box, remembered in that browser for the day, so a daily list starts fresh. The page holds everything it needs (no fonts, scripts or styles fetched) and works offline. Nothing in the Markdown runs: it is all escaped, and only `http(s)`, `mailto`, relative and `#` links become links. Like `BRIEF.md` it is untracked: setup, `cabinet update` and the brief job (its `AFTER`) rebuild it, and the doctor notes when it is older than `OPERATIONS.md` (`manual.page`). `--check` only reports (exit 1 when it is behind).

## cabinet spec

```sh
cabinet spec check [spec] [--json]
cabinet spec list [--released <repo> [<commit>]] [--json]
cabinet spec record <spec> --role <qa|architect|design-lead> <PASS|BLOCK> --note <file>
cabinet spec run <spec> [--retries <n>] [--dry-run]
```

**`check`** holds every spec in `specs/` (or the one named) to what its status needs (`--json` adds `repos`, `missing_plans`, `plan_review_needed` (whether the plan needs an architect review: more than one repo, or a critical area in `areas`) and `plan_review`, the architect's review of the plan as it is now: `PASS`, `BLOCK`, `changed` (the plan changed since the architect passed or blocked it) or `none`) ([concepts](concepts.md#ready-to-build)). `draft`, `shipped` and `dropped` need nothing. `ready` needs acceptance criteria, no `TBD` in "Rules", every row of the Decisions table answered, at least one repo in `repos` (or a workspace area, for work with no code), only declared critical areas in `areas`, and a qa PASS on the acceptance criteria as they are now. A spec built in a repo whose owner in the team table is the web or mobile builder also needs, while design-lead is on the team, a "Design" section and a design-lead PASS on it as it is now. `building` also needs a plan for each repo (a `### <repo>` part under "## Plan" with something in it) and, for more than one repo or any critical area in `areas`, an architect PASS on the plan as it is now. It prints each spec, its status and its problems (or `ok`). A `building` spec that is released prints `specs/<feature>.md (building): in <repo> <tag>, released: set it to shipped` in place of its problems (each `<repo> <tag>` pair joined by `, `, in the order of `repos`), and is no problem, so it never makes `check` exit 1. Released means: every entry naming the spec on a `- Spec:` line, in `HANDOFFS.md` and `handoffs/archive-*.md`, is `done` or `rejected`; its `repos` name at least one repo in `repos.tsv`; and in each of those, the commits on the Verdict lines of its `done` entries (each a 7 to 40 character hex word that git finds in the repo; others, such as a workspace commit, are left out) are all in a version tag, `v1.2.3` or `1.2.3` with no pre-release suffix. The tag named is the earliest that holds them all, by major, minor and patch as numbers, then by name (`1.0.0` before `v1.0.0`). It only suggests the status: you, or product-manager, set `shipped`. `--json`: `[{spec, status, problems, repos, missing_plans, plan_review_needed, plan_review, released}]`; `released` is `null`, or `{"<repo>": "<tag>"}` for a released spec (`problems` still lists what the spec's status needs). The doctor runs it (`specs.ready`, and `specs.released` for the released ones).

**`list`** shows every spec `check` reads, whatever its status, one per line as `specs/<feature>.md (<status>)`, by file name; nothing when there is none. `--json`: `[{spec, status, released}]`, `released` as in `check`. With `--released <repo> [<commit>]` it lists the specs a release of that repo at that commit (default the repo's `HEAD`) completes, for the release review: each `building` spec whose entries are all `done` or `rejected`, with commits named in that repo, all in the commit's history, that no version tag on another commit already holds. One per line as `specs/<feature>.md`, with ` (<repo>, ... not released yet)` after a spec whose other repos are not released yet, or `No spec ships in this release.` when none. `--released --json`: `[{spec, not_released}]` (`[]` when none). `list` changes nothing and exits 0; 2 for `--released` with no repo, `<repo> is no repo in repos.tsv`, or `<commit> is no commit in <repo>` (on stderr).

**`record`** records a review of a spec under its "## Reviews" heading: qa's of the acceptance criteria (can each be tested as written?), design-lead's of the design, or architect's of the plan. It writes `- Verdict: <role> <PASS|BLOCK> <YYYY-MM-DD> <fingerprint> <note>`, replacing that role's earlier review, and commits the spec (`specs: <feature>.md <role> <verdict>`). The fingerprint is of the part reviewed, so a later change to it shows as unreviewed in `check`, and `cabinet doctor` names, as a note, a line under "## Reviews" that no commit of `record` added (`handoffs.verdict-origin`). The spec and the note must be committed, the note a `.md` file under `specs/`; both are read from the folder you run it in, else from the workspace.

**`run`** moves a spec that passes `check` (`ready` or `building`) until all its work is ready to push, an agent run per step, so you start no agent by hand: chief-of-staff routes it (one handoff per owning builder, filed `--spec`), each builder writes its plan for its repo, naming its design choices, and, for more than one repo or any critical area in `areas`, architect reviews the plan; then each of its handoffs to one builder (`builder` in `handoff list --json`) runs in the order routing set, as `cabinet handoff run` runs one (`--retries` is passed on); a routing request or a review filed `--spec` is not its work. A work entry that is `done`, names no commit on its status line and has no open review (a plan fix, say) is passed over, by name: `<ID> is done and names no commit, with no review: nothing to build or push, passed over`; one that names a commit, or has an open review, is run. When every work entry is passed over it stops with `<spec> has no work that names a commit, so nothing is ready to push`, and its closing line lists only the work it ran. When `check` finds a problem in the spec during the run (its criteria changed after qa passed them, say), it stops with `<spec> is no longer ready to build: <status>: <problems> (bin/spec.sh check <spec>)`. It stops at the first step that does not finish: an agent that fails or leaves no trace, a plan the architect blocked (once the builders change the plan, the architect reviews it again), or a handoff that does not reach ready, and the stop says why: the handoff run's own `Stopped:` line, or, when it refused before a step, its last line, or, when it printed nothing, its exit code and its log. The handoff run's output, its errors too, also goes into the spec's log. Run again after you settle it: work already done is not redone. It ends with what all its runs cost. A released spec (see `check`) is not work: `run`, and `--dry-run`, print `check`'s line for it and exit 1 before any step, and the scheduled runner skips it. Logged in `run-<feature>.log` in the log folder; one run at a time per spec; `--dry-run` prints the next step with its estimate. When the next steps are its work, it prints each work entry's `handoff run --dry-run` output in turn, and the passed over lines, stopping at the first entry that has a step to take; when all its work is ready to push, it ends with the line the real run ends with, without the run time. It writes nothing. Like `handoff run`, it prints what the run and each of its own steps should take and what each took, and its last line ends with its run time ([how long it takes](#cabinet-handoff)). It may cost money.

Exit 0; 1 when `check` finds a spec not ready for its status, `run` refuses a released spec or stops before all its work is ready, or `record` refuses (a file not committed, not a spec, or the spec given as its own note); 2 for a missing value, an unknown option, a role other than qa, architect or design-lead, or a verdict other than PASS or BLOCK.

## cabinet repo

```sh
cabinet repo add <git url> [--apply] [--dry-run]
cabinet repo remove <name> [--dry-run]
cabinet repo list [--json]
cabinet repo snapshot
```

**`add`** adds a product repo: a row in `repos.tsv` and in the team table of `AGENTS.md`, and `<repo>/.github/workflows/` under "Hard to undo" (once, and not when that list is off: a workflow can publish on your next push), through `cabinet config --repo`, with the same checks as setup. Like `config`, it commits the change (`cabinet config: add repo`) in a workspace with its own git that had no uncommitted changes. `cabinet bootstrap` then clones it and gives it a builder; `--apply` runs bootstrap right away. A repo whose folder in the workspace could not be used ([where a repo may live](layouts.md#where-a-repo-may-live)), such as a symlink, is refused with `<name>: <reason>, not used` (exit 1, `repos.tsv` left as it was).

**`remove`** takes a repo out of the workspace: its row in `repos.tsv` and in the team table, and the `<repo>/.github/workflows/` line `add` wrote under "Hard to undo". Its folder, its history and `local/<name>/` are left as they are. `bin/doctor.sh` then notes any open handoff still addressed to it.

**`list`** shows every repo: its owner in the team table, whether it is on this machine (`here`, `missing`, or `no git` for a [folder without git](layouts.md#folders-without-git)), and where it lives.

**`snapshot`** copies each repo's local-only files and `.git/info/exclude` entries into `local/<repo>/`, so they can be reviewed and committed in the workspace. The backup runs it first.

A row that is not used ([where a repo may live](layouts.md#where-a-repo-may-live)) gets a line, `<name>: <reason>, not used`, and nothing is copied for it.

Exit 0; 1 for a repo that is not in `repos.tsv`, a URL setup refuses, or a repo whose folder could not be used; 2 for wrong usage.

## cabinet session

```sh
cabinet session start [name] [--repo <repo>]
cabinet session list [--json]
cabinet session end <name> [--force]
```

A session is a git worktree of a repo: a folder of its own, on a branch of its own, so several sessions (yours, a teammate's, a role's) work in the same repo at once without seeing or sweeping each other's uncommitted changes ([sessions](concepts.md#sessions)). Sessions need git 2.17 or later.

**`start`** creates the folder `sessions/<repo>/<name>/` in the workspace (`cabinet/sessions/...` inside a project) on a new branch `session/<name>`, from the repo's current branch head, and prints the folder to open your agent tool in. A name is 1 to 40 lower-case letters, digits and hyphens, starting with a letter or digit; with none, it is today's date and a number (`2026-10-28-1`). `--repo` names a repo in `repos.tsv`, and may be left out when the workspace has one. The main folder's uncommitted changes stay there: `start` says so when it has some. When the repo's `AGENTS.md` has a `## Session setup` section (installing dependencies, for example), `start` prints it: a new folder needs the setup the repo needs per folder. `sessions/` is ignored by the workspace's git. It refuses a name a session already has, a branch `session/<name>` that exists with no session (with the commands to delete or reuse it), and a repo that is not a git repo.

**`list`** shows each session: its repo, branch, folder, commits ahead of the repo's current branch, uncommitted files, whether it is merged into that branch, and the date it started. A session whose folder was deleted by hand shows as gone, with `git -C <repo> worktree prune`, which you run; the doctor notes it too (`sessions.gone`).

**`end`** shows the session's commits, the handoffs that name them, and the command that brings them into the repo's current branch: `git -C <repo> merge --ff-only session/<name>`, after a rebase or merge when that branch has moved on. You run it, or ask an agent in a session to run it; no Cabinet command merges, rebases or pushes. Then it removes the folder, only when deleting it loses nothing, and keeps the branch. First it lists everything git would delete with the folder: uncommitted and untracked files (also those your git settings hide from `git status`: `status.showUntrackedFiles`, a submodule's `ignore`, a file marked skip-worktree or assume-unchanged), every ignored file (a `.env`, `config/master.key`, a database), repos inside it (a submodule's checkout too), and links (listed, never followed). A repo found inside is only read, and nothing its own git settings name runs (an fsmonitor, a hook, a filter): one that sets a filter of its own is kept as `uncommitted` without asking git for its changes. What the repo names in its `## Safe to delete` section (below) can be rebuilt, so it goes; anything else refuses the whole command, naming each path and why (`uncommitted`, `unpushed`, `stash`, `ignored`), and nothing is removed. Copy or commit what you need, or name what can be rebuilt, then end it again.

`--force` removes the folder anyway, after listing what it would delete. It asks at the terminal, and deletes only when you type `yes`; anything else changes nothing. It is for a person at a terminal: with no terminal (how an agent's command runs, in your own session or not) it is refused, and so is a scheduled run (`CABINET_AGENT` or `CABINET_JOB` set, which every job sets) even at a terminal, with "--force is never used in a scheduled run". With nothing on the list, `--force` asks nothing.

### Safe to delete

A repo names what can be rebuilt (dependencies, build output) in a `## Safe to delete` section of its own `AGENTS.md`, as it names its setup in `## Session setup`:

```md
## Safe to delete

- `node_modules/`
- `build/`
```

One path per line, relative to the repo, written `` `<path>` ``. A path ending in `/` covers its folder. No wildcards, so an entry names exactly what it deletes. An entry that is absolute, holds `..` or holds a wildcard (`*`, `?`, `[`) is not read, and the command says so, naming it. A repo with no such section names nothing safe.

- **A `.env` file or a repo inside a safe folder** is covered only by an entry naming its own path exactly (`vendor/pkg/.env`, `vendor/lib/`), never by the folder's entry. A `.env` file is one whose name starts with `.env` and does not end in `.example`.
- **A repo inside the folder** (a folder holding `.git`) is kept unless an entry names its path exactly, even when it is clean and every commit is pushed, since it can hold ignored files that exist nowhere else. Its line gives the first thing it holds, in the order `unpushed`, `stash`, `uncommitted`, else `ignored`.
- **A session reads the list from the repo's main folder**, never from its own branch, so a session cannot widen its own list.
- An entry inside a folder that is not safe still counts: with only `build/out/` named, `build/out/` goes and the rest of `build/` refuses.
- On `cabinet remove`, a repo the workspace's `repos.tsv` lists, and each session of one, gets that repo's own check (`unpushed`, `stash`, `uncommitted`, its own ignored files) instead of being kept whole; `session end` makes no such exception.
- In a workspace, the files the kit writes untracked there are safe without an entry: `BRIEF.md`, `PIPELINE.md`, `OPERATIONS.html`, `sessions/.gitignore`, `node_modules/` and `cabinet.local.env`.

Work is ready for you to push only when its commits are on the branch you push: `cabinet handoff list --ready` holds back a passed handoff whose commits are only on a session branch, and names the branch, with the `cabinet session end <name>` command that shows how to merge it when the branch is `session/<name>` with a session name; any other branch you merge with git yourself.

Exit 0; 1 for a name already used, an existing branch, a repo that is not a git repo or has no commit, no such session, or a session with uncommitted changes; 2 for a name that is not a session name, a missing `--repo` with several repos, or wrong usage.

## cabinet job

```sh
cabinet job run <job>
cabinet job list [--by-model] [--json]
```

**`run`** runs `jobs/<job>.job` now with the configured agent tool, logging to `<job>.log` in the workspace's log folder (`~/Library/Logs/cabinet/<slug>/` on macOS, `~/.local/state/cabinet/<slug>/` on Linux), and stops it after its time limit (`TIMEOUT`, or `CABINET_JOB_TIMEOUT`), with everything it started, a `COMMAND` job's run too; the log then says `stopped after <n> min: the job's time limit (TIMEOUT in jobs/<job>.job, or CABINET_JOB_TIMEOUT)` and the run exits 1 (124 when run by hand). The limit counts only time the machine is awake: a run the machine slept through is not stopped for it, and a run that ends on its own is never reported as stopped. One run of a job at a time on this machine: a run takes the job's lock first (`<job>.lock` in the log folder, holding the run's process ID), and while it is held, another run of the same job starts nothing, prints `<job> is already running (process <pid>): this run started nothing` (or `process unknown`) on stderr and in the log, and exits 1. Different jobs run at the same time. A lock whose run has ended (stopped with KILL, say) is taken over by the next run; one with no process ID in it, once it is over a minute old. When the after-step (`AFTER`) fails, the log says `after-step failed: see the lines above`, no quiet state is recorded, and the run exits 1, by hand and scheduled. When it ends, by hand or not, its log gets `<job> took <D> (exit <S>)`. By hand it first prints `Expected for this run: about <D1>, up to <D2>; done about <T1>, by <T2> at the latest (from the last <n> like it here).` from the job's last 20 finished runs here, once there are 5 (else `Expected for this run: about <MINUTES> min (the job's own estimate).`), and ends with `Finished in <D> (exit <S>). Open <RESULT>.`; it shows the result too; the scheduler runs the same on the job's schedule, except that a scheduled run of a job with `QUIET_DAYS` is skipped when nothing changed since its last full run (see below). **`list`** shows each job's role, schedule, time limit and [what it cost this week](concepts.md#what-agent-runs-cost), then the week's total and the budget. `--by-model` shows this week's cost per model and effort instead, from every agent run Cabinet started (jobs, `role draft`, `handoff run` and `spec run`), one row each: `<model> <effort> $<dollars>`, `-` for no effort, sorted by model name, with `tool-default` (a run that asked for no model) and then `unknown` (a run recorded before `spend.tsv` had the model, 0.5.1 and older) last; `No runs this week.` when there are none. `--by-model --json` prints `[{model, effort, cost_this_week_usd}]` in the same order, `model` `null` for the tool's default and `effort` `null` for none. `list` without it is unchanged.

Exit 0; 1 when the run failed; 124 when a run by hand was stopped by its time limit; 2 for an unknown or incomplete job.

## cabinet secret

```sh
cabinet secret check [--staged] [--json]
```

Looks for keys, tokens and passwords in the workspace's own files (tracked, and new files git does not ignore; not the product repos, which have their own git): private key blocks; AWS, GitHub, Slack, Stripe live, Anthropic, OpenAI, Google API and npm keys; and lines that set a password, secret, token or API key to a value that is not a placeholder (`<...>`) or a variable (`$X`). It prints each file and line with the kind of secret, never the value. Every file name is read, also one git quotes (with letters outside ASCII, such as `café.md`, or a double quote in it). A file it cannot read (no permission) is reported as `<file>:0: a file the check could not read`, which counts as found, so nothing is skipped without a word. A false alarm: add `not-a-secret` anywhere on its line. `--staged` checks only the lines staged for the next commit; the workspace's pre-commit hook runs it ([guardrails](guardrails.md#what-bootstrap-installs)). Exit 0, or 1 when something is found (with `--staged`, the commit is refused).

## cabinet backup

```sh
cabinet backup create [folder]
cabinet backup verify [folder] [--json]
cabinet backup restore <archive> [dir] [--force]
```

**`create`** writes one encrypted archive now ([backups](backups.md)); the default folder is `CABINET_BACKUP_DIR`, and the schedule runs the same. **`verify`** writes nothing there: it restores the newest archive into a temporary folder, checks each repo against the workspace, and deletes the copy ([backups](backups.md#checking-it)). **`restore`** rebuilds the workspace and its repos from an archive, never losing a file; outside any workspace it runs the installed kit's copy, since a new machine has no workspace yet. It starts by naming the backup's date. It reads the whole archive before it writes anything, then lists every path in the way in the folders it writes over (`differs`: a file with other content, or one the archive deletes; `file-in-way`: a file or link where a folder goes; `folder-in-way`: a folder or link where a file goes) and moves each to `recovered/<archive>/<repo>/` (`<repo>-2`, `-3`, ... when that exists, so a second run never writes over the first's), with the same check `remove` and `session end` use. **`--force`** deletes them instead, after listing them: it asks at the terminal (`/dev/tty`) and deletes only when you type `yes`; anything else, no terminal (how an agent's command runs) or a scheduled run (`CABINET_AGENT` or `CABINET_JOB` set) changes nothing and exits 1. An archive member with an absolute path or a `..` part, or a `.env` file whose name starts with `-`, is refused, naming it, before anything is written ([backups](backups.md#restoring)).

Exit 0; 1 with no passphrase, no archive, (for `verify`) a problem found, or (for `restore`) a member outside its folder or a `.env` file named with a leading `-`, uncommitted changes that do not apply, or `--force` not answered `yes`; 2 for a missing, relative or inside folder, or a keep count under 1.

## cabinet bootstrap

```sh
cabinet bootstrap [--dry-run] [--no-schedules | --schedules]
```

Sets up this machine for the workspace: clones missing repos, restores local-only files, links `CLAUDE.md`, gives each repo whose owner is `TBD` a builder ([concepts](concepts.md#the-team)), builds the roles, installs the guardrails ([guardrails](guardrails.md)) and the workspace's secrets check before each commit, and adds, updates or removes the schedules to match `jobs/` and the backup setting. A job file that is not [literal values](#how-cabinetenv-and-job-files-are-read) gets no schedule and keeps one it has, and a file in `jobs/` whose name is not a job name gets none. Before the schedules, it lists every [command in the workspace's files](#commands-in-the-files) not yet approved on this machine; at a terminal it shows each one's full text and asks `Approve it on this machine? [y/N]`, and without one it prints each as `not approved` and approves nothing. `--dry-run` only prints. `--no-schedules` stops and from then on skips the jobs' schedules on this machine, for a workspace whose jobs another machine runs (a teammate's, in a shared workspace); `--schedules` undoes it. Both are saved in `cabinet.local.env`. The backup schedule is not affected. Each schedule has the installed `cabinet` [check the kit files](guardrails.md#what-a-shared-workspaces-files-can-do) before the job runs, so bootstrap looks for one: the copy you ran, then each `cabinet` on `PATH`, then the one the workspace's schedules already name, never [a copy a commit can change](guardrails.md#what-a-shared-workspaces-files-can-do) or one in npx's cache. With none it names what it passed over, writes the schedules, which refuse every run, and ends with exit 1. Safe to rerun. Exit 0, or 1 when any step did not complete (each one says why).

## cabinet config

```sh
cabinet config [options]
```

Changes a workspace's settings after setup: the whole setup at once. To change one thing, the noun commands are shorter (`cabinet role add`, `cabinet repo add`). Run it in the workspace, or in the project's top folder when the workspace is `cabinet/` inside it (or name it: `cabinet -C <dir> config`). In a terminal it asks the setup questions again with the current answers as defaults, lists the changes, and asks before writing. In a workspace that pins another version than this copy, it changes nothing, exits 1 and prints `npx cabinet config`, to run with the same options ([which copy runs](#which-copy-of-cabinet-runs)).

Options: `--name`, `--slug`, `--owner`, `--email`, `--roles`, `--runner`, `--runner-cmd`, `--model <name>|off` (the model every run asks for, see `new`; `config` says whether the tool lists it after a new model or a new runner), `--model-light <name>|off` and `--light-roles "<roles>"` ([a light model for some roles](#a-light-model-for-some-roles)), `--tier <tier> "<model>[ <effort>]"|off` ([model and effort per task](#model-and-effort-per-task)), `--brief-time`, `--week-start`, `--writing`, `--credit-roles off|on` and `--credit-email <email>|off` ([credit roles](concepts.md#credit-roles); with `--yes`, a workspace from before the setting keeps it unset until you give one), `--update-check off|on` ([the release notice](#the-release-notice); written to `cabinet.env` only when given, and never carried over; with `--this-machine`, to `cabinet.local.env`, which `--this-machine --clear` removes), `--hard-to-undo "<repo>/<path> ..."|off` (paths a small task never touches, see below), `--pipeline off|small|all`, `--pipeline-limit <dollars>` and `--pipeline-time <when>|off` (the scheduled runner, see below), `--backup-dir`, `--backup-time <time>` (like `"1 PM"`), `--budget <dollars>|off` (a weekly budget for the agent runs Cabinet starts, like `20` or `12.50`), `--price "<input> <output> [<cached>]"|off` (dollars per million tokens, for a runner that reports only tokens), `--repo` (adds a repo, as `cabinet repo add` does), `--apply` (run `bin/bootstrap.sh` without asking), `--dry-run` (list the changes and write nothing), `--yes`.

**Committing the change.** In a workspace with its own git that had no uncommitted changes before, `config` commits what it changed (`cabinet config: <the settings changed>`): only the files that run wrote, each for the settings that change it. `cabinet.env` always; `AGENTS.md` for the project name, the owner, the week start, writing to the owner, credit roles (when its house rule changes), hard to undo, the roles or a new repo; `OPERATIONS.md` for the name, the slug or the roles; `package.json` for the name or the slug, when it is the workspace's own (`private`, named `<slug>-workspace`); under `jobs/`, the job files it wrote: `brief.job` for the brief time, `pipeline.job` when the scheduled runner is first turned on, when its time changes or when it was deleted (a mode change alone writes none), and for the slug each job that names it (the rewrite changes no other); `HANDOFFS.md`, `README.md` and `specs/ROADMAP.md` for the name (`README.md` for the slug too); `repos.tsv` for a new repo; the role files under `ORG.md`, `agents/` and `.claude/agents/` that the role build changed, added or removed, for the roles or the name, or when `bootstrap` ran; and `CLAUDE.md` only when that `bootstrap` linked it because it was missing (a `CLAUDE.md` that was already there, a plain file included, is left alone). A change someone else makes while it runs, in one of the files that run wrote, goes into that commit; a change anywhere else stays theirs to commit. When the workspace already held uncommitted changes, or the workspace is committed with a project (a shared `cabinet/`), it leaves the change for you: review with `git diff`, then commit.

**For this machine only:** `cabinet config --this-machine --backup-dir <folder>|off [--backup-time <time>]` writes the backup settings into `cabinet.local.env` instead of `cabinet.env`, so they apply on this machine and are never committed. In a shared workspace, each teammate picks their own backup folder, or none. `cabinet config --this-machine --credit-roles off|on` answers the credit roles question for this machine; in a shared workspace a machine credits nothing until it has answered, and off for everyone wins: while the project's setting in `cabinet.env` is off or not set, no machine credits, and a machine's on counts only while the project's setting is on. `cabinet config --this-machine --clear` makes this machine follow `cabinet.env` again. With `--this-machine`, no other setting can be changed (they are shared by every machine), and nothing is asked.

**What it changes:**

| Setting | Where |
|---|---|
| Name | `CABINET_PROJECT`, and the titles setup wrote in `AGENTS.md`, `HANDOFFS.md`, `OPERATIONS.md`, `README.md`, `specs/ROADMAP.md`, plus the workspace's own `package.json`; rebuilds the roles, so the heading of `ORG.md` names the project |
| Slug | `CABINET_SLUG`; stops the old schedules, renames them in `OPERATIONS.md`, `README.md` and `jobs/*.job`, claims the new slug and releases the old one, carries this week's spending to the new log folder (so the weekly budget still holds; old logs stay in the old folder), and says to add the backup passphrase under the new name and keep the old one while any archive named with the old slug is kept |
| Owner and email | the "Commits" line in `AGENTS.md` |
| Roles | `CABINET_ROLES`, the team tables in `AGENTS.md` and `OPERATIONS.md` (a dropped role's row leaves; a returning kit role's row comes back; a project role gets a `TBD` row), and the built roles |
| Runner | `CABINET_RUNNER`, `CABINET_RUNNER_CMD` |
| Model | `CABINET_MODEL` (`off` writes it empty); a value carried over that is not a model name stops `config`, naming it and `cabinet config --model off` |
| Light model | `CABINET_MODEL_LIGHT` (`off` writes it empty) and `CABINET_LIGHT_ROLES`: the first light model set where `cabinet.env` has no `CABINET_LIGHT_ROLES` line also writes the default list; a list already there is kept. A light model, given or carried over, that is not a model name, or a listed name that is not a role name (lowercase letters, digits and dashes), stops `config` and writes nothing |
| Brief | `WHEN` in `jobs/brief.job` |
| Week start | the house rule in `AGENTS.md` |
| Writing | the "Writing to the owner" house rule in `AGENTS.md` (added after the week start when an older `AGENTS.md` lacks it) |
| Credit roles | `CABINET_CREDIT_ROLES`, `CABINET_CREDIT_EMAIL` (dropped when credit turns off), this machine's answer in `cabinet.local.env` when it keeps one (always, in a shared workspace), and one sentence of the "Commits." house rule in `AGENTS.md`: the kit's two wordings swap, and the rest of the line stays. A line that holds neither is left as it is, with a message: it needs your own edit |
| Hard to undo | the list under "Hard to undo" in `AGENTS.md`, keeping the section's other text (the section is added before "House rules" when an older `AGENTS.md` lacks it); `off` writes `- none` |
| Backups | `CABINET_BACKUP_DIR`, `CABINET_BACKUP_TIME` |
| Budget and price | `CABINET_BUDGET`, `CABINET_PRICE` |
| Scheduled runner | `CABINET_PIPELINE`, `CABINET_PIPELINE_LIMIT`, and `WHEN` in `jobs/pipeline.job` (made the first time it is turned on; turning it off leaves it, doing nothing) |
| Repos | new rows in `repos.tsv` and the team table in `AGENTS.md` |

**The scheduled runner** moves ready work through build and review while no one watches: each run is `bin/handoff.sh run --scheduled`, from `jobs/pipeline.job`. It is off until you turn it on. `small` lets it move handoffs filed `--small`, builds and work for a role that is not a builder alike (each starts an agent and spends against the limit); `all` adds every spec that `cabinet spec check` finds ready or building. Turning it on needs `--pipeline-limit`, what one run may spend, and a runner whose cost Cabinet counts (claude, grok or opencode, or a token runner with `--price`), or the limit could not hold. `--pipeline-time` sets when it runs (default `10:00 PM`; `off` runs it only by hand: `cabinet job run pipeline`). In a terminal, `config` asks for all three.

**Hard to undo** is the list of paths where a change is hard to undo, such as migrations and public API files: a handoff marked small never touches them ([ready to build](concepts.md#ready-to-build)). Each is `<repo>/<path>`, for a repo in `repos.tsv`; a path ending in `/` covers its folder. It is refused when the repo is unknown, the path has characters other than letters, digits, `.`, `_`, `-` and `/`, or the repo is on this machine and the path is not in it. In a terminal, the question shows what the repos on this machine hold that looks hard to undo (`migrations/`, `db/migrate/`, `prisma/migrations/`, `supabase/migrations/`, `alembic/versions/`, an `openapi` file), as the default when nothing is set yet; nothing is written until you answer, and `--yes` keeps the current list. Editing the section by hand works too.

Roles the project defines itself (`roles/<role>.md` with frontmatter) are accepted and asked about; a role's name, and so its file name, is lowercase letters, digits and dashes, and a file under `roles/` with any other name is not a role (`config` says so, naming the file). Before it writes anything, `config` checks every setting it writes back to `cabinet.env`, the ones you did not change included: a value holding `$`, a backtick, a backslash, a double quote or a line break stops it with the setting and the value named, and nothing is written. `--runner-cmd` is the exception, written in single quotes, and takes no single quote instead. Layout and visibility (inside, beside, private, shared) are not changed by `config`. When nothing changes, it prints `Nothing to change.` and writes nothing.

### A light model for some roles

`--model-light <name>` sets a second, lighter model (`CABINET_MODEL_LIGHT`) for the roles in `CABINET_LIGHT_ROLES`. Every other role runs on `--model` (the tool's default when that is off), whatever kind it is and whenever it was added: a kit role, one turned on later, a role of the project's own or a sub-team role. The first light model set where `cabinet.env` has no list also writes the default list: chief-of-staff, product-manager, design-lead and finance, those of them on the team then. A list already there is kept. `--light-roles "<roles>"` sets the list; `""` puts no role on the light model.

Which model a run gets (a scheduled job, a step of `handoff run` or `spec run`, `role draft`): a job's `MODEL` line, then the light model for a listed role, then `--model`, then the tool's default. With Claude Code as the runner, `role build` also writes the model into each role's file in `.claude/agents/` as a `model:` line, so sessions use it too: the light model for a listed role, `--model` (when set) for every other. A role of the project's own whose frontmatter has a `model:` line keeps it, and `roles/` is never changed. Another runner gets no `model:` line, and the lines Cabinet added go at the next `role build`.

`--model-light off` turns it off. With no light model, every run and every role file is exactly as it was before the setting existed, whatever `CABINET_LIGHT_ROLES` holds. The doctor checks the name as it checks `--model` (`model-light.name`, `model-light.exists`) and notes a listed role that is not on the team (`model-light.roles`).

### Model and effort per task

`--tier <tier> "<model>[ <effort>]"` names the model, and optionally the effort, of one of three tiers: `light`, `standard` and `strong` (`CABINET_TIER_LIGHT`, `CABINET_TIER_STANDARD`, `CABINET_TIER_STRONG`). `--tier strong off` removes that line. The model and the effort are each a model name (letters, digits and `. _ : / @ -`, up to 100, not starting with `-`), one space between; a tier other than the three, a third word or an empty part is refused and nothing is written. With a tool that lists its models, `config` says whether it lists the tier's model, as for `--model`. A tier you have not set is filled from today's settings: `light` from `--model-light`, else `--model`; `standard` and `strong` from `--model`; with no effort. So with no tier set, every run uses the model it used before tiers.

Each handoff to a role gets a line `- Model: <tier> (<reason>)` from `handoff add`, the tier proposed from facts Cabinet records ([the rule](concepts.md#model-and-effort-per-task)): `strong (critical area: <area>[, <area>])` when its spec has a critical area, else `light (role in CABINET_LIGHT_ROLES)` when every addressee is in that list, else `standard (default)`. `handoff add --model <tier>` sets it by hand, as `(set when filed)`. You change the tier by editing the line's word; the reason in brackets is never read. An entry to `owner` gets no line.

`handoff run` (by hand, in the scheduled runner and under `spec run`) runs the builder and every reviewer not in `CABINET_LIGHT_ROLES` at that tier, one tier up for each BLOCK or CHANGES recorded on the work and its reviews (`blocks` in `handoff list --json`, kept after a later PASS), never above `strong`; a reviewer in `CABINET_LIGHT_ROLES` runs at `light`. Before each agent, its log (and `PIPELINE.md` in a scheduled run) says `Model: <tier> (<model or "tool default">, effort <effort or "tool default">): <reason>`, ending `; up <n> after <m> BLOCK or CHANGES` once there is one. A word that is not `light`, `standard` or `strong` stops the run before any agent: `<ID>: "Model: <word>" is not a tier (light, standard, strong): edit the line`, on stderr and in the log, each control character shown as `?`. An entry with no `Model:` line (filed before tiers) runs on the models it ran on before. Scheduled jobs, `role draft` and the agents `spec run` starts itself (routing, plans, the architect's review) keep `MODEL`, `--model` and the light model; a job never uses a tier. Cabinet never picks a model or an effort itself: only those you set.

The effort reaches the tool through its own option, as its own argument, for the tools that have one (`claude`, `antigravity`, `grok`; [agent setup](agent-setup.md#models)); a custom runner gets it in `$CABINET_EFFORT`, unset when the tier has none. A tool with no effort option runs without it, and the doctor notes `tier.effort`. Cabinet does not check a level against a tool's levels: one the tool refuses fails that agent's run, and the run stops as for any failed agent. The doctor checks each tier as `--model` is checked (`tier.exists`).

## cabinet move

```sh
cabinet move <new-path> [--dry-run]
```

Moves a workspace folder and updates what remembers its path: Claude Code's memory and trusted folders, Codex's trusted folders, the schedules, this machine's record of the kit files, and each [session](#cabinet-session) (it runs `git worktree repair` with the sessions' new folders; with a git older than 2.30 it prints that command for you to run after updating git). Refused for the inside and beside layouts (an `inside` [the disk does not confirm](layouts.md#a-layout-the-disk-does-not-confirm) too, with what to put back), and, before anything changes, when a row of `repos.tsv` names its repo by a relative path that leaves the workspace (such as `../app`), which would point nowhere after the move: it names each such row; move that repo inside the workspace, fix its path in `repos.tsv`, commit, and move again. Before it changes `~/.claude.json` or Codex's `config.toml`, it copies the file to `<file>.bak.<time>` beside it; when that copy cannot be written, the move stops there and changes nothing more, with `stop: could not back up <file>: <reason>`. A move that stops for any reason once the folder has moved also prints `stop: the folder has already moved to <new-path>, and its schedules are stopped: run <new-path>/bin/bootstrap.sh once the problem above is fixed`. Exit 0, or 1 when refused or stopped.

## cabinet remove

```sh
cabinet remove [--dry-run] [--yes] [--force] [--delete-key]
```

Removes the workspace you are in from this machine (another one: `cabinet -C <dir> remove`). First, before it shows or asks anything, it checks that deleting the folder loses nothing, with the same check as `session end`: it lists everything the folder holds that is found nowhere else, uncommitted and untracked files, commits on no remote, a stash, ignored files and repos inside it (sessions included), and refuses the whole command, naming each path and why (`uncommitted`, `unpushed`, `stash`, `ignored`, `no-git` in a folder with no git), unless the workspace's `AGENTS.md` names it in its [`## Safe to delete`](#safe-to-delete) section. A repo `repos.tsv` lists, and each of its sessions, gets that repo's own check, so a clean one with every commit on a remote never refuses. Inside a project, only the workspace folder's own paths count, never the project's other work. Nothing is removed on a refusal: the schedules, the log folder and the backup key stay too. Then it prints the plan:

- stop and delete the workspace's own schedules (a schedule is its own when it runs this workspace's `bin/`; another workspace's are never touched);
- delete its log folder (`~/Library/Logs/cabinet/<slug>/` on macOS, `~/.local/state/cabinet/<slug>/` on Linux), which frees the slug;
- the backup passphrase and archives stay, unless `--delete-key` (archives always stay);
- inside a project, private: remove the pointers in `CLAUDE.local.md`, `QWEN.local.md` and an untracked `AGENTS.md` (a file left empty is deleted), the role files setup built in `.claude/agents/`, and their `.git/info/exclude` lines, so the project is as it was before `init`;
- inside a project, shared: remove the "Agent team" section from `AGENTS.md` and `CLAUDE.md` and the `@tarekraafat/cabinet` devDependency; you commit that change;
- inside a project, either way, nothing is deleted through a link: when the project's `.claude` or `.claude/agents` is a link, its role files are kept (`kept the role files in the project's .claude/agents: <folder> is a link`), and so is a role file that is a link (`kept .claude/agents/<role>.md in the project: it is a link`);
- when `cabinet.env` says `inside` but the folder is not named `cabinet` or the folder above has no `.git` ([A layout the disk does not confirm](layouts.md#a-layout-the-disk-does-not-confirm)), leave the folder above as it is. The plan says so, and that anything Cabinet wrote there stays: if it is this workspace's project, type anything but the slug, put back its `.git` or the folder name, and run it again;
- delete the workspace folder.

Inside a project whose git cannot be read (a broken `.git` file, a folder another user owns), it stops before all of this and removes nothing: repair the project's git, then run it again.

| Option | Notes |
|---|---|
| `--dry-run` | Print what the folder holds (`ok` lines: safe to delete; `keep` lines: found nowhere else), then the plan, and change nothing. Exit 1 when anything would be kept. |
| `--yes`, `-y` | Do not ask. Without it you type the slug to confirm. |
| `--force` | Delete what is not safe to delete anyway, after listing it. It asks at the terminal, before the slug, and deletes only when you type `yes` (`--yes` never answers it); anything else changes nothing. With no terminal (how an agent's command or a script runs) it is refused, and so is a scheduled run (`CABINET_AGENT` or `CABINET_JOB` set) even at a terminal. With nothing on the list, it asks nothing. |
| `--delete-key` | Also delete the backup passphrase `cabinet.<slug>.backup` from the keychain or secret store, and its passphrase file if there is one. |

The guardrails in your agent tools stay, since other workspaces use them. Exit codes: 0, or 1 when refused or not confirmed.

## cabinet update

```sh
cabinet update [--force]
```

In a workspace that pins another version than this copy, it changes nothing and exits 1. A pin older than this copy gets `npm install @tarekraafat/cabinet@<this copy's version> && npx cabinet update`, which moves the pin first, since `npx cabinet update` alone would run the pinned copy again; a newer pin, or one whose version does not compare, gets `npx cabinet update`, which runs the pinned copy ([which copy runs](#which-copy-of-cabinet-runs)).

Otherwise it first asks the registry whether a version newer than the installed kit is out. When one is, it says so and prints the command that takes it for this install, the one [`cabinet outdated`](#cabinet-outdated) gives (and the folder to run it in, for a pinned kit), then goes on with the installed kit. It installs nothing and asks nothing. The request stops after 10 seconds, and when the registry cannot be reached, or the [release notice](#the-release-notice) is off, nothing is said and the update goes on.

Before it changes anything, it reads the workspace's format, `.cabinet/format` (one whole number; a workspace with none is format 0, as every workspace before 0.5.0 is). A workspace set up by a newer Cabinet, whose format is higher than the kit's, is refused with `this workspace was set up by a newer Cabinet (format <n>); update the kit first`, and a format file that does not hold a whole number is refused too; either way nothing changes (exit 1). An older format is brought up to the kit's: from 0 to 1 that needs no step of its own. Setup and `update` write the kit's format just before `.cabinet/version`. A `.cabinet` that is a link, or a `.cabinet/version` or `.cabinet/format` that is a link or not a plain file, is refused with nothing changed, and so is `cabinet init` in a folder that already holds either file in any form: neither is ever read or written through a link. The same goes for `.cabinet/manifest`, which `update` also needs to be there.

Then it checks every kit file before it writes any (the files `core/kit-files` lists in the kit, and no others), through the same check `session end`, `remove` and `backup restore` use (`node scripts/lib.js delete-plan kit`). A kit file edited in the workspace (`edited`), or a file at a kit path the kit never placed (`not-kit`, which includes a link, or a path under a linked folder such as `bin`), is never replaced: it lists each one with its word, changes nothing at all, keeps the old version and exits 1. A file the kit no longer ships is removed when nobody edited it; an edited one stays as it is and is no longer managed, which is not a refusal. With nothing kept, it writes each kit file to `<path>.cabinet-new` beside it and renames it into place, so a job running a script during the update keeps the copy it started with, then writes `.cabinet/manifest` the same way. Then it rebuilds the roles and `OPERATIONS.html`, and only then writes `.cabinet/format` and `.cabinet/version`: when a step after the copy fails (the role build or the manual build included), it says `half updated: run cabinet update again`, keeps the old version and exits 1, and running it again finishes the update. Then it prints every changelog section between the workspace's old version and the new one.

`--force` replaces the `edited` and `not-kit` files with the kit's after listing them: it asks at the terminal and replaces them only when you type `yes`. With no terminal (how an agent's command runs) it is refused, naming `--force` and the terminal, and in a scheduled run it is refused with `--force is never used in a scheduled run`; either way nothing changes. A path under a linked folder is never written, `--force` or not. With nothing on the list, `--force` asks nothing. In a workspace with its own git it then commits the update (`cabinet: update to <version>`, with the pin in `package.json` and its lockfile; when `package.json` holds other edits of yours, it leaves `package.json` and its lockfile out and prints the commit for them, naming `package-lock.json` only when git tracks it), unless the files it rewrites (`.cabinet/`, `CABINET.md`, `bin/`, `agents/`, `.claude/agents/`, `ORG.md`) held uncommitted edits of yours: then, and in a shared `cabinet/`, it ends with the exact `git add` and `git commit` to run. When the workspace was already on that version and nothing changed, it ends with `Nothing changed: the workspace was already on <version>.`, git or not. Otherwise, with nothing to commit (no git of its own, or a private `cabinet/` the project ignores), it ends with `Updated to <version>.`

A workspace on a newer version than the kit you ran is left as it is, exit 1, naming both versions and what to install, so an older Cabinet never undoes a teammate's update. `--force` goes back to the older version after asking once at a terminal (`Type yes to go back to <version>`), with any edited files listed in the same question.

`cabinet update` also writes this machine's record of the kit files, which [scheduled runs check them against](guardrails.md#what-a-shared-workspaces-files-can-do), even when the workspace is already on the installed version. A copy in a project never writes it: an installed `cabinet` of the same version does, and with none, `update` ends with the command to run (`npm i -g @tarekraafat/cabinet@<version> && cabinet update`). It does not run `cabinet bootstrap`.

## cabinet status

```sh
cabinet status [--json]
```

Prints the workspace's kit version, the installed kit's version, and every kit file edited in the workspace; when a newer Cabinet is out ([the release notice](#the-release-notice)), `latest: cabinet <version>` and `Run: <command>`; and when the workspace pins another version, `pinned: cabinet <version> in <folder>; npx cabinet runs it` ([which copy runs](#which-copy-of-cabinet-runs)). Then `runs in progress:` and one indented row per run Cabinet started that holds its lock now (`handoff run`, `spec run`, a job): `<role> on <work>: <runner>, <model or tool default>, effort <effort or tool default>, since <start>, <n> min <n> s, <state>`, the state `running`, or `stale` when its process is gone (a run stopped with KILL: its lock stays, and blocks the next run of that work until you remove the folder with `rm -r`); with none, `  no runs in progress`. Each run writes into its lock, `run-<ID>.lock` or `run-spec-<name>.lock` in `.cabinet/` or `<job>.lock` in the log folder, a file `run` (`key=value` lines: kind, work, role, runner, model, effort, pid, started), rewritten before each agent starts; a lock whose file is not in that form (an empty folder from an older kit, a file edited by hand) is listed with `state` `unknown` and `?` for the rest, and nothing read from it reaches the terminal unchecked. `status` only reads: it never removes or changes a lock. Sessions the owner opens in an agent tool are not runs the kit starts, so they are not listed. `--json` prints `{workspace, version, kit_version, kit, edited, latest, runs}`; `latest` is `null` when the newest is unknown, not newer than the workspace, or the check is off; `runs` is `[{kind, work, role, runner, model, effort, pid, started, seconds, state}]` (`kind` `handoff`, `spec` or `job`; `started` ISO 8601; `role` `null` before its first agent; `model` and `effort` `null` for the tool's default; every value but `state` `null` for an `unknown` one), `[]` with none.

## cabinet outdated

```sh
cabinet outdated [--json]
```

Compares the workspace's kit version, the installed kit and the newest version on the npm registry, by version order (major, then minor, then patch: a kit newer than the registry, such as a local build, is not outdated), and says what to run: `npm i -g @tarekraafat/cabinet@latest && npm install @tarekraafat/cabinet@latest && npx cabinet update` in the folder whose `package.json` pins the kit, `npm i -g @tarekraafat/cabinet@latest && cabinet update` with no pin, or, when only the workspace is behind the installed kit, `npx cabinet update` with a pin and `cabinet update` without one. In a pinned project the installed kit is the pinned copy, since `npx cabinet update` runs it: a pin behind the newest gets that command, even when the copy you called is already the newest. It asks the registry every time, even with the release notice off, with the request the notice makes, and writes the answer to the notice's file. Only a version (`x.y.z`) is believed; anything else is unknown. The request stops after 30 seconds. Without the registry it says the newest is unknown. Exit 0.

### The release notice

`cabinet next` (step `update`), `cabinet status` (`latest:`) and the doctor (a note, `kit.newer`) say when a version of Cabinet newer than the workspace's is out, with the command above, and the brief carries it under "Actions for the owner". It only tells: nothing installs, updates or commits. [`cabinet update`](#cabinet-update) also asks the registry itself, and says the same. The newest version seen is `latest-version` in Cabinet's log folder (`~/Library/Logs/cabinet/` on macOS, `~/.local/state/cabinet/` on Linux), one per machine, refreshed at most once a day by a check in the background that no command waits for, so the notice shows on a later run. Offline, or with no npm, the notice shows nothing and slows down no command; only `cabinet update`, which asks the registry itself, can wait, for up to 10 seconds.

**What it sends:** one request a day, and one each time you run `cabinet update`, `npm view @tarekraafat/cabinet version --no-update-notifier`, from the machine's address, through your own npm and its settings (registry, proxy, mirror), run from Cabinet's log folder so npm reads no project file. It carries npm's usual details (npm and Node versions, operating system and processor type, a random session ID, the command name, and the name of the CI service when there is one) and, when you are logged in to npm for that registry, your npm login, as every npm command does. Nothing about the project, its files or its people. npm writes its own cache and logs (`~/.npm`), as with any npm command.

**Turning it off:** `cabinet config --update-check off` (the workspace, in `cabinet.env`), `cabinet config --this-machine --update-check off` (this machine, in `cabinet.local.env`, which wins), or in the environment `CABINET_UPDATE_CHECK=off`, `NO_UPDATE_NOTIFIER` or `CI` set to a non-empty value. Scheduled jobs do not read your shell profile, so for them the setting in `cabinet.env` or `cabinet.local.env` is the one that counts. Turn it off if you want no request tied to your npm login.

## cabinet changelog

```sh
cabinet changelog [from-version] [--json]
```

Prints the changelog sections newer than `from-version` (all of them when it is left out). In a terminal it shows them for reading, as `cabinet update` does: versions and headings in bold, without the Markdown marks, wrapped at words to the terminal's width; piped, or with `NO_COLOR` set, it prints the Markdown as written.

## cabinet completion

```sh
eval "$(cabinet completion zsh)"     # in ~/.zshrc
eval "$(cabinet completion bash)"    # in ~/.bashrc
```

Tab completion for commands, their verbs and options, and the job names of the nearest workspace after `cabinet job run`.

## cabinet version

```sh
cabinet version [--json]
```

Prints the installed kit's version. In a terminal it prints the Cabinet mark with the version and the tagline beside it ("One person, a whole team. Build anything with AI agents, and stay in charge."): seven seats around a table, with the eighth left open for the owner. It draws the seats as dots when the terminal's locale is UTF-8, and as the letter `o` otherwise. When the output goes to a script or a file, it prints only `cabinet <version>`.

## Which copy of Cabinet runs

Every `cabinet` command runs the copy you called, and never runs a copy in a workspace's `node_modules`: a cloned project can commit one. When the workspace pins another version than the copy you called (the `node_modules/@tarekraafat/cabinet` beside the `package.json` that pins the kit: the workspace's own, or, for a `cabinet/` workspace with none, the project's above it; a stand-alone workspace never looks in the folder above), `cabinet update` and `config` change nothing, exit 1 and say what to run, and the folder to run it in. When the pin is older than the copy you called, `npx cabinet update` alone would run the pinned copy again (npm keeps the copy inside the range in `package.json`), so they print `npm install @tarekraafat/cabinet@<the copy you called> && npx cabinet update`, which moves the pin first; `config` also offers `npx cabinet config` with the same options, which changes settings with the pinned copy. When the pin is newer, or the versions do not compare, they print the command that runs the pinned copy: `npx cabinet update` or `npx cabinet config`. `cabinet status` runs as usual and adds `pinned: cabinet <version> in <folder>; npx cabinet runs it`. A script that calls `cabinet update` in a pinned project calls `npx cabinet update`.

A cloned workspace still runs its own `bin/` scripts on `cabinet doctor`, `next`, `handoff`, `role` and `brief`, as `npm test` runs a project's tests: read a workspace you did not make before you run them, as you would its tests.

## Workspace scripts

Every workspace has its own scripts in `bin/` (`cabinet/bin/` inside a project), named like the commands: one script per noun, taking the verb, and one per one-word command that has a script. Agents, the schedules and a machine without the `cabinet` command use them; all of them read `cabinet.env`, and their options and exit codes are the commands'.

| Command | Script |
|---|---|
| `cabinet doctor` | `bin/doctor.sh` |
| `cabinet bootstrap` | `bin/bootstrap.sh` |
| `cabinet move` | `bin/move.sh` |
| `cabinet brief` | `bin/job.sh run brief` |
| `cabinet job run`, `job list` | `bin/job.sh run <job>`, `bin/job.sh list` |
| `cabinet handoff add`, `attach`, `record`, `list`, `run`, `archive` | `bin/handoff.sh add`, `attach`, `record`, `list`, `run`, `archive` |
| `cabinet spec check`, `list`, `record`, `run` | `bin/spec.sh check`, `list`, `record`, `run` |
| `cabinet manual build` | `bin/manual.sh build` |
| `cabinet role list`, `draft`, `build` | `bin/role.sh list`, `draft <role>`, `build` (`role add` and `remove` need the `cabinet` command: they change settings) |
| `cabinet repo list`, `remove`, `snapshot` | `bin/repo.sh list`, `remove <name>`, `snapshot` (`repo add` needs the `cabinet` command) |
| `cabinet session start`, `list`, `end` | `bin/session.sh start`, `list`, `end` (inside a project, use the main folder's `cabinet/bin/`, never a session's copy) |
| `cabinet secret check` | `bin/secret.sh check` |
| `cabinet backup create`, `verify`, `restore` | `bin/backup.sh create`, `verify`, `restore` |

## Output for agents and scripts

Text output is for people and may be reworded at any time. For a script or an agent, use JSON: a field or ID is never renamed or removed without a changelog entry that says so.

In a terminal, text output is styled for people, in the terminal's own colors: headings, first lines and the command to run next in bold; folders, dates and handoff IDs dim; `ok` green, notes blue, problems and errors (`cabinet:`) red; and what waits on you in yellow, never as a status. `cabinet update` and `cabinet changelog` show the changelog without its Markdown marks, wrapped at words to the terminal's width (`COLUMNS` when set, else 80 when the width is unknown). Output is styled only when it goes to a terminal, `NO_COLOR` is unset or empty and `TERM` is not `dumb`. Piped, written to a file, with `--json`, or with color turned off, it is plain text with no escape codes. In a terminal, with color or without, control characters from project text show as `?` (each one but tab and line break, in handoff titles and entries, the brief's sign-off queue and actions, project names and folders, in `handoff list`, `digest`, `list` and `next`; and in `doctor`'s messages, which quote settings and names, `role list`, `repo list`, `spec check` and `status`), so a handoff or brief cannot move the cursor, clear the screen or rename the window; piped, in a file or with `--json`, that text is as written. To turn it off: `NO_COLOR=1 cabinet next` for one command, or `export NO_COLOR=1` in your shell's profile for all of them.

| Command | Prints |
|---|---|
| `cabinet help --json`, `cabinet help <command> --json` | `{name, version, docs, commands: [{name, group, usage, summary, options: [{name, value, text}]}]}` |
| `cabinet next --json` | `{workspace, project, steps: [{id, text, command}], optional: [...]}`. Step IDs: `deps`, `tbd`, `commit`, `install`, `update`, `bootstrap`, `credit-roles`, `handoffs`, `brief`, `doctor`; `command` is empty when the step is not a command. Outside a workspace, `workspace` is `null` and the one step is `start`. |
| `cabinet doctor --json` | `{workspace, problems, notes, can_fix, results: [{level, section, id, message}]}`. `level` is `ok`, `fix` or `note`; `id` names the check (every ID is in [troubleshooting](troubleshooting.md)) and does not change when its message is reworded. Exit 1 when `problems` is above 0. |
| `cabinet handoff list --json` | The open and acknowledged entries, oldest first: `[{id, status, status_line, date, age_days, from, to, title, verdicts, blocks, needs, missing, blocking, stale, ready, builder, unread_verdicts}]`. `date` and `age_days` are `null` when the status line has no date. `verdicts` is `[{role, verdict, date, commits, note}]` (`commits` empty for `none`); `blocks` is `{<role>: <count>}`, how many BLOCK or CHANGES verdicts each reviewer has recorded on the entry, counted from the workspace's git history of `HANDOFFS.md` (a later Verdict line replaces an earlier one, the count keeps it), `{}` when none; `needs`, `missing`, `blocking` and `stale` are role names (where a sub-team role covers the sender's work, it is named in place of its lead, and both during its trial); `ready` is `true`, `false`, or `null` when the entry needs no review; `unread_verdicts` lists lines with PASS, BLOCK or CHANGES outside a Verdict line, other than the title and the sender's lines (From, Changed, Needed, Depends on, Way back, Evidence, Spec, Size, Model); `model_word` is the first word of the entry's `Model:` line as written, and `model_reason` the rest without its brackets, both `null` with no line. `areas` are the critical areas it touches, by its commits or its spec; `depends_on` is the entry's "Depends on" line, `session_branch` the session branch (`session/<name>`) its commits are only on, which holds it from `ready`, else `null`; `small` and `spec` say how it was filed, `builder` names the one addressee that builds (a repo, or a role that builds one), else `null` (none, or more than one): the work `handoff run` and `spec run` take, and `cost_usd` is what the agent runs recorded under its ID cost (`handoff run`), or `null`. `--ready` keeps only the entries with `ready` true. |
| `cabinet handoff list <name> --json` | Every entry addressed to that repo or role and not closed, with its full `text`. `owner` and `founder` are the same person. |
| `cabinet status --json` | `{workspace, version, kit_version, kit, edited, latest, runs}`; `runs` is `[{kind, work, role, runner, model, effort, pid, started, seconds, state}]` ([cabinet status](#cabinet-status)) |
| `cabinet digest --json` | `[{slug, project, path, exists, brief_written, brief_stale, sign_off_queue, queue_heading_found, actions_for_owner, waiting_on_owner, spend_this_week_usd, budget_usd}]`. The two parts are the Markdown under their headings, or `null`; `queue_heading_found` is `null` with no brief; `spend_this_week_usd` is `null` when the runner does not report cost, `budget_usd` when no budget is set. |
| `cabinet push-check --json` | `{repos: [{name, path, branch, upstream, commits: [{hash, subject, handoffs, coordination}], files, insertions, deletions, ready, why}]}`, the workspace first (`name` `workspace`) when it has its own git, then the repos in `repos.tsv`. `hash` is the short hash, newest first; `handoffs` the IDs whose Verdict lines name the commit, `[]` for none; `coordination` is `true` for a coordination commit in the workspace's row (one that needs no handoff), `false` otherwise and in every other row. `branch` is `null` on a detached HEAD, `upstream` `null` without one; `why` is the first reason it is not ready, `null` when `ready` is `true`. |
| `cabinet list --json` | `[{slug, project, path, exists, version, update_available, waiting_on_owner, doctor_problems, doctor_checked, brief_written}]`. `doctor_problems` is the count of the last doctor run on this machine and `doctor_checked` its time, ISO 8601 UTC; both `null` before a recorded run. `brief_written` is ISO 8601 UTC, or `null`; the counts are `null` for a workspace whose folder is gone. |
| `cabinet role list --json` | `[{name, kind, on, drafted, reports_to, covers, trial_until, title, display_name, function}]`; `title` and `display_name` are `null` when not set; `reports_to` and `trial_until` are `null`, and `covers` empty, for a role in no sub-team. `kind` is `kit`, `optional`, `builder` or `project`; an optional kit role that is off is listed with `on: false`. |
| `cabinet session list --json` | `[{repo, name, branch, folder, ahead, uncommitted, merged, started, gone, merge, prune}]`. `started` is the date (ISO 8601), `null` when git has no record of it (after a restore); `uncommitted` is `null` and `gone` `true` for a session whose folder is gone; `merge` is the command that brings it into the repo's current branch; `prune` is the command that clears a gone one, else `null`. |
| `cabinet repo list --json` | `[{name, path, present, git, owner, url}]`. `present` is `true` for a repo on this machine and for a [folder without git](layouts.md#folders-without-git); `"git"` is `true` only for a folder with a `.git`. `owner` is `null` while the team table says `TBD`; `url` is `null` for a repo with no clone URL. |
| `cabinet job list --json` | `[{name, role, when, timeout_minutes, cost_this_week_usd}]`. `when` is the schedule as people read it, or `by hand only`. `cost_this_week_usd` is `null` when the runner's runs are not counted in dollars (a token-only runner with no price, or `custom`). |
| `cabinet secret check --json` | `[{file, line, kind}]`, never the value. Exit 1 when the list is not empty. |
| `cabinet backup verify --json` | `{archive, backed_up, ok, problems, results: [{repo, result, text}]}`. `result` is `ok`, `skipped` or `problem`; `repo` is `null` for the archive as a whole. Exit 1 when `ok` is false. |
| `cabinet outdated --json` | `{workspace_version, kit_version, latest, update_available, command}`. `latest` and `update_available` are `null` when the registry cannot be reached; `update_available` follows version order; `command` is what to run, or `null`. |
| `cabinet changelog --json` | `[{version, date, text}]`, newest first. `date` is as written (`Unreleased` until a release). |
| `cabinet version --json` | `{name, version}` |

## Files you can edit

### cabinet.env

| Key | Meaning |
|---|---|
| `CABINET_PROJECT` | Display name. |
| `CABINET_SLUG` | Short name for everything machine-wide. Change it with `cabinet config --slug`. |
| `CABINET_ROLES` | Roles to build, space separated. |
| `CABINET_RUNNER` | `claude`, `codex`, `antigravity`, `qwen`, `grok`, `opencode`, `cursor` or `custom`. |
| `CABINET_RUNNER_CMD` | With `custom`: the command, single-quoted. |
| `CABINET_RUN_MCP_SERVERS` | The MCP servers the kit's runs may load, names joined by commas (each of letters, digits, `_`, `.` and `-`, not starting with `-` or `.`); empty or absent (the default): none. Used only once approved on this machine, as a [command in the files](#commands-in-the-files) is; Claude Code and Qwen Code runs load only these, and the other runners have no switch ([outside the shell](guardrails.md#outside-the-shell)). |
| `CABINET_UPDATE_CHECK` | `off` turns the release notice off for the workspace; any other value is on (default). Set with `cabinet config --update-check off\|on`. |
| `CABINET_MODEL` | The model every run asks the agent tool for; empty: the tool's default. Checked before every run: a value that is not a model name starts no agent. Change it with `cabinet config --model <name>\|off`. |
| `CABINET_MODEL_LIGHT` | The light model, for the roles in `CABINET_LIGHT_ROLES`; empty or absent (the default): none, and every run and role file is as without it. Checked as `CABINET_MODEL` is. Change it with `cabinet config --model-light <name>\|off`. |
| `CABINET_LIGHT_ROLES` | The roles that run on the light model, space separated; `""`: none. Change it with `cabinet config --light-roles "<roles>"`. |
| `CABINET_TIER_LIGHT`, `CABINET_TIER_STANDARD`, `CABINET_TIER_STRONG` | A tier's `"<model>[ <effort>]"`; absent: filled from `CABINET_MODEL_LIGHT` and `CABINET_MODEL` ([model and effort per task](#model-and-effort-per-task)). Checked as `CABINET_MODEL` is, before every run that uses it. Change it with `cabinet config --tier <tier> "<model>[ <effort>]"|off`. |
| `CABINET_LAYOUT` | `new`, `around`, `inside` or `beside`. Set by setup; not changed by `config`. |
| `CABINET_VISIBILITY` | Inside only: `private` or `shared`. |
| `CABINET_BACKUP_DIR` | Absolute folder for archives, outside the workspace and its repos; empty turns backups off. |
| `CABINET_BACKUP_TIME` | Time of the daily backup, like `1:00 PM` (default). |
| `CABINET_BACKUP_KEEP` | How many of this workspace's archives to keep (default 14, at least 1). While a listed repo is not used ([where a repo may live](layouts.md#where-a-repo-may-live)), no old backup is deleted and the backup folder grows; the first backup after its row is fixed or removed deletes every archive past this number at once ([backups](backups.md)). |
| `CABINET_JOB_TIMEOUT` | Minutes a job may run before it is stopped, for jobs without their own `TIMEOUT` (default 60; `0` for no limit). |
| `CABINET_BUDGET` | A weekly budget in US dollars for the agent runs Cabinet starts; empty for none. The doctor warns from 80% (`spend.budget`). See [what agent runs cost](concepts.md#what-agent-runs-cost). |
| `CABINET_PRICE` | Dollars per million tokens, `"<input> <output> [<cached input>]"`, to count runs of a runner that reports only tokens; empty for none. |
| `CABINET_CREDIT_ROLES` | [Credit roles](concepts.md#credit-roles): `on` or `off`. Missing (a workspace from before it): off, and `cabinet next` and the brief ask once. Any other value is off, and the doctor reports it (`credit.setting`). |
| `CABINET_CREDIT_EMAIL` | With `on`: your own GitHub noreply email, of a user account or a GitHub App; empty for the Cabinet Team account's. A value that is not one of those formats credits nothing, and the doctor reports it (`credit.email`). |
| `CABINET_PIPELINE`, `CABINET_PIPELINE_LIMIT` | The scheduled runner: `off`, `small` or `all`, and the dollars one scheduled run may spend. Set with `cabinet config --pipeline` and `--pipeline-limit`. |
| `CABINET_SKILLS`, `CABINET_PLUGINS` | Claude Code skills and plugins the doctor expects (a missing one is a note). |

These are the only keys cabinet reads from `cabinet.env`: CABINET_PROJECT, CABINET_SLUG, CABINET_ROLES, CABINET_RUNNER, CABINET_RUNNER_CMD, CABINET_RUN_MCP_SERVERS, CABINET_MODEL, CABINET_MODEL_LIGHT, CABINET_LIGHT_ROLES, CABINET_LAYOUT, CABINET_VISIBILITY, CABINET_BACKUP_DIR, CABINET_BACKUP_TIME, CABINET_BACKUP_KEEP, CABINET_JOB_TIMEOUT, CABINET_BUDGET, CABINET_PRICE, CABINET_PIPELINE, CABINET_PIPELINE_LIMIT, CABINET_CREDIT_ROLES, CABINET_CREDIT_EMAIL, CABINET_SKILLS, CABINET_PLUGINS, CABINET_UPDATE_CHECK. Any other key is ignored, never set (so a line such as `PATH=...` changes nothing), and the doctor notes it (`settings.unknown`). `CABINET_SLUG` must be a slug (lowercase letters, digits and `-`): every command that reads `cabinet.env` stops with `cabinet.env:<line>: CABINET_SLUG "<value>" is not a slug (lowercase letters, digits and -)` before it builds a log, schedule or backup name from it.

### How cabinet.env and job files are read

As text, never as shell: no command runs anything written in `cabinet.env` or a job file, so a teammate's commit to one can change settings, never run a program. One reader in the kit reads both, the same way for every command. A line is blank, a comment (its first character other than a space or tab is `#`), or `KEY=value`, with no space around `=`. The value is one of:

- unquoted: only letters, digits and `. _ : / @ % + , = -`, or nothing;
- single-quoted: every character up to the next `'`, as written;
- double-quoted: `\"`, `\\`, `\$` and `` \` `` give the second character, a backslash before a line break joins the two lines, any other backslash stays as written; a `$` or a backtick without a backslash is refused.

After the value, only spaces, tabs and a `# comment` after at least one of them. One carriage return at a line's end is dropped. When a key is there twice, the last one counts. In `cabinet.env` a value is one line; a job file's quoted value may span lines. A variable is never expanded: write the folder in full, not `$HOME/Backups` (or `"\$HOME/b"` for the text `$HOME/b`). Anything else is not a literal value: an unreadable `cabinet.env` stops every command that reads it, and an unreadable job stops that job only (it does not run, `cabinet job list` lists the others, bootstrap leaves its schedule as it is, and the doctor names it, `settings.literal`), each with

```
<file>:<line>: not a literal value; cabinet reads this file as text and runs nothing in it
```

where `<line>` is where the key or text starts. Fix the line (write the value out), then run the command again. Everything `cabinet` itself writes into these files reads this way. A file that cannot be opened (a link to a file that is not there, or one this user cannot read) is treated the same way, with `<file>: cannot be read (<reason>): make it a file this user can read, or remove it`.

### jobs/&lt;job&gt;.job

One scheduled agent run each, [read as text](#how-cabinetenv-and-job-files-are-read). Its name (the file name without `.job`) is letters, digits and `. _ -`, not starting with `-`; a file with any other name is never listed or scheduled, `cabinet job run` refuses such a name with `not a job name: <job>`, and the doctor names the file (`jobs.name`). The keys cabinet reads from a job file are AGENT, PROMPT, COMMAND, WHEN, MINUTES, RESULT, AFTER, TIMEOUT, QUIET_DAYS, MODEL; any other is ignored and noted (`settings.unknown`). Keys: `AGENT` (the role, a role name: any other value stops the run with `jobs/<job>.job: AGENT "<value>" is not a role name`), `PROMPT` (or, instead of both, `COMMAND`: a command run in the workspace, stopped at the job's time limit as an agent run is, as `jobs/pipeline.job` runs `bin/handoff.sh run --scheduled` with `TIMEOUT="0"`), `WHEN` (a [schedule time](#schedule-times), or empty for by hand only), `MINUTES` and `RESULT` (shown when run by hand), `TIMEOUT` (whole minutes before the run is stopped, with everything it started, and the reason written to its log; empty uses `CABINET_JOB_TIMEOUT`, `0` means no limit), `AFTER` (an optional shell command run in the workspace after a successful run; when it fails, the run fails), `QUIET_DAYS` (whole days; empty or `0` runs every time), `MODEL` (the model this job's runs ask for, in place of `CABINET_MODEL`, as `MODEL="<name>"`; checked before the run like `CABINET_MODEL`, and refused in a `COMMAND` job, whose runs use `CABINET_MODEL`; a `MODEL` in the environment never applies). After a change, run `bin/bootstrap.sh`.

### Commands in the files

Three settings are shell commands by design: `CABINET_RUNNER_CMD` in `cabinet.env`, and a job's `COMMAND` and `AFTER`. Reading a file never runs them; running one needs its exact text approved on this machine. A command set here with `cabinet new` or `cabinet config` (`--runner-cmd`, or at its prompt) is approved as it is written, and the kit's own two (the brief job's `AFTER="bin/manual.sh build"` and the pipeline job's `COMMAND="bin/handoff.sh run --scheduled"`) need no approval. Any other, such as one a teammate's commit brings, or any change to an approved text, is refused until `cabinet bootstrap`, run by you at a terminal, shows its full text and you answer `y`: `cabinet job run` stops with `<KEY> in <file> is not approved on this machine: run cabinet bootstrap at a terminal to see it and approve it` and runs nothing (for `AFTER`, the job runs, its after-step is skipped and its log says so), and the doctor names it (`commands.approved`). `CABINET_RUN_MCP_SERVERS` is approved the same way, though it is a list of servers, not a command: until its exact text is approved, every run starts no agent, with `CABINET_RUN_MCP_SERVERS in cabinet.env is not approved on this machine: run cabinet bootstrap at a terminal to see it and approve it`; a name with any other character than letters, digits, `_`, `.` and `-` is never offered for approval, bootstrap names it, installs everything else and exits 1, and a run starts no agent. A run also starts no agent while `CLAUDE_CONFIG_DIR` or `CODEX_HOME` points anywhere but where bootstrap writes that tool's rules (`~/.claude`, `~/.codex`): `<VARIABLE> is <value>, so <tool> would read settings the kit did not write: no agent was started. Unset it for scheduled runs (the kit's rules are in <folder>)`. Not enforced, docs only: `OPENCODE_CONFIG` and `XDG_CONFIG_HOME`; a run is not refused for either, so keep both unset for scheduled runs ([outside the shell](guardrails.md#outside-the-shell)). An approval is a `CABINET_APPROVED` line in [`cabinet.local.env`](#cabinetlocalenv), keyed with a secret only this machine holds, so it counts only on this machine; when `cabinet.local.env` is tracked by git, none of its approvals count (`settings.local-tracked`).

**Quiet days.** With `QUIET_DAYS`, a scheduled run starts no agent when nothing changed since the job's last full run: no commit, branch or fetch in the workspace, the project around it or any repo, no new doctor problem (by check ID), and the `RESULT` file as that run left it (an answer written into `BRIEF.md` counts as a change). It logs `<job> skipped: nothing changed since the full run of <time>` and touches the `RESULT` file, so `cabinet digest` and `cabinet next` see the brief as current. It never skips when any of those folders has uncommitted changes (the brief asks about work pending for more than a day), when the sign-off queue in the `RESULT` file holds a `default` item (it goes ahead after 72 hours of silence, and only a run says so), after a failed run, or once `QUIET_DAYS` days have passed since the last full run. A run by hand always runs. The brief has `QUIET_DAYS="6"`: on a quiet week, one full run a week. The state is `<job>.quiet` in the log folder, on this machine only. `RESULT` counts only as a file inside the workspace: a plain path in it (not starting with `/` or `~`, no `.` or `..` part, no `* ? [ ] \`) naming a file that exists and, links followed, is inside the workspace. Otherwise (the default `the log`, a path outside, a link to outside, or a file not written yet) nothing at `RESULT` is read or touched, every run is a full run, and the log says `<job>: RESULT "<value>" is not a file inside the workspace, so QUIET_DAYS does not apply: a full run`.

### cabinet.local.env

Settings for this machine only. Git never tracks it (the workspace's `.gitignore` tracks only its own files), so in a shared workspace each teammate's machine keeps its own. It is read, never run as shell. Its keys:

| Key | Meaning |
|---|---|
| `CABINET_SCHEDULES` | `off`: this machine schedules none of the jobs in `jobs/` (another machine runs them). Set and cleared with `cabinet bootstrap --no-schedules` and `--schedules`. Jobs still run by hand with `cabinet job run <job>`. |
| `CABINET_BACKUP_DIR`, `CABINET_BACKUP_TIME` | When present, they replace `cabinet.env`'s on this machine; an empty `CABINET_BACKUP_DIR` turns backups off here. Set with `cabinet config --this-machine`, removed with `cabinet config --this-machine --clear`. |
| `CABINET_UPDATE_CHECK` | `off` or `on`: the release notice on this machine, in place of `cabinet.env`'s. Set with `cabinet config --this-machine --update-check off\|on`, removed with `--this-machine --clear`. |
| `CABINET_APPROVED` | One line per [command approved on this machine](#commands-in-the-files), written by `cabinet bootstrap` after you answer `y` at a terminal, and by `cabinet new` and `cabinet config` for a runner command they write. Never removed: one for a text that changed approves nothing. |
| `CABINET_CREDIT_ROLES` | This machine's credit roles answer, `on` or `off`, in place of `cabinet.env`'s. In a shared workspace it is this machine's own answer: until it is there, this machine credits nothing, and it counts only while `cabinet.env`'s setting is on (off for everyone wins). Set with `cabinet config --this-machine --credit-roles off\|on`, and by `config --credit-roles` and `init` in a shared workspace. |

### Schedule times

Every schedule takes the same forms: the brief (`--brief-time`), any job (`WHEN` in `jobs/<job>.job`) and the digest (`cabinet digest --schedule`).

| Form | Means |
|---|---|
| `7 AM`, `7:00 AM`, `7am`, `daily 7 AM` | Every day at 7:00 AM. |
| `fri 4 PM`, `Friday 4:00 PM` | Every Friday at 4:00 PM. |
| `fri,sat 10:30 AM` | Every Friday and Saturday at 10:30 AM. |
| `sun,mon,tue,wed,thu 8 AM` | Sunday to Thursday at 8:00 AM. |
| `12 PM`, `12 AM` | Noon, midnight. |

Times are 12-hour, with `AM` or `PM` in any case (`pm`, `p.m.` too); the minutes can be left out (`4 PM`). A time without AM or PM is read as 24-hour (`16:00` is 4:00 PM, `7:00` is 7:00 AM), so files and scripts written that way keep working; a bare hour (`10`) is refused, since it could be either. Put a time with a space in quotes on the command line: `--brief-time "fri 4 PM"`.

Days are `sun`, `mon`, `tue`, `wed`, `thu`, `fri`, `sat`, or their full names, in any case, separated by commas. All the days named share one time. Naming all seven is the same as every day. Setup and config store one form, `fri,sat 10:30 AM`, and every message shows times as `4:00 PM`.

### repos.tsv

Tab separated, one row per repo: name, clone URL (`-` for none), local-only files (space separated, `-` for none), `CLAUDE.md` link (`yes` or `no`), and an optional path where the repo lives (absolute, `~/...`, or relative to the workspace; default `<workspace>/<name>`). The folder must be inside the projects folder, not a symlink, and neither it, the name nor a local-only file may have a part named `.git`; otherwise the row is not used ([where a repo may live](layouts.md#where-a-repo-may-live)). Windows line endings are fine. A row whose name is not a plain folder name is skipped with a message. A local-only file is a plain path inside its repo: not starting with `/` or `~`, its parts joined by single `/`, none of them `.` or `..`, and none of the characters `* ? [ ] \` or a control character. Any other entry is skipped by everything that reads the column (`repo snapshot`, bootstrap, the doctor), which go on with the rest, with `repos.tsv: <repo>: skipped the local-only file "<entry>" (not a plain path inside the repo)`; the doctor gives the same words (`repos.local-path`). Nothing is copied, placed or compared through a symlink on the way: when a part of the path in the repo, or `local/`, `local/<repo>` or a part below it, is a symlink, snapshot and bootstrap skip that file with a line, and the doctor names it (`repos.local-path`).

## Environment variables

| Variable | Used by | Meaning |
|---|---|---|
| `CABINET_BACKUP_PASSPHRASE` | backup, restore, doctor | The archive passphrase, instead of the item `cabinet.<slug>.backup` in the keychain, the secret store or the passphrase file. Never put it in `cabinet.env`, which git tracks. |
| `CABINET_SCHEDULER` | bootstrap, doctor, digest, config, remove, move | `launchd`, `systemd`, `cron` or `none`: the scheduler to use instead of the one Cabinet finds ([macOS and Linux](concepts.md#macos-and-linux)). |
| `CABINET_PROMPT` | the `custom` runner | The prompt, for `CABINET_RUNNER_CMD`. |
| `CABINET_MODEL` | the `custom` runner | The run's model (the job's `MODEL`, else `CABINET_MODEL`), empty for the tool's default. |
| `CABINET_AGENT` | every runner | The role of the run, set for the agent tool and everything it starts; the credit hook reads it. |
| `CABINET_CREDIT`, `CABINET_CREDIT_ADDRESS` | every runner | Set by a run for the credit hook: `on` or `off`, and the email its line carries ([credit roles](concepts.md#credit-roles)). |
| `CABINET_UPDATE_CHECK` | next, status, doctor, update | `off`: no release notice and no request ([the release notice](#the-release-notice)). Not read by scheduled jobs from a shell profile. |
| `NO_UPDATE_NOTIFIER` | next, status, doctor, update | Set to anything but empty: the same as `CABINET_UPDATE_CHECK=off`. |
| `CI` | next, status, doctor, update | Set to anything but empty: the same. |
| `CABINET_TTY` | setup, config, remove | Read answers from this file instead of the terminal (the tests use it). Never the `--force` question, which reads only the terminal. |
| `CABINET_PRIVATE_WORDS` | `npm test` | Words that must not appear in the kit. |
| `CABINET_TEST_JOBS` | `npm test`, `npm run test:linux` | How many shards the whole suite runs in, in parallel; default the number of CPUs, at most 8; `1` runs the sections one after another. |
| `NO_COLOR` | every command | Set to anything but empty: plain text with no color, bold or dim, even in a terminal ([output](#output-for-agents-and-scripts)). |
| `TERM` | every command | `dumb`: the same as `NO_COLOR`. |
| `COLUMNS` | update, changelog | The width the changelog wraps at in a terminal; default: the terminal's own width, else 80. |

## Removing a workspace

`cabinet remove` does all of this (see [cabinet remove](#cabinet-remove)). By hand:

1. Stop its schedules. On macOS: `launchctl bootout gui/$(id -u)/ai.cabinet.<slug>.<job>` for each, then delete `~/Library/LaunchAgents/ai.cabinet.<slug>.*.plist`. With systemd: `systemctl --user disable --now ai.cabinet.<slug>.<job>.timer` for each, then delete `~/.config/systemd/user/ai.cabinet.<slug>.*.service` and `.timer`. With cron: delete `~/.config/cabinet/cron/ai.cabinet.<slug>.*.cron`, then run `cabinet bootstrap` in any other workspace, which rewrites Cabinet's block of the crontab (or delete its lines from `crontab -e` by hand).
2. Delete its log folder (`~/Library/Logs/cabinet/<slug>/` on macOS, `~/.local/state/cabinet/<slug>/` on Linux), which also frees the slug. This machine's record of the workspace's kit files stays in `kit_files/` beside it, does nothing, and can be deleted too.
3. If it had backups: `security delete-generic-password -a "$USER" -s cabinet.<slug>.backup` (on Linux: `secret-tool clear service cabinet.<slug>.backup account "$USER"`, or delete `~/.config/cabinet/passphrases/cabinet.<slug>.backup`), and delete its archives if you no longer want them.
4. Delete the workspace folder.
5. Inside a project: for private, remove the `/cabinet/`, `/CLAUDE.local.md`, `/QWEN.local.md`, `/AGENTS.md` (if setup created it) and `/.claude/agents/<role>.md` lines from the project's `.git/info/exclude`, and the files they name if setup made them; for shared, remove the "Agent team" section and the `@tarekraafat/cabinet` devDependency from the project.

The guardrails stay; see [guardrails](guardrails.md#undoing-the-guardrails).
