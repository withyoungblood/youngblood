# Work with coding agents

A new app has files that tell a coding agent how the app works. An agent reads them before it changes the code. They are plain
text, so they are useful for people too.

After reading this guide, you will know:

- What `AGENTS.md`, the skills and the feature maps are for.
- Which of these files you can change.
- How to find a feature, and how to check that its map is correct.
- How an agent can look at the app's data.

## What a new app has

| File | What it is for |
|---|---|
| `AGENTS.md` | The rules for this app's code |
| `.agents/skills/` | Two skills: how to draw the app, and how to build it |
| `.claude/skills/` | The same two skills, where Claude Code looks for them |
| `.features/` | A map of each feature, with the files that it uses |
| `bin/feature-map` | A command that searches and checks the maps |

You need no setup. Open the app's folder in your agent, and describe what you want.

## AGENTS.md

`AGENTS.md` tells an agent which commands to run after an edit, where code belongs, and what it must not do. For example, it must
not edit a [migration](resources.md) that has run.

The file is yours. Write your own instructions there, such as the words that your team uses. `youngblood update` does not change
it.

## The two skills

A skill is a set of instructions that an agent reads when the work needs it.

| Skill | When the agent uses it |
|---|---|
| `youngblood-whiteboard` | You describe an idea, or ask for a drawing. The agent draws it on the [whiteboard](whiteboard.md) |
| `youngblood` | You say "now make this", or ask for a thing, a page, a job or a game. The agent builds it with the `youngblood` command |

[`youngblood update`](updating.md) replaces both skills when a new version changes them, and adds them to an app that has none. Do
not write in these files. Put your instructions in `AGENTS.md`.

## Feature maps

A [feature map](https://featuremaps.org) is a short file about one feature. It says what the feature is for, where its code is,
and what else it touches. `youngblood generate` writes one for each resource and each job. This is part of `.features/books.yaml`:

```yaml
feature_name: books
purpose: "Keeping books that everyone who uses the app can change, through pages, the JSON API, MCP tools and the admin."

entry_points:
  - features/books/resource.blood
  - features/books/pages.blood
  - features/books/books.blood

user_flow:
  primary: "Person → /books → add, open, edit or delete → model function checks the input → list"
```

The command `bin/feature-map` is in the app, but the program that it starts is not. Install that first. It needs Python:

```bash
pip install feature-map-cli
bin/feature-map list
```

```
features:
- announce_book
- books
- bookshelf
```

If your system refuses to install packages with `pip`, use an environment in the app. `bin/feature-map` finds it there, and Git
ignores it:

```bash
python3 -m venv .venv
.venv/bin/pip install feature-map-cli
```

| Command | What it does |
|---|---|
| `bin/feature-map list` | Lists the features |
| `bin/feature-map search book` | Finds the maps that have a word in them |
| `bin/feature-map books` | Shows one map |
| `bin/feature-map validate` | Checks that each map has the correct form |
| `bin/feature-map check` | Finds files in the maps that no longer exist |
| `bin/feature-map init` | Adds a skill that explains to agents how to write maps |

When you or an agent change a feature, change its map in the same commit. Then run `validate` and `check`.

In a new app, `validate` warns that the map of the app itself has no `related_features`. This is a warning, and not an error. To
stop it, list a feature there after you add one, such as `- books (its pages are in the menu)`.

The maps also become the boxes on the [whiteboard](whiteboard.md). A box without a map is shown as "Not built yet".

## Let an agent look at the data

An agent can read and change records with one command, and gets JSON:

```bash
youngblood console 'books.where(author: "George Eliot")' --json
```

This reaches the records of all people. To let an agent try a change without keeping it, add `--sandbox`. [The
console](console.md) explains both.

This guide is about agents that change the app's code. To let an AI assistant use the finished app, see [AI assistants](mcp.md).

## When an agent cannot continue

`youngblood doctor` finds problems with the computer and the app's setup, and shows a command that corrects each one. It changes
nothing. The skill tells the agent to run it first when something fails. See [Doctor](doctor.md).

## Next

- [Draw the app first](whiteboard.md): plan an app together with an agent.
- [Resources](resources.md): what `youngblood generate` writes, and how to change it.
