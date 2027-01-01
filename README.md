# PRISM

```
██████╗ ██████╗ ██╗███████╗███╗   ███╗      ╱│
██╔══██╗██╔══██╗██║██╔════╝████╗ ████║     ╱ │  ━━━━━ Plan
██████╔╝██████╔╝██║███████╗██╔████╔██║    ╱  │ ━━━━━━ Research
██╔═══╝ ██╔══██╗██║╚════██║██║╚██╔╝██║   ╱   │━━━━━━━ Implement
██║     ██║  ██║██║███████║██║ ╚═╝ ██║  ╱    │ ━━━━━━ Synthesize
╚═╝     ╚═╝  ╚═╝╚═╝╚══════╝╚═╝     ╚═╝ ╱_____│  ━━━━━ Maintain
```

> Five skills and two helper agents for planning, building and finishing work with a coding agent.

The skills are plain `SKILL.md` folders, so the same files work in Claude Code, Codex, Antigravity and any other tool that reads the [Agent Skills](https://agentskills.io) format.

## What you get

| Skill | What it does |
| --- | --- |
| `create-plan` | Reads the code, asks only what the code can't answer, and writes a plan. Also changes an existing plan. |
| `implement-plan` | Builds the plan phase by phase and ticks only the checks it saw pass. |
| `validate-plan` | Compares the finished work with the plan and adds a verdict to it. |
| `create-handoff` | Writes down where unfinished work stands. To continue, paste the line it gives you into a new session. |
| `wrap` | Closes finished work: corrects the documents it changed, records decisions and dead ends, rewrites the project's Now page and suggests up to three prompts to run next. |

Claude Code also gets two helpers that the skills can call:

| Agent | What it does |
| --- | --- |
| `codebase-analyzer` | Explains how something works, where it lives and what to model new work on. Can't change files. |
| `coder-agent` | Builds one well-defined change, for work that can be done at the same time as other work. |

## Using it

Ask in your own words ("plan this", "wrap this up"), or call a skill by name: `/wrap` in Claude Code, `$wrap` in Codex.
Codex shows its model only the names of skills, not what they do, so naming the skill is more reliable there.

Small changes need none of this: just ask for the change, then `wrap` it if it changed how something works.

## Where documents go

Each skill uses the first of these that fits:

1. The path or document you name.
2. **Tack**, if its MCP server is connected and the repository has a project there. Plans, decisions and the Now page become shared documents, and handoffs become comments on the ticket.
3. `~/thoughts/<project>/`, where `<project>` is the name of the repository's main folder. All worktrees of a repository share it.

## Install

```bash
./install.sh                  # the tools found on this computer, after asking
./install.sh --claude         # ~/.claude
./install.sh --codex          # ~/.agents/skills
./install.sh --antigravity    # ~/.gemini/config/skills
./install.sh --to <folder>    # any other tool that reads SKILL.md folders
./install.sh --dry-run        # show what would happen
./install.sh --uninstall
```

Run it again to update. It replaces PRISM's own files and removes those PRISM no longer has. A file you wrote or changed is never lost: it stays where it is, or moves to `~/.prism/set-aside/` if PRISM needs its place.

`./install.sh --help` lists the remaining options and the variables that change the folders.

## Coming from an earlier version

The commands are skills now, and their names use hyphens because the format doesn't allow underscores.

| Before | Now |
| --- | --- |
| `/create_plan`, `/iterate_plan` | `create-plan` |
| `/quick_loop` | Just ask for the change. `create-plan` says so when a plan isn't worth it. |
| `/implement_plan`, `/validate_plan` | `implement-plan`, `validate-plan` |
| `/create_handoff`, `/resume_handoff` | `create-handoff`, which starts with how to continue |
| `/diff_review`, `/research_codebase`, `/local_review`, `rlm-recursive-context`, and the agents not listed above | Removed. Coding agents can do this without special instructions. The installer also removes the browser review tool and its notification hook. |
| Windsurf workflows | Removed. Use `--to <folder>` if your version reads skills. |

Earlier versions left a `.bak` copy of every file each time you installed. `./install.sh --clean-backups` deletes the ones that hold only PRISM's own files, after asking, and lists the rest.

## License

Apache License 2.0, see [`LICENSE`](./LICENSE).
