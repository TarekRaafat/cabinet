# @@PROJECT@@ workspace

The folder that holds the files that tie the @@PROJECT@@ repos together, and usually the repos themselves: the agent rules, the handoff log, each repo's local-only files, and the guardrails that keep the owner in control of anything that leaves the machine. Built on the Cabinet kit (version in `.cabinet/version`).

This repo is private and tracks only its own files. Each product repo has its own `.git`: one inside this folder is ignored here, and the path column of `repos.tsv` points at a project this workspace sits beside or inside.

| Start with | |
|---|---|
| `OPERATIONS.md` | The owner's manual |
| `CABINET.md` | How any Cabinet workspace runs (from the kit) |
| `AGENTS.md` | What is specific to @@PROJECT@@ |

## New machine

```sh
git clone <this repo> @@SLUG@@ && cd @@SLUG@@
npm i -g @tarekraafat/cabinet     # scheduled runs are checked by the installed cabinet
cabinet update                    # and refused on a machine where this has not run
cabinet bootstrap --dry-run
cabinet bootstrap
cabinet doctor
```
