<p align="center">
  <img src="docs/banner.png" width="480" height="175" alt="Youngblood. Heart included. Written in Blood.">
</p>

# Youngblood

[![BloodPkg](https://bloodpkg.org/badge/withyoungblood/youngblood.svg)](https://bloodpkg.org/pkg/withyoungblood/youngblood/youngblood/)

Youngblood is a full-stack framework for [Blood](https://blood-lang.org). Blood is a compiled programming language.

A command-line tool creates the app and writes the code. A library does the work that every app needs.

You describe a resource, such as books with a title and an author. One command then gives you:

- A table in the database, and web pages to list, add, change and delete books.
- A JSON API, with an OpenAPI document and a page to try the API.
- Tools for AI assistants, with an [MCP](https://modelcontextprotocol.io) server in the app.
- A place in an admin site.
- Screens in native apps for iPhone, Mac and Android.
- A test, and a feature map that shows where the code is.

The code is in your app. You can edit it.

## Try it in a minute

```bash
curl -fsSL https://github.com/withyoungblood/youngblood/releases/latest/download/install.sh | sh
youngblood new bookshelf && cd bookshelf
youngblood generate scaffold book title:text author:text:optional
youngblood serve
```

Then open http://localhost:12080/books.

![The generated books list with search](docs/images/try-it-books.png)

## Status

**Youngblood is new.** Expect rough edges, and changes between versions.

The cryptography and TLS in Blood are not audited. The Blood website advises against their use in production.
Until that changes, use Youngblood for local and private apps.

## Community

The Discord is at [discord.gg/tVrm9rdpJh](https://discord.gg/tVrm9rdpJh).

## Install

You need Git, Clang 16 or later, and one of these computers:

- A Mac with Apple silicon. `xcode-select --install` installs Clang and Git.
- Linux on x86-64 or ARM. On Debian and Ubuntu, `sudo apt install git clang curl` installs what you need.

```bash
curl -fsSL https://github.com/withyoungblood/youngblood/releases/latest/download/install.sh | sh
```

The installer puts the `youngblood` command in `~/.youngblood/bin`. It compares the download with a checksum.
It also installs Blood if Blood is missing.
If your terminal cannot find `youngblood`, the installer prints a command that adds `~/.youngblood/bin` and `~/.blood/bin` to `PATH`.
The [latest release](https://github.com/withyoungblood/youngblood/releases/latest) is the version this installs.

To build the command from source, use a clone:

```bash
git clone https://github.com/withyoungblood/youngblood.git
youngblood/install.sh
```

A command from a release makes apps that use the library of that release. A command from a clone makes apps
that follow `main`. Install the other way to switch.

## Make a first app

```bash
youngblood new bookshelf
cd bookshelf
youngblood generate scaffold book title:text author:text:optional
youngblood serve
```

The first `generate` and the first `serve` take up to a minute each. These commands compile the library.
The app is then at http://localhost:12080. You can add books at once.

| Address | What is there |
|---|---|
| `/books` | The pages for books |
| `/api/v1/books` | The same books as JSON. Documentation is at `/api/v1/docs` |
| `/connect` | How an AI assistant can list, add and change them |
| `/admin` | The admin. `youngblood create-admin you@example.com` prints a password for it |

The code for books is in `features/books/`. Open pages show each change at once. The change can come from
another tab, the API or an assistant.

A new app has no user accounts. Everyone who opens the app can change everything.
The app only answers on the computer that it runs on.
To add sign-up, sign-in and password reset, run `youngblood generate authentication`.

## Essentials

| Command | What it does |
|---|---|
| `youngblood g scaffold NAME FIELD:TYPE...` | Adds a resource. `g` is short for `generate` |
| `youngblood s` | Builds the app and starts it. `s` is short for `serve` |
| `youngblood doctor` | Finds problems on this computer and in the app |
| `youngblood COMMAND --help` | Explains a command |

[Getting started](docs/getting-started.md) builds this app step by step, and explains the code.
The [guides](docs/README.md) cover one topic each.

## Examples

- [`bookshelf`](examples/bookshelf/README.md) is an app exactly as the command writes it.
- [`kitchen_sink`](examples/kitchen_sink/README.md) has every field type and some code of its own. In a clone,
  `bin/kitchen-sink start` serves it with sample data and prints the accounts to sign in with.
  [Its guide](examples/kitchen_sink/TESTING.md) lists what to try.
- [`checklist`](examples/checklist/README.md) shows native iPhone and Android screens from Blood, without
  Youngblood.

## Work on Youngblood

The library is in `lib/`. The native apps' code is in `clients/`. The command and its templates are in `cli/`.
The [feature maps](https://featuremaps.org) in `.features/` say where each part lives and what it touches.
[AGENTS.md](AGENTS.md) has the rules for changing the code, for people and for coding agents.

```bash
pip install feature-map-cli
bin/feature-map list
bin/check
bin/check --all
```

`bin/check` compiles the code and runs the tests. With `--all` it also generates the example apps. It then
tests the pages, API, assistant tools and admin of the kitchen sink. That check takes several minutes.

CI only compiles. Run one of these checks before you open a pull request that changes the code.
`./install.sh` builds the `youngblood` command from your clone.

## License

Youngblood is released under the [MIT License](LICENSE). [Third-party notices](THIRD_PARTY_NOTICES.md) lists
the work of others that is in it.
