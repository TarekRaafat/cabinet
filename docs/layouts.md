# Layouts

Where a workspace sits, and what that means for your project. `cabinet new` makes the first; `cabinet init` picks one of the other three from where you run it. The layout is recorded as `CABINET_LAYOUT` in `cabinet.env` and does not change later.

| Layout | Made by | The workspace is | Your project |
|---|---|---|---|
| `new` | `cabinet new <dir>` | a new folder; product repos are cloned into it | (cloned into the workspace) |
| `around` | `cabinet init` in a folder that is not a repo | that folder, around what is already in it | the repos in its subfolders, listed in `repos.tsv` |
| `inside` | `cabinet init --inside` in a project repo | `cabinet/` inside the project | unchanged files, plus what is listed below |
| `beside` | `cabinet init --beside` in a project repo | a folder next to the project (default `<project>-hq`) | not changed at all |

## new

The simplest: one folder holding the team's files and, under it, every product repo (cloned by `bin/bootstrap.sh` from `repos.tsv`). The workspace's `.gitignore` tracks only its own files, so the product repos stay out of its git.

## around

For a folder that already holds your repos side by side. `cabinet init` keeps everything there: existing files are never replaced, the folder's own `.gitignore` is kept, and only the files setup placed are committed (never a `.env` or other files that were already there). The repos it finds are listed in `repos.tsv`. If the folder already has a file at a path the kit uses, such as `bin/doctor.sh`, setup stops before writing anything: rename or move that file, then run `cabinet init` again.

## inside

For one project repo that should carry its team with it. The workspace is `<project>/cabinet/`. Agents usually start in the project's top folder, so setup points them at `cabinet/` with an "Agent team" section, and also writes the role definitions into the project's `.claude/agents/` (a file of the project's own with the same name is kept). Paths in `CABINET.md` and the roles are relative to `cabinet/`: run its scripts as `cabinet/bin/<script>`. `cabinet status`, `update` and `config` work from the project's top folder.

There are two kinds, set once as `CABINET_VISIBILITY`:

### Private (the default)

`cabinet/` has its own git, and the project's git never sees it. No tracked file of the project changes:

- the pointer goes only into files the project does not track: `CLAUDE.local.md` (read by Claude Code and Grok), `QWEN.local.md` (Qwen), and `AGENTS.md` only when the project has none;
- `cabinet/`, those pointer files and the role files are added to the project's `.git/info/exclude`;
- the version pin goes in `cabinet/package.json`;
- `bin/role.sh build` rebuilds the pointers on every update and after a restore.

When the project has its own `AGENTS.md`, it is left alone. Codex, opencode, Gemini and Cursor read only that file, so start them in `cabinet/`, or add the "Agent team" section to `AGENTS.md` yourself. If you later write a real `AGENTS.md` for a project that had none, remove `/AGENTS.md` from `.git/info/exclude` first, or git will ignore it.

Fits: solo work, open source projects, client repos.

### Shared

`cabinet/` is part of the project's repo, for everyone who clones it. Setup adds the "Agent team" section to the project's `AGENTS.md` (or `CLAUDE.md`, or a new `AGENTS.md`) and pins the kit in the project's `package.json` as a devDependency (with npm's own `npm pkg set`: formatting kept, no network, an existing entry left alone). Setup commits nothing in the project: review the new files and commit them yourself. Without a `package.json` in the project, the pin goes in `cabinet/package.json`.

Fits: a private repo whose teammates should see the team's handoffs and specs.

A [session](concepts.md#sessions) of the project is a worktree at `cabinet/sessions/<repo>/<name>/`, which the project's git ignores in both kinds. With a shared `cabinet/`, the session's folder holds its branch's copy of `cabinet/` too; the `cabinet` command, run from there, uses the main folder's workspace, whose `HANDOFFS.md` is the one channel, so file and read handoffs with `cabinet handoff`, never the copy's `bin/`. A project tool that scans every folder may see the session's folder: point it past `cabinet/`.

## beside

The project is not changed at all. The workspace is a folder next to it and points at it with a relative path (`../<project>`) in `repos.tsv`, so the project stays where it is and nothing is cloned again. Fits a project you would rather not touch, alone or with other repos kept inside it or inside the workspace.

The workspace must sit next to its project: the two in one folder. `cabinet init --beside --workspace <folder>` refuses any other place (`a beside workspace goes next to its project: choose a folder in <the project's parent folder>`). A workspace made elsewhere by an older Cabinet has its project refused ([Where a repo may live](#where-a-repo-may-live)): bootstrap and backups leave the project out until you move the workspace. End its [sessions](concepts.md#sessions) first, then:

1. Stop its schedules, in the workspace: `cabinet bootstrap --no-schedules`, then, when backups are on, `cabinet config --this-machine --backup-dir off --apply`. Bootstrap ends with exit 1 while the project is refused; the schedules are removed all the same.
2. Move the workspace's folder into the folder that holds the project: `mv <workspace> <the project's parent folder>/`.
3. In `repos.tsv` there, set the fifth column of the first row to `../<project>`, and commit it.
4. Run `cabinet update` there.
5. Turn the schedules on again: `cabinet config --this-machine --clear` when you turned backups off in step 1 (a backup folder or release notice set for this machine only is cleared too: set it again), then `cabinet bootstrap --schedules`. With no schedule stopped in step 1, `cabinet bootstrap` is enough.

## Where a repo may live

Every folder listed in `repos.tsv`, with or without git, must be inside your projects folder, or be that folder itself:

| Layout | The projects folder |
|---|---|
| `new`, `around` | the workspace folder |
| `inside` | the project around `cabinet/` |
| `beside` | the project next to the workspace (the folder of the first row of `repos.tsv`, whether or not it is cloned yet). A folder inside the workspace counts too, except a folder without git |

In a shared workspace a teammate's commit can change `repos.tsv` or add a symlink, so a row that points anywhere else could place files in, or copy them from, any folder on your machine. Paths are compared resolved, every link in them followed, never by how they are written, and no setting makes a folder elsewhere count. A row is not used for one of four reasons, the first that fits:

- `a .git part in its path`: the row's name, its path, or the folder the path leads to has a part named `.git`, in any letter case.
- `a symlinked folder (list the real folder)`: the folder itself is a symlink, wherever it points. Write the real folder's path in the fifth column, inside the projects folder.
- `outside the projects folder (move it inside)`: move the folder inside and correct its path. In `beside`, a second repo next to the project is outside: move it into the project or into the workspace. When it is the project itself, the workspace must sit next to it ([beside](#beside)).
- `a .git part in a local-only file`: one of the row's local-only files has a part named `.git`. Take it off the list.

Such a row gets nothing, and nothing of it is deleted or rewritten. `cabinet bootstrap` prints `<name>: <reason>, not used`, clones nothing, places no local-only file and exits 1 once every other row is done; `cabinet doctor` gives the same words as a FIX under `repos.present`; `repo snapshot` prints them and copies nothing; `repo add` and `session start` print them and exit 1. `backup create` prints `<name>: not archived, <reason>`, `backup verify` reports it as a problem, and no old backup is deleted until the row is fixed or removed ([Backups](backups.md)). The push gate still guards the repo.

### A layout the disk does not confirm

`cabinet.env` is committed, so a pulled commit can change `CABINET_LAYOUT`, and with it the projects folder. So `inside` counts only when the workspace folder is named `cabinet`, in any letter case, and the folder above it has a `.git` (a folder, or the file of a git worktree or submodule). Otherwise it is read as new: repos inside the workspace folder work as before, a row outside it is not used, and nothing is written into, copied from or removed from the folder above. `cabinet.env` is not rewritten. `cabinet bootstrap` says so and exits 1, `cabinet doctor` gives a FIX (`settings.layout`), `cabinet move` refuses, and `cabinet remove` leaves the folder above as it is and says what may stay there.

A real `inside` workspace gets there when its folder is renamed or its project loses its `.git`. Put the name or the `.git` back before the next backup: until then backups leave out the project and, for a shared workspace, the workspace with it, since that one is archived only as part of its project. No old backup is deleted meanwhile.

What the check does not cover, so read a pulled change to `cabinet.env` as carefully as a change to a script:

- **`beside` is not checked.** A pulled commit that changes the layout to `beside` can make Cabinet use one folder next to the workspace: copy its local-only files, place files in it and back it up.
- **A `new` workspace whose own folder is named `cabinet`, directly in a folder with a `.git`,** can be turned `inside`, and so use that whole project. When that folder is your home folder, kept in git, this opens the whole home folder.

## Folders without git

The workspace uses git; a project folder needs none. A folder listed in `repos.tsv` that is there, has no `.git`, and holds anything, or has the clone URL `-`, or has its own path as its URL (what `cabinet repo add <its path>` writes), is a folder without git: plain files, another version control system (its `.svn/` and the like are kept as files), or a synced drive. Nothing in `repos.tsv` marks it: the kit reads it from the folder.

It counts only strictly inside your projects folder ([Where a repo may live](#where-a-repo-may-live)), and in `beside` only while the project has a `.git`. Never the home folder, `/`, the workspace itself, or a folder that holds the projects folder, the workspace or the home folder; and none counts when the projects folder is `/`, the home folder or a folder holding it. No setting makes a folder elsewhere count (a synced drive at `~/Dropbox/book`): move it inside. Such a folder gets nothing, as any row that is not used, and `repo list` shows it as `missing`.

- `cabinet bootstrap` keeps it as it is (`<name>: a folder without git, kept as it is`): no clone, no `.git` made; its local-only files are placed, and `repo snapshot` copies them back, as for a repo.
- `cabinet doctor` says `ok`, `<name>: a folder without git at <path>`; `repo list` shows `no git`, and `push-check` gives the reason `no git`.
- Backups hold every file in it, as files (`<name>: a folder without git, <n> files`), and restore puts them back, moving what is in the way to `recovered/` first. A git repo inside it is left out of its files: the workspace and a listed repo are backed up on their own, and any other is named, `<sub> not archived, a git repo inside (list it with cabinet repo add)`.

What a folder without git does not get, since each needs git: sessions (`session start` refuses it), undo of commits, reviews on commits (a review of work on it is recorded with `--commits none`), and updating from a remote.

`cabinet repo add <path>` lists the folder at `<workspace>/<name>`. For a folder in the project in the `inside` or `beside` layout, write its path in the fifth column of `repos.tsv`; until then it is reported as missing.

## What lives where

| | What | Who changes it |
|---|---|---|
| **Kit files** | `CABINET.md`, `bin/*.sh`, `.cabinet/` (roles, rules read when a task needs them, guardrails, schedule template, version, format, manifest) | Only `cabinet update`. Never edit them in a workspace: an update stops at an edited one. |
| **Project files** | `AGENTS.md`, `cabinet.env`, `roles/`, `jobs/`, `HANDOFFS.md`, `OPERATIONS.md`, `repos.tsv`, `specs/`, `notes/`, `tools/` (the project's own scripts) | You and the agents. Placed once by `new` or `init`; afterwards `cabinet config` changes only the settings it manages in them. |
| **Built** | `agents/<role>.md`, `.claude/agents/<role>.md`: the kit's role plus your `roles/<role>.md`; `ORG.md`, the org page | `bin/role.sh build` |

Instructions layer from general to specific: `CABINET.md`, then the workspace's `AGENTS.md`, then each repo's own `AGENTS.md`.

## Switching layouts

Not supported: moving between layouts, or between private and shared, means moving files and changing git by hand. `bin/move.sh` moves a `new` or `around` workspace to another folder; it refuses the inside and beside layouts, whose relative paths would break.
