# CLAUDE.md

PRISM is a small set of skills and helper agents. `install.sh` copies them into coding tools. `README.md` lists what there is and how to use it: keep it in step with the files.

- `skills/<name>/SKILL.md`: the skills. They must work in Claude Code, Codex and Antigravity.
- `agents/*.md`: helpers for Claude Code only. A skill may suggest one, but must also work without it.
- `install.sh`: plain bash that runs on macOS's bash 3.2.
- `test.sh`: checks all of the above in temporary folders. Run it before every commit.

## Writing a skill

- The frontmatter has only `name` and `description`. The name equals the folder name, in lowercase with hyphens. The description says what the skill does and when to use it. Codex shows its model only the name, so the name must make sense by itself.
- Write what a good agent would not do by itself, and leave out the rest. Most skills fit in 80 lines. If a rule needs capital letters, explain the reason instead.
- "Where documents go" and "If nobody is there to answer" are the same word for word in every skill that has them. `test.sh` checks this, so change them everywhere.
- `wrap` depends on Tack: the title `Now` and the two headings of that page are what its Home page looks for.
- Before adding a skill, ask whether an existing one can do it. Remove the ones nobody uses.

## Installer rules

- Never overwrite or delete a file that isn't an unchanged PRISM file.
- When you remove or rename a skill or agent, the manifest takes care of it. `EARLIER_FILES` is only for versions from before there was a manifest, so don't add to it.
- Don't try it out on your own home folder. Use `test.sh`, or `--dry-run`.
