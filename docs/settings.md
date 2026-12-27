# Settings

An app reads its settings from environment variables when it starts. This page lists all of them.

The names start with the name of your app in capital letters. In `bookshelf` they start with `BOOKSHELF_`, and in `kitchen_sink`
with `KITCHEN_SINK_`. Put them in front of the command:

```bash
BOOKSHELF_PORT=3000 youngblood serve
```

On a server, put them in [`config/deploy.yml`](deploy.md#change-the-settings). The app does not read a file named `.env`.

If a value is not valid, the app does not start and says why:

```
error: BOOKSHELF_BIND lets other computers connect, but BOOKSHELF_URL is not set. Set BOOKSHELF_URL to the https address of the app.
```

## Address

| Variable | Default | Example | Meaning |
|---|---|---|---|
| `BOOKSHELF_PORT` | `12080` | `3000` | The port. The scripts `apps/ios/run` and `apps/android/run` read it too |
| `BOOKSHELF_BIND` | `127.0.0.1` | `0.0.0.0` | The IPv4 address to listen on. With another address than the default, the app needs `BOOKSHELF_URL` |
| `BOOKSHELF_URL` | none | `https://books.example.org` | The public address, if an HTTPS proxy is in front. Write it without a path, a slash at the end or capital letters |

`BOOKSHELF_URL` does more than name the address. The app then trusts the proxy's `X-Forwarded-For`, limits its cookies to HTTPS,
and tells browsers to use only HTTPS. See [Security](security.md).

## Who can use it

| Variable | Default | Example | Meaning |
|---|---|---|---|
| `BOOKSHELF_SIGN_UP` | `open` | `closed` | `closed` stops visitors from creating accounts. An admin can still create them |
| `BOOKSHELF_ACCESS` | `accounts` | `everyone` | `everyone` lets an app without accounts have a public address. Everyone who reaches it can then change all data |
| `BOOKSHELF_API_ORIGINS` | none | `https://game.example,http://localhost:5173` | Other websites whose pages may use the [JSON API](api.md). Only `localhost` and `127.0.0.1` can use `http://` |

## Data and files

| Variable | Default | Example | Meaning |
|---|---|---|---|
| `BOOKSHELF_ENV` | `development` | `production` | The section of `config/database.yml` to use |
| `BOOKSHELF_DB` | from `config/database.yml` | `/data/bookshelf.db` | The database file. For PostgreSQL and MySQL, an address such as `postgres://user:password@host:5432/bookshelf` |
| `DATABASE_URL` | none | `postgres://user:password@host/bookshelf` | The same address, under the name that many hosts use. An app with SQLite ignores it |
| `BOOKSHELF_FILES` | `bookshelf.db-files` | `/data/files` | The folder for [uploaded files](files.md) |
| `BOOKSHELF_PUBLIC` | `public` | `/app/public` | The folder for the app's own static files |

On a server, `BOOKSHELF_BACKUP_BUCKET`, `BOOKSHELF_BACKUP_PATH`, `BOOKSHELF_BACKUP_REGION` and `BOOKSHELF_BACKUP_ENDPOINT` say where the
[backup](backups.md) goes. `youngblood backup setup` writes them. The app itself does not read them.

The app uses the first of these that it finds: `BOOKSHELF_DB`, `DATABASE_URL`, and then `config/database.yml`. With SQLite, the
folder for uploads has the name of the database file with `-files` after it. With PostgreSQL and MySQL, it is `bookshelf-files`.

`config/database.yml` can read variables with names of your own. A new app with PostgreSQL or MySQL uses
`$BOOKSHELF_DATABASE_PASSWORD` for the production password. If PostgreSQL has no `username` there, the app uses `USER`, your name
on this computer. See [Databases](databases.md).

## Email

| Variable | Default | Example | Meaning |
|---|---|---|---|
| `BOOKSHELF_SMTP_HOST` | none | `smtp.example.com` | The mail server of a provider. The connection is always encrypted |
| `BOOKSHELF_SMTP_PORT` | `587` with a host | `465` | The port of the mail server. Without a host, it is the port of a mail server on this computer |
| `BOOKSHELF_SMTP_USER` | none | `books` | The user name at the provider. It needs the password too |
| `BOOKSHELF_SMTP_PASSWORD` | none | | The password at the provider |
| `BOOKSHELF_MAIL_FROM` | `app@localhost` | `books@example.com` | The sender's address. Required if there is a host or a port |

Without a host and a port, the app writes messages to the folder `mail`. See [Email](email.md).

## Commands, tests and native apps

| Variable | Default | Example | Meaning |
|---|---|---|---|
| `BOOKSHELF_TOKEN` | none | `bookshelf_3f9a...` | The access token for `bookshelf mcp`, which serves an [AI assistant](mcp.md) on this computer. An app without accounts needs none |
| `TEST_DATABASE_URL` | section `test` of `config/database.yml` | `postgres://localhost/postgres` | The server that `blood test` uses, for PostgreSQL and MySQL |
| `BOOKSHELF_SERVER` | `SERVER` in `apps/desktop/main.blood` | `https://books.example.org` | The server that the [Mac app](mac.md) uses, if you start it from a terminal |
| `ANDROID_HOME` | none | `~/Android/Sdk` | The folder of the Android SDK. `apps/android/run` needs it |

The iPhone and Android apps have the server's address in their build settings. See [iPhone](iphone.md) and [Android](android.md).

## The youngblood command

| Variable | Default | Example | Meaning |
|---|---|---|---|
| `YOUNGBLOOD_HOME` | `~/.youngblood` | `/opt/youngblood` | The folder where `install.sh` puts the command |
| `NO_COLOR` | none | `1` | Shows the output without color |
| `GITHUB_TOKEN` | from `gh auth token` | | Lets [`youngblood deploy`](deploy.md#passwords) download packages from private repositories. `.kamal/secrets` reads it |

## Settings that are not variables

Some settings are in the code, because they are the same everywhere:

| Setting | File |
|---|---|
| The app's name and description, and `max_file_bytes`, the largest upload | `info` in `app.blood` |
| Repeating [jobs](jobs.md#repeat-a-job), and their number of attempts | `jobs` in `app.blood` |
| The database for development and production | `config/database.yml` |
| The server, the domain and the processor | `config/deploy.yml` |
