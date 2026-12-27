# Doctor

`youngblood doctor` finds out why something does not work. It checks this computer and the app in the current folder, and shows
the command that corrects each problem.

After reading this guide, you will know:

- How to read what the doctor prints.
- What it checks, and when a check counts as a problem.
- How to use it in a script.

## Run it

Run the doctor in the folder of the app:

```bash
youngblood doctor
```

This is the output when a different program uses the app's port. A part is left out here:

```
Tools
  ok: Blood 0.0.23
  ok: Clang 18
  ok: Git version 2.43.0
  optional: The iPhone app needs a Mac with Xcode.
  ...

Database
  ok: SQLite, in bookshelf.db

App
  ok: package.lock
  ok: Youngblood 22ceae5, the same as the youngblood command
  failed: Port 12106 is in use, but this app did not answer there.
      BOOKSHELF_PORT=12107 youngblood serve

Deploy
  optional: The app has no server and domain yet. The first deploy asks for them.
      youngblood deploy
  ok: The app has accounts

1 problem to correct.
```

| In a terminal | In a script or a file | Meaning |
|---|---|---|
| Green ✓ | `ok` | This works |
| Red ✗ | `failed` | Something that is needed does not work. Correct it |
| Blue ○ | `optional` | Something is missing or different, and the app can do without it |

The lines below a problem are commands to copy. Read them before you run them, because some install a program or change a
setting. The doctor itself changes nothing. It also shows no passwords.

In a folder without an app, the doctor checks only the tools.

## Tools

| Check | When it is needed |
|---|---|
| Blood, in the version that the app asks for or later | Always |
| Clang 16 or later. Apple's own Clang has other numbers, and needs 15 or later | Always |
| Git | Always |
| Xcode | After you built the iPhone app in this folder |
| Java 17 or later, the Android SDK in `ANDROID_HOME`, and the NDK version that the app asks for | After you built the Android app in this folder |
| Docker with buildx, and Kamal 2.8 or later | When `config/deploy.yml` has your server and domain |

Until then, a missing tool from the last three rows is optional. So you can ignore what it says about Android if you do not make
an Android app. [iPhone](iphone.md), [Android](android.md) and [Deploy](deploy.md) say how to install these tools.

## Database

For SQLite, the doctor checks that you can read and write the file and its folder. If there is no file yet, it says that the app
creates it when it starts.

For PostgreSQL and MySQL, it connects to the server with the settings that the app uses, and waits 5 seconds at most. It tells
you which of these is wrong:

- The server does not answer.
- The server refuses the user or the password.
- The server has no database with this name.
- The address in the settings is not valid.
- The server is MariaDB, which Youngblood does not support.

It also says which setting has the address, such as `development in config/database.yml` or `BOOKSHELF_DB`.
[Databases](databases.md) explains these settings.

## App

| Check | What to do |
|---|---|
| `package.lock` is there | It lists the exact version of each package. `blood pkg lock` creates it |
| The app's library and the `youngblood` command have the same version | If they differ, run `youngblood update`. See [Updating](updating.md) |
| The port is free, or this app runs on it | Stop the other program, or use the free port that the doctor suggests |

The difference between versions is a problem only if both are releases. If one of them follows `main`, the line is optional.

The doctor asks the app on the port for its name. If you see "possibly by a different Youngblood app", another app of yours is
probably still running.

## Deploy

Before the first deploy, all lines here are optional. When `config/deploy.yml` has your server and domain, these are needed:

- The domain is the same in both places in `config/deploy.yml`.
- The app has accounts, or the settings say that everyone can use it.
- For PostgreSQL or MySQL, the file with the database's password is there.

- With a [backup](backups.md), its settings are complete, and the last change on the server is in the bucket. The doctor asks the
  running app for this. It shows the time of the last copy. This can be long ago if nobody changed anything since.

Three more lines stay optional: an SQLite app without a backup, changes that are not in Git yet, and a sign-in to GitHub if the
build needs one. The doctor connects to the server only to check the backup. [Deploy](deploy.md) explains the rest.

## Use it in a script

The command returns 1 if at least one line has `failed`, and 0 if not:

```bash
youngblood doctor > doctor.txt || echo "Something needs correcting. See doctor.txt."
```

## What it does not check

The doctor does not look at your code. For that, use these:

- `blood check` finds mistakes in the code.
- `blood test` runs the [tests](testing.md).
- `youngblood serve` says which migration fails, and why.

## Next

- [Commands](commands.md) describes the other commands.
- [Updating](updating.md) brings the command and the app to the same version.
