# Deploy an app

`youngblood deploy` puts the app on a Linux server of your own, behind HTTPS. It uses [Kamal](https://kamal-deploy.org), which
runs the app in a Docker container.

After reading this guide, you will know:

- What you need before the first deploy.
- What the files for a deploy do, and how to change the settings.
- How to make an admin, read the logs and go back to an older version.
- How to back up the app.
- What was tested, and what was not.

> **Before you put an app on the internet:** Blood's cryptography and TLS are unaudited, and its website advises against using
> them in production. Read [Security](security.md) first. Until that changes, use Youngblood for local and private apps.

## What was tested

- The deploy was tested with Kamal 2.13 and a container on the same computer as the server, for SQLite, PostgreSQL and MySQL. The
  test covered a first deploy, a deploy of new code, uploaded files after a deploy, and an SQLite app whose new version does not
  start.
- It used a certificate made for the test. A certificate from Let's Encrypt, which a real deploy gets, was not tested.
- We have no record of a deploy to a real server, from a Mac, or to a server with an ARM processor.

For your first deploy, use a server and data that you can lose.

## What you need

- A server with Ubuntu or Debian that you can reach with `ssh root@ADDRESS`. Kamal installs Docker on it. Ports 22, 80 and 443
  have to be open.
- A domain that points to the server.
- Docker on your computer, and it must be running.
- Kamal 2.8 or later on your computer, which needs Ruby 3.2 or later. On Linux, run `gem install kamal`. On a Mac, `youngblood
  deploy` prints the commands.
- [Accounts](accounts.md) in the app, unless everyone may use it.
- A commit in Git with all your changes. Kamal builds the last commit.

You need no account at a Docker registry. The image goes from your computer to the server over SSH.

To check your computer and the app, run [`youngblood doctor`](doctor.md) in the app's folder. Its last section is about the
deploy:

```
Deploy
  ok: The app's address is https://books.example.org
  ok: The app has accounts
  optional: The app has no commit in Git. A deploy uses the last commit.
      git add --all . && git commit -m "Deploy the app"
```

## The first deploy

First look at the plan. `--dry-run` starts nothing:

```bash
youngblood deploy --dry-run
```

```
warning: config/deploy.yml has an example server and domain. The first deploy asks for yours.
Deploy bookshelf:
  Server    192.0.2.1
  Address   https://bookshelf.example.com
  Database  SQLite, on the server

Kamal connects to the server with SSH. If Docker is not there, Kamal installs it.
Before you start, point bookshelf.example.com to 192.0.2.1. Open ports 80 and 443.

The app stops for a few seconds when the new version starts.
The database has no backup. To add one, run youngblood backup setup.
```

Then deploy:

```bash
youngblood deploy
```

1. The command asks for the address of the server and the domain, and writes them to `config/deploy.yml`.
2. If the app has no accounts, it asks if everyone may read and change the data. If you answer yes, it writes that to the same
   file. If not, it stops.
3. For PostgreSQL and MySQL, it creates a password for the database.
4. It checks Docker, Kamal and Git, and asks if it may start.
5. Kamal prepares the server, builds the app and starts it. The first build takes a few minutes.

At the end, the command prints the address of the app. The questions need a terminal. In a script, fill in `config/deploy.yml`
first and use `youngblood deploy --yes`.

An app from an older version gets the files for a deploy at its first deploy. Run [`youngblood update`](updating.md) in it first.

## Make an admin on the server

An app with accounts has an [admin](admin.md) at `/admin`. This makes an admin, and prints a password once:

```bash
kamal app exec --reuse "bookshelf create-admin you@example.com"
```

If only people that you know may use the app, close the sign-up with [`BOOKSHELF_SIGN_UP: closed`](#change-the-settings). Then
create their accounts in the admin.

## Deploy a new version

Commit your changes, and run `youngblood deploy` again. It runs new migrations when the new version starts.

With SQLite, only one version at a time may write to the database file. The old version stops before the new one starts, so the
app is away for a few seconds. If the new version does not start, `youngblood deploy` starts the old one again.

With PostgreSQL and MySQL, the old version keeps running until the new one answers.

## The files

| File | What is in it |
|---|---|
| `Dockerfile` | How the app is built. The image has the program and the folder `public`, without the source code |
| `.dockerignore` | What stays out of the image, such as databases, `.env` files and the folder `config` |
| `config/deploy.yml` | The server, the domain and the app's settings |
| `.kamal/secrets` | Where the passwords come from |
| `.kamal/hooks/pre-app-boot` | Stops the old version first. Only an app with SQLite has it |

Commit all of these. The program in the container runs as a user without special rights, and keeps its data in the folder `/data`.

`youngblood update` changes the Blood version in the `Dockerfile`. If you build a [game with WebAssembly](games.md), run
`bin/build-game` and commit the result first. The deploy does not build the game.

## Change the settings

`config/deploy.yml` has the app's [settings](settings.md) below `env` and `clear`. The generated file has the most useful ones as
comments:

```yaml
env:
  clear:
    BOOKSHELF_URL: https://books.example.org
    BOOKSHELF_SIGN_UP: closed
```

To apply a change, run `youngblood deploy`. The settings do not have to be in a commit.

If you change the domain, change it in two places: `host` and `BOOKSHELF_URL`. The image does not contain `config/database.yml`.
Do not set `BOOKSHELF_ENV` on the server.

If you do not sign in to the server as `root`, remove the `#` from the lines with `ssh` and `user`.

### Send email from the server

Until you set a [mail provider](email.md#use-a-mail-provider), the app sends nothing. It writes each message to the folder `mail`
in the volume on the server, so people cannot reset their passwords. Fill in the provider's settings:

```yaml
env:
  clear:
    BOOKSHELF_URL: https://books.example.org
    BOOKSHELF_SMTP_HOST: smtp.example.com
    BOOKSHELF_SMTP_USER: apikey
    BOOKSHELF_MAIL_FROM: app@example.com
  secret:
    - BOOKSHELF_SMTP_PASSWORD
```

Then add this line to `.kamal/secrets`. It reads the password from your computer's environment:

```bash
BOOKSHELF_SMTP_PASSWORD=$(printenv BOOKSHELF_SMTP_PASSWORD)
```

### Passwords

`.kamal/secrets` is in Git. Write only commands in it that read a password, and never the password itself. The command can also
call a password manager.

The file reads `GITHUB_TOKEN` as well, or asks the GitHub command `gh` for a token. The build needs it only for packages in
private repositories. The token is not in the image.

### A server with an ARM processor

Change the processor in `config/deploy.yml`:

```yaml
builder:
  arch: arm64
```

Your own computer can have another processor. The build compiles for the server's, and does not emulate it.

## Databases on the server

**SQLite.** The database and uploaded files are in the Docker volume `bookshelf_data`, which stays when a new version starts. Use
one server only, because the file is on it.

**PostgreSQL and MySQL.** Kamal starts the database in a second container on the same server. Its records are in the volume
`bookshelf_database`, and uploaded files are in `bookshelf_data`. Only the app can connect to it.

The password is in `.kamal/database_password`, which Git ignores. Keep a copy in a safe place. You need it to deploy from another
computer, and the database keeps its first password.

**A database at a provider.** Delete the section `accessories` from `config/deploy.yml`, and put the address in `.kamal/secrets`
as `BOOKSHELF_DB`. A server on another computer has to use TLS. See [Databases](databases.md).

## Read the logs

```bash
kamal app logs
kamal app logs --follow
```

The log has what the app prints: its start, warnings, errors and failed jobs. It has no line for each visit. `kamal app details`
shows which containers run.

A proxy can ask `/up` if the app runs. The answer is `OK`. Kamal uses this before it sends people to a new version.

## Go back to an older version

List the versions that are still on the server, and choose one. A version is the full id of a Git commit:

```bash
kamal app containers
kamal rollback VERSION
```

Kamal keeps the last five versions. A rollback was not tested with a Youngblood app.

A rollback does not undo migrations. To bring back the data from before one, use
[`youngblood backup restore`](backups.md#go-back-to-an-earlier-time). The older version starts with the newer tables, and works only
if it can use them. A new optional field is usually safe. A field that was renamed or removed is not. If you are not sure, correct
the mistake and deploy again.

With SQLite, a rollback also stops the running version first. If the older one then does not start, `kamal rollback` does not
start the other one again. Run `youngblood deploy` with a version that works.

## Back up the app

For an SQLite app, [`youngblood backup setup`](backups.md) starts a backup that copies each change and the uploaded files to a
bucket. Without it, and for PostgreSQL and MySQL, nothing makes backups for you.

This section explains how to make a copy yourself. Make one before you put real data in the app, and before each deploy that has a
migration. Your server's provider may also offer copies of the whole server.

The commands in this section were tested with Docker on one computer, and not on a server with Kamal. Try a restore before you
need it.

### SQLite and uploaded files

Copy the volume while the app is stopped. A copy of a database file that is in use can be damaged. Sign in to the server as
`root`, and run:

```bash
umask 077
running=$(docker ps --quiet --filter label=service=bookshelf --filter label=role=web)
docker stop -t 30 $running
docker run --rm -v bookshelf_data:/data:ro ubuntu:24.04 tar cz -C /data . > bookshelf-$(date +%F).tar.gz
docker start $running
```

The app is away for the time that this takes. In an app whose name has an underscore, such as `kitchen_sink`, the label has a
hyphen (`service=kitchen-sink`), and the volume has the underscore (`kitchen_sink_data`).

### PostgreSQL and MySQL

These commands copy the records while the app runs. Run the one for your database on the server, after `umask 077`. For
PostgreSQL:

```bash
docker exec bookshelf-db pg_dump -U bookshelf bookshelf > bookshelf.sql
```

For MySQL:

```bash
docker exec bookshelf-db sh -c 'mysqldump -u "$MYSQL_USER" -p"$MYSQL_PASSWORD" --single-transaction --no-tablespaces "$MYSQL_DATABASE"' > bookshelf.sql
```

If the app takes uploads, copy the volume `bookshelf_data` as well, with the commands for SQLite.

### Keep and restore a backup

Copy the file to another computer, because a backup on the same server is lost together with it:

```bash
scp root@ADDRESS:bookshelf-2026-12-27.tar.gz .
```

A backup has all records in it, so protect it as well as the app. To restore an SQLite app, stop the app and unpack the file into
an empty volume. Then start the app:

```bash
docker run --rm -i -v bookshelf_data:/data ubuntu:24.04 tar xz -C /data < bookshelf-2026-12-27.tar.gz
```

Do not unpack a backup over an existing database. The remains of the old one can damage it.

## Without youngblood deploy

You can also run the program with another tool. The app needs an HTTPS proxy in front of it, on the same computer or in front of
the container. Set:

- `BOOKSHELF_URL` to the public address, such as `https://books.example.org`.
- `BOOKSHELF_BIND` to `0.0.0.0`, only if the proxy is outside the container.

The proxy must add the visitor's address to `X-Forwarded-For`. The [limits for sign-in](security.md#limits-on-attempts) use it.
Copy the folder `public` too. If the app uses SQLite, run only one copy of it. `youngblood serve` makes a program for your own
computer in `build/`.

## When a deploy fails

- "Docker does not answer": start Docker on your computer.
- "Some changes are not in Git": commit them, and deploy again.
- "cannot prepare": check that `ssh root@ADDRESS` works.
- "the new version did not start": read the output of Kamal above the message. It normally shows what the app printed. `kamal app logs`
  shows only the version that runs now.
- "cannot start the old version again": the app is offline. Start the old version yourself, as the next section shows.

### Start the old version yourself

With SQLite, `youngblood deploy` stops the old version first. If it cannot start that version again, list the versions, and go back
to the one that ran before:

```bash
kamal app containers
kamal rollback VERSION
```

`VERSION` is the end of the container's name, after `bookshelf-web-`. Do not use `kamal app start`. It starts the version of your
newest commit, which is the one that failed. See also [Go back to an older version](#go-back-to-an-older-version).

If you deployed the same commit twice, the name of the old container has `_replaced_` in it. `kamal rollback` cannot start that one.
Make sure that no version runs, because only one may write to the database file. Then start the old container:

```bash
kamal server exec 'docker start $(cat .kamal/bookshelf-stopped)'
```

In an app whose name has an underscore, the names of the container and the file have a hyphen, such as `kitchen-sink-stopped`.

## Next

- [Back up an app](backups.md): copy the database and the files to a bucket all the time.
- [Security](security.md): what is protected, and the known limits.
- [Settings](settings.md): every setting for `config/deploy.yml`.
