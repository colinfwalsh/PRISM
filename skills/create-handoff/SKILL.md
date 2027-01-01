---
name: create-handoff
description: Write down where unfinished work stands so another session can continue it. Use when stopping partway, when the context is nearly full, or when asked for a handoff.
---

# Create a handoff

Write for a new session that knows nothing about this one. It can read the code and the history, so give it what those don't show. If the work is finished, use `wrap` instead.

## Where it goes

Use the first of these that fits:

1. The path you were given.
2. A comment on the ticket (`add_comment`), if the work has a ticket in Tack and the `tack` MCP server is connected. Everyone in the workspace can read it, so leave out secrets and personal details.
3. `~/thoughts/<project>/handoffs/YYYY-MM-DD-HHMM-<short-name>.md`, where `<project>` is the name of the repository's main folder, even in a worktree: `basename "$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")"`.

## Shape

```markdown
# Handoff: <the work>

<date and time> · branch `<name>` at `<short commit>` · <clean, or what is uncommitted> · plan: <path or key>

Before you continue: check that the branch and commit still match, then read <the two or three files that matter most>.

## What was asked
The request in the person's own words where they matter, with every limit they set.

## Where it stands
- Done and checked: how it was checked.
- Started: what is missing.
- Not started.

## Next
1. The first step, clear enough to start at once.

## Worth knowing
What took time to find out, with `path:line`. What was tried and dropped, and why.

## Left behind
Processes still running, worktrees, test data, temporary files, questions nobody has answered.
```

- Check the facts with commands before you write them down: the branch, the commit, what is uncommitted, which checks pass right now.
- Point to code instead of pasting it. Quote an error only if the next session needs its exact words.
- Say what you don't know. A guess written as a fact costs the next session more than a gap.

End with one line the person can paste into a new session: `Continue from <ticket key or path>.`
