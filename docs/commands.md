# Commands

This page describes each command of `youngblood`, with its options and what it changes.

| Command | What it does |
|---|---|
| [`new`](#new) | Creates an app |
| [`generate`](#generate), `g` | Adds a [resource](#generate-scaffold), a [migration](#generate-migration), a [job](#generate-job) or [accounts](#generate-authentication) |
| [`serve`](#serve), `s` | Builds and starts the app |
| [`deploy`](#deploy) | Puts the app on a server |
| [`backup setup`](#backup-setup) | Starts a backup of the database and uploaded files of an app on a server |
| [`backup restore`](#backup-restore) | Puts a copy from the backup on the server |
| [`doctor`](#doctor) | Finds problems with this computer or the app |
| [`whiteboard`](#whiteboard) | Opens a drawing of the app in the browser |
| [`update`](#update) | Updates the command and the app |
| [`create-admin`](#create-admin) | Creates an admin, or resets the password |
| [`console`](#console), `c` | Shows and changes records |
| [`version`](#version) | Shows the versions |

Run each command in the folder of the app. `new`, `doctor`, `update` and `version` also work in other folders.

## All commands

`youngblood --help` lists the commands. For one command, add `--help` or `-h` to it, or put `help` before it:

```bash
youngblood generate scaffold --help
youngblood help generate scaffold
```

**Options.** An option can come before or after the other words. An option with a value takes it after a space or an equals
sign, so `--plural people` and `--plural=people` are the same.

**Typing mistakes.** The command does nothing if it does not know a word, and suggests the closest one:

```
error: there is no command srve. Did you mean serve?
```

**Dry run.** `new`, all generators, `deploy` and `update` have the option `--dry-run`. It shows the changes and does not make
them.

**Exit status.** A script can use these:

| Status | Meaning |
|---|---|
| 0 | The command did what you asked, or showed help that you asked for |
| 1 | There was an error, or a required word is missing |

`serve`, `console` and `create-admin` start the app's own program, and return its status.

**Output.** Results go to standard output. Errors and warnings go to standard error. In a terminal, you see colors, ticks and a
line that says what the command is doing. A script or a file gets only plain words. Set `NO_COLOR=1` to have no colors in a
terminal.

## new

```
youngblood new NAME [OPTIONS]
```

Creates an app in a new folder with this name. It also creates a Git repository there, unless the folder is in one already, and
downloads the packages. It does not make a commit.

| Option | What it does |
|---|---|
| `--database NAME`, `-d NAME` | The [database](databases.md): `sqlite`, `postgresql` or `mysql`. The default is `sqlite` |
| `--wasm` | Adds a page that runs WebAssembly, with a small [game](games.md) |
| `--dry-run` | Shows the files that it would create |
| `--library SPEC` | Uses a different version of the library, as `GIT-URL#BRANCH` or `GIT-URL#TAG`. See [Updating](updating.md#use-a-different-version) |

The name has lower-case letters, digits and single underscores, starts with a letter, and has 40 characters at most. It is also
the name of the database and the start of the app's settings, such as `BOOKSHELF_PORT`. If the folder exists, the command stops.

```bash
youngblood new bookshelf
youngblood new shop --database=postgresql
youngblood new maze --wasm
```

The first one ends like this:

```
Created bookshelf. Next:

  cd bookshelf
  youngblood generate scaffold book title:text author:text:optional
  youngblood serve
```

With PostgreSQL or MySQL, it also shows the command that creates the database. If the packages cannot be downloaded, the app is
there, and the message says what to run when the problem is solved.

## generate

```
youngblood generate GENERATOR
```

Adds code to the app. Without a generator, it lists them. `g` is short for `generate`.

Generators add files and lines, and never replace a file that exists. In `app.blood`, they put lines above comments such as `//
youngblood:resources`, so keep those comments. If one is gone, the generator shows the lines for you to add by hand.

There is no command that removes what a generator added. Commit your work first, so that you can go back with Git.

### generate scaffold

```
youngblood generate scaffold NAME FIELD:TYPE... [OPTIONS]
```

Adds a [resource](resources.md): a table, pages, a JSON API, tools for AI assistants, a place in the admin, a test and screens
in the native apps. The name is in the singular, such as `book`. The command makes the plural for the table and the addresses.

| Option | What it does |
|---|---|
| `--plural WORD` | The plural, if it is irregular, such as `people` for `person` |
| `--dry-run` | Shows the changes |

| Type | What it holds |
|---|---|
| `text` | One line of text |
| `longtext` | More than one line of text |
| `number` | A whole number |
| `flag` | Yes or no |
| `time` | A date and time |
| `file` | An uploaded [file](files.md). The app needs accounts first |
| `reference` | A record of the resource with the same name, which must exist |

A field is required. To make it optional, add `:optional`. A flag cannot be optional. [Resources](resources.md) says how each
type is stored.

```bash
youngblood generate scaffold book title:text author:text:optional
youngblood generate scaffold loan borrower:text returned:flag book:reference
youngblood generate scaffold person name:text --plural=people
```

```
  create  features/books/books.blood
  create  features/books/books_tests.blood
  create  features/books/resource.blood
  create  features/books/pages.blood
  create  features/books/api.blood
  create  features/books/tools.blood
  create  .features/books.yaml
  create  apps/shared/books.blood
  add     app.blood: bookshelf.books.resource(mut parts)?,
  add     app.blood: "books" => bookshelf.books.show(action, req)?,
  add     app.blood: "books" => bookshelf.books.answer(action, req)?,
  add     app.blood: "books" => bookshelf.books.call_tool(call)?,
  add     app.blood: sql.Migration { version: 7, name: "create_books", up: bookshelf.books.CREATE_BOOKS },
  add     apps/shared/app.blood: books(),

blood check
ok: check

blood check, in apps
ok: check

To start the app, run youngblood serve. This also runs new migrations.
```

If `blood check` finds a problem, the command fails, but the new files stay.

### generate migration

```
youngblood generate migration NAME [--dry-run]
```

Adds a change to the database. It puts a line in `migrations()` and a constant at the end of `app.blood`. Replace the text of
the constant with your SQL. The app does not start before you do.

```bash
youngblood generate migration add_isbn_to_books
```

```
  add     app.blood: sql.Migration { version: 8, name: "add_isbn_to_books", up: ADD_ISBN_TO_BOOKS },
  add     app.blood: const ADD_ISBN_TO_BOOKS: str = "write the SQL here"

Write the SQL in ADD_ISBN_TO_BOOKS, at the end of app.blood. The app cannot start before that.
```

`youngblood serve` runs the migration. [Resources](resources.md) shows how to add a field with one.

### generate job

```
youngblood generate job NAME [--dry-run]
```

Adds work that runs in the background. The command creates `background/NAME.blood`, a test and a feature map, and lists the job
in `app.blood`. Then it runs `blood check`. The comment in the new file says how to queue the job. See [Background
jobs](jobs.md).

```bash
youngblood generate job send_reminder
```

```
  create  background/send_reminder.blood
  create  background/send_reminder_tests.blood
  create  .features/send_reminder.yaml
  add     app.blood: youngblood.jobs.Job { name: "send_reminder" },
  add     app.blood: "send_reminder" => bookshelf.background.send_reminder(std.json.decode<bookshelf.background.SendReminder>(args)?)?,
```

### generate authentication

```
youngblood generate authentication [--dry-run]
```

Adds [accounts](accounts.md), with pages to sign up, sign in and reset a password. It changes only `has_accounts` in `app.blood`
to `true`, because the library has the pages and each app has the tables. Then it runs `blood check`. If the app already has
accounts, it fails.

```bash
youngblood generate authentication
```

```
  change  app.blood

People must now sign in to use the app. They create an account at /sign-up.
To create all accounts yourself in the admin, start the app with BOOKSHELF_SIGN_UP=closed.

In resources that you generate from now on, each record belongs to the person who adds it.
These stay shared, because their records have no owner: books
Everyone who signs in can read and change them.
```

## serve

```
youngblood serve
```

Builds the app, runs new migrations and starts it. `s` is short for `serve`. The program is in `build/`, with the name of the
app. Settings come from [environment variables](settings.md), so `serve` has no options:

```bash
youngblood serve
BOOKSHELF_PORT=8000 youngblood serve
```

```
Building bookshelf. The first build takes about 1 minute.
Ran 7 migration(s) on bookshelf.db.
Bookshelf is running at http://localhost:12080
```

After you change code, stop the app with Ctrl-C and run `serve` again. The app finishes the requests that are open before it
stops, and returns 0. If the build or a migration fails, or the port is in use, it returns 1.

Youngblood 0.1 had the name `server` for this command, and that still works.

## deploy

```
youngblood deploy [OPTIONS]
```

Puts the last Git commit on a Linux server, with [Kamal](https://kamal-deploy.org). [Deploy](deploy.md) says what you need and
what happens.

| Option | What it does |
|---|---|
| `--dry-run` | Shows the server, the address and warnings, and starts nothing |
| `--yes` | Does not ask before the first deploy. A script needs this, because it cannot answer |

The first deploy asks for the server and the domain, and writes them to `config/deploy.yml`. A script cannot answer that either,
so write them in the file first. `--yes` does not allow an app without accounts. For that, the settings must have
`BOOKSHELF_ACCESS: everyone`.

```bash
youngblood deploy --dry-run
```

```
warning: config/deploy.yml has an example server and domain. The first deploy asks for yours.
warning: bookshelf has no accounts. Everyone who opens https://bookshelf.example.com can read, change and delete its data.
Deploy bookshelf:
  Server    192.0.2.1
  Address   https://bookshelf.example.com
  Database  SQLite, on the server
...
```

It returns 1 if the new version does not start. If you answer no to its last question, nothing is deployed and it returns 0.

## backup setup

```
youngblood backup setup
```

Asks for a bucket of Amazon S3, or of a service that works like it, and for its key. It tries them, and then changes the files for
the deploy. The backup starts with the next `youngblood deploy`, and contains the database and the uploaded files. The command needs a terminal, and works only for an SQLite app. If the
bucket or the key does not work, it changes no settings and returns 1. See [Back up an app](backups.md).

## backup restore

```
youngblood backup restore [OPTIONS]
```

Replaces the database on the server with a copy from the [backup](backups.md#go-back-to-an-earlier-time). The app stops for a
moment. The database from before stays on the server as a file. Uploaded files that the app deleted in the last 30 days come back when
the copy needs them.

| Option | What it does |
|---|---|
| `--at TIME` | Goes back to this time, in UTC, such as `"2026-12-27 14:30"`. Without it, you get the newest copy |
| `--dry-run` | Shows both databases, and changes nothing |

It asks before it replaces the database, so it needs a terminal. It returns 1 if it cannot restore the copy, or if the app does not
start with it.

## doctor

```
youngblood doctor
```

Checks the tools on this computer and, in the folder of an app, its database, its setup and its deploy settings. It changes
nothing. Below each problem, it shows the command that corrects it. [Doctor](doctor.md) explains each line.

It returns 1 if something that is needed does not work. Missing parts that are optional do not count.

## whiteboard

```
youngblood whiteboard [stop]
```

Opens a drawing of the app in the browser, which you and a coding agent can change together. The first time, the command creates
the drawing, `whiteboard.html`, from the feature maps of the app. [Whiteboard](whiteboard.md) shows how to draw.

```bash
youngblood whiteboard
```

```
Created whiteboard.html from the feature maps.
The whiteboard is at http://localhost:12583
To draw without the browser, edit whiteboard.html. The comment at the top of the file tells you how.
To stop the whiteboard, run youngblood whiteboard stop.
```

The whiteboard runs in the background, and the command returns at once. The port is between 12100 and 12899, and each folder
normally keeps its own. The whiteboard stops half an hour after you close the page, or when you run
`youngblood whiteboard stop`. The drawing stays.

## update

```
youngblood update [OPTIONS]
```

Updates the `youngblood` command. In the folder of an app, it then updates the library, the framework's migrations and the
skills for coding agents too. It does not change your pages. [Updating](updating.md) explains each step, and how to update other
packages.

| Option | What it does |
|---|---|
| `--dry-run` | Shows what is new and what would change in the app |
| `--library SPEC` | Moves the app to a different version of the library, as `GIT-URL#BRANCH` or `GIT-URL#TAG` |
| `--canary` | Moves the command to `main`, and your apps to the library on that branch |

```bash
youngblood update --dry-run
```

```
Youngblood is up to date (0.2.0).
Youngblood v0.1.0 -> 0.2.0

Dry run: nothing changed. Without --dry-run, the command does this:
  change  package.blood
  change  package.lock
  ...
  add     app.blood: sql.Migration { version: 6, name: "youngblood_6", up: youngblood.MIGRATION_6 },
```

It returns 0 if all is up to date. It returns 1 if the app cannot be updated, or if its code has problems after the update.

## create-admin

```
youngblood create-admin EMAIL
```

Creates an account for the [admin](admin.md) and prints its password. For an address that is an admin already, it sets a new
password. It also builds the app and runs new migrations.

```bash
youngblood create-admin you@example.com
```

```
Sign in at /admin with this password. You cannot see it again.
ef125010451d1e9f471e252bd39e8d
```

An admin's login works only at `/admin`. It is not an account of the app. For an app on a server, see [Deploy](deploy.md).

## console

```
youngblood console [EXPRESSION] [OPTIONS]
```

Shows and changes the app's records. `c` is short for `console`. Without an expression, it opens a prompt. With one, it runs
that line and stops. [Console](console.md) lists what you can type.

| Option | What it does |
|---|---|
| `--sandbox` | Undoes all changes when the console stops |
| `--json` | Shows the answer as JSON |

Put quotes around an expression with spaces or brackets:

```bash
youngblood console
youngblood console books.count --json
youngblood console 'books.where(author: "George Eliot")' --json
youngblood console < steps.txt
```

The third one answers:

```json
[{"id":1,"title":"Middlemarch","author":"George Eliot","created_at":1798380703,"updated_at":1798380703}]
```

Standard output has only the answer. An expression or a file of lines stops at the first line that fails, and returns 1. A
mistake at the prompt does not change the status. The console needs a database, and does not run migrations. If it asks for one
of these, run `youngblood serve` first.

## version

```
youngblood version
```

Shows the version of the command, its channel and Blood. The channel is `release` for a GitHub download, and `source` for a
build from a clone. In the folder of an app, it also shows the library that the app uses. `youngblood --version` does the
same. The number comes from the [latest release](https://github.com/withyoungblood/youngblood/releases/latest) when you
installed from GitHub, or from this repository when you built from a clone.

## Commands of Blood

An app is a normal Blood package, so the commands of Blood work in it too. You need these most often:

| Command | What it does |
|---|---|
| `blood check` | Finds mistakes in the code. Run it in `apps/` too if you change something there |
| `blood test` | Runs the [tests](testing.md) |
| `blood lint` | Finds code that is unused or unsafe |
| `blood guide` | Explains the language. `blood guide std` explains the standard library |
| `blood pkg` | Adds and updates [other packages](updating.md#other-packages) |
