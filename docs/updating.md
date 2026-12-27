# Updating

`youngblood update` brings the command and your app to the newest version of Youngblood. This page also explains how to update
the other packages that your app uses.

After reading this guide, you will know:

- What the update changes, and what it leaves alone.
- How to update an app safely, and how to go back.
- How to use a different version of the library.
- How to add, update and remove packages with `blood pkg`.

## Update an app

First commit your work, so that you can see and undo what the update changes. Then look at what is new, in the folder of the
app:

```bash
youngblood update --dry-run
```

```
Youngblood is up to date (22ceae5).
Youngblood v0.1.0 -> 22ceae5

Dry run: nothing changed. Without --dry-run, the command does this:
  change  package.blood
  change  package.lock
  change  apps/package.lock
  ...
  add     app.blood: sql.Migration { version: 6, name: "youngblood_6", up: youngblood.MIGRATION_6 },
```

If there is a newer command, the first line says so. The rest shows what the command that you have now would do. The newer
command can do more.

Then update:

```bash
youngblood update
```

At the end, it checks the code of the app and of the native apps:

```
Updated the app to Youngblood 22ceae5.

Copy the database before you start the app. The new migrations cannot be undone.
Then run youngblood serve. It runs the migrations first.
```

You see the last two lines only if there are new migrations. For SQLite, stop the app and copy the database with the files next
to it:

```bash
mkdir -p ../bookshelf-backup
cp -r bookshelf.db* ../bookshelf-backup/
```

Then run `blood test`, start the app and commit the update.

## What it updates

| Part | What happens |
|---|---|
| The `youngblood` command | It is replaced with the newest one, which then updates the app |
| The library | `package.blood`, `package.lock` and the packages in `apps/` move to the version that belongs to the command |
| The framework's migrations | New ones go in `app.blood`, after your own. `youngblood serve` runs them |
| The skills for coding agents | They are replaced, in `.agents/skills` and `.claude/skills`. Put your own instructions in `AGENTS.md` |
| The version of Blood | It moves to the one that Youngblood was tested with, in `package.blood`, `apps/workspace.blood` and the `Dockerfile`. A newer one stays |
| Older native apps | An iPhone or Android app from before the native screens gets them, if you did not change its files. If you did, the command says what to do |

Pages, models and other code from `youngblood generate` stay as they are, because that code is yours. A new version of a
generator changes only what you generate from then on.

If `main.blood` of an older app needs new lines, the command prints them for you to add.

## Update only the command

In a folder without an app, `youngblood update` updates only the command:

```
Youngblood is up to date (22ceae5).
There is no app in this folder.
```

What is newest depends on how you installed it:

- **From a release:** the command moves to the latest release, and your apps move to the library of that release.
- **From a clone:** the command follows the branch `main`, and so do your apps. The update downloads `main` and builds that. It
  leaves your clone alone, and does not include changes that you made in it. To use those, run `./install.sh` in the clone.

To change from one to the other, install the command the other way. [Getting started](getting-started.md#install-youngblood) has
both. The command stays where it is, normally in `~/.youngblood/bin`.

## When an update fails

- **Before anything is written.** The new files are prepared in a temporary folder. If a download fails, the message ends with
  "Nothing changed" and the app is as it was. The update of an app needs an internet connection.
- **The command cannot look for a newer one.** Check your internet connection, and try again. In the folder of an app, you see a
  warning, and the update goes on with the app.
- **`blood check` finds problems.** The app is updated, but your code does not fit the new version. Correct the code, or go
  back.
- **The app is newer than the command.** Update the command first. An app does not go back to an older release by itself.

To go back, undo the changes with Git. This also undoes other changes that you did not commit:

```bash
git restore .
```

The dry run shows with `create` which files are new. Delete those by hand. If the new migrations have run, put back your copy of
the database too.

[`youngblood doctor`](doctor.md) shows if the app and the command have the same version.

## Use a different version

An app gets the library from the address in `package.blood`. To move it to another branch, a tag or your own fork, name it once:

```bash
youngblood update --library https://github.com/withyoungblood/youngblood.git#v0.1.0
```

What follows `#` is a tag if it looks like `v0.1.0`, and a branch if not. `youngblood new` has the same option.
If the value does not have this form, the update stops before it changes anything.

A later `youngblood update` moves an app from Youngblood's own repository back to the version of the command, so name the
version again each time. An app that follows a branch of a fork stays on it. For a fork with a tag, you must give the version.

The generators write code for the library of the command. An app with a much older library may not accept that code. For
example, a new app from version 0.2.0 of the command does not build with the library of 0.1.0.

## Other packages

Your app can use other packages than Youngblood. These belong to the app, so `youngblood update` does not look for new versions
of them. Blood has a command for this, `blood pkg`. Run it in the folder of the app.

| Command | What it does |
|---|---|
| `blood pkg add NAME` | Adds a package of Blood itself, such as `yaml` |
| `blood pkg add GIT-URL --tag=TAG` | Adds a package from Git. Use `--branch` to follow a branch, and `--path` if it is in a folder |
| `blood pkg update NAME` | Moves a package that follows a branch to its newest commit |
| `blood pkg remove NAME` | Removes a package |
| `blood pkg why NAME` | Shows which package needs it |
| `blood pkg info NAME` | Shows its version, source and access |

`add`, `update` and `remove` take `--dry-run`. They write `package.blood` and `package.lock`, so commit both files.

```bash
blood pkg add yaml
```

```
pkg: added yaml
  Dep { name: "yaml", source: .Blood }
  + yaml 0.1.0 (f3fc22cb0bea)
```

### Update a package

What you do depends on where the package comes from:

- **A package of Blood**, with `source: .Blood`, has the version of Blood. It moves when `youngblood update` moves the app to a
  newer Blood.
- **A package with a tag** stays on it. To move it, add it again with the new tag. This changes the line that is there:

  ```bash
  blood pkg add https://github.com/you/covers.git --tag=v1.1.0
  ```

- **A package with a branch** moves with `blood pkg update covers`.

Always give a name to `blood pkg update`. Without one, it updates all packages that follow a branch. That can include
Youngblood, and `blood pkg` does not add the migrations that come with a newer Youngblood.

### Access

A package can use files, the network and other parts of the system only if `package.blood` allows it. If it asks for more, `add`
stops and shows what to allow:

```bash
blood pkg add pg
```

```
pkg: authority approval required (no files modified)
  direct dependency 'pg' requires caps: [.Clock, .Fs, .Net, .Random]
    manifest: Dep { name: "pg", source: .Blood, caps: [.Clock, .Fs, .Net, .Random] }
    flags:    --caps Clock,Fs,Net,Random
```

Allow only what makes sense for that package. If you agree, run the command again with these flags.

### Packages of the native apps

The iPhone, Mac and Android apps in `apps/` have packages of their own, and a `package.lock` of their own. Run `blood pkg` in
the folder of the native app that uses the package, such as `apps/desktop`. `youngblood update` does move Youngblood's own
packages there.

## Next

- [Commands](commands.md#update) lists the options of `update`.
- [Deploy](deploy.md) puts the new version on your server.
- [Doctor](doctor.md) helps if the app does not start after an update.
