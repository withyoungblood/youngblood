# Databases

An app keeps its records in SQLite, PostgreSQL or MySQL. This guide covers how to choose one, how to set its address, and how to
connect to a server on another computer.

After reading this guide, you will know:

- How to create an app for each database.
- What `config/database.yml` contains, and what comes before it.
- When the connection uses TLS.
- How MySQL differs from the others.

## Choose a database

A new app uses SQLite. It keeps its records in one file, `bookshelf.db`, and creates the file by itself. You install nothing.

To use a database server, say so when you create the app:

```bash
youngblood new bookshelf --database=postgresql   # -d postgresql works too
youngblood new bookshelf --database=mysql
```

Choose before you start. An app has the SQL and the driver of its own database only, and no command moves an app to another one.

## Start with PostgreSQL

Create a database with the app's name, on a PostgreSQL server that runs on your computer:

```bash
createdb bookshelf
cd bookshelf
youngblood serve
```

```
Ran 6 migration(s) on postgres://localhost:5432/bookshelf.
Bookshelf is running at http://localhost:12080
```

The app connects as the user with your name on this computer, without a password. If your server needs another user or a
password, change [`config/database.yml`](#configdatabaseyml).

If the database does not exist, the app says so:

```
error: there is no database called bookshelf at localhost:5432. Create it with createdb bookshelf
```

Youngblood has been tried with PostgreSQL 16.

## Start with MySQL

Create the database on a MySQL server that runs on your computer. Add `-p` if `root` has a password:

```bash
mysqladmin -u root create bookshelf
cd bookshelf
youngblood serve
```

The app connects as `root` at `127.0.0.1:3306`, without a password. It needs MySQL 8.0.19 or later, and has been tried with
8.0.46. MariaDB is not supported. Read [how MySQL differs](#differences-in-mysql) before you choose it.

## config/database.yml

The file has a section for each place where the app runs. An SQLite app has only the names of its files:

```yaml
development:
  database: bookshelf.db

production:
  database: bookshelf_production.db
```

A PostgreSQL app has this. For MySQL, the port is 3306, and the user is `root`.

```yaml
development:
  host: localhost
  port: 5432
  database: bookshelf
  username: # empty means your user name on this computer
  password:

test:
  host: localhost
  port: 5432
  database: postgres
  username: # empty means your user name on this computer
  password:

production:
  host: localhost
  port: 5432
  database: bookshelf_production
  username: bookshelf
  password: $BOOKSHELF_DATABASE_PASSWORD
```

The app uses `development`. To use another section, name it in `BOOKSHELF_ENV`:

```bash
BOOKSHELF_ENV=production youngblood serve
```

You can add sections of your own, such as `staging`. The names of the variables start with your app's name.

### Passwords

The file is in Git, so keep passwords out of it. A value that starts with `$` is read from the environment variable with that
name:

```yaml
  password: $BOOKSHELF_DATABASE_PASSWORD
```

```bash
BOOKSHELF_DATABASE_PASSWORD=... youngblood serve
```

If the variable is not set, the app stops and names it. Only a whole value can be a variable, so `prefix-$NAME` does not work.

### The whole address in one line

A section for a server can have `url` instead of the separate lines:

```yaml
production:
  url: $BOOKSHELF_PRODUCTION_URL
```

An address looks like `postgres://user:password@host:5432/bookshelf` or `mysql://user:password@host:3306/bookshelf`. In an
address, special characters in a password need percent-encoding, such as `%40` for `@`. The separate `password` line takes them
as they are.

### What the file can contain

The app reads a small part of YAML: sections, `name: value` lines, comments and quotes. It refuses anything else and says which
line is wrong:

```
error: config/database.yml, line 2: the line is not a setting. Write name: value, with a space after the colon.
```

## What comes first

The app takes the first of these that is set:

1. `BOOKSHELF_DB`: a file name for SQLite, and an address for a server.
2. `DATABASE_URL`, for PostgreSQL and MySQL only. Many hosts set this variable.
3. The section of `config/database.yml` that `BOOKSHELF_ENV` names, or `development`.
4. If the app has no such file, a database with the app's name on this computer.

`BOOKSHELF_DB` is practical for one start with other data:

```bash
BOOKSHELF_DB=trial.db youngblood serve
```

`blood test` does not use these. An SQLite app gives each test an empty database in memory. For a server, see
[Testing](testing.md#tests-with-a-server).

To check the settings, run [`youngblood doctor`](doctor.md) in the app's folder. It says which database the app uses and whether
the server answers:

```
Database
  ok: PostgreSQL, with the database bookshelf at localhost:5432
```

## TLS

| The server is on | What the app does |
|---|---|
| This computer: `localhost`, or an address that starts with `127.` | Connects without TLS |
| Another computer | Requires TLS 1.3 and a certificate for the server's name that this computer trusts |

The app checks the certificate against the system's own list of authorities. If TLS does not work, the app stops. It never
continues without encryption by itself.

Some servers have no TLS, such as a database in another Docker container or on a private network. If you trust that network,
turn TLS off:

| Database | In a section | At the end of an address |
|---|---|---|
| PostgreSQL | `options: sslmode=disable` | `?sslmode=disable` |
| MySQL | `options: ssl-mode=DISABLED` | `?ssl-mode=DISABLED` |

Everything between the app and the database is then unencrypted, including the records.

If an address for PostgreSQL has `channel_binding`, as Neon's do, remove that part. Otherwise the app says that the address is
not valid.

These parts have been tried: a PostgreSQL server with a certificate that the computer does not trust, which the app refuses, and
`sslmode=disable`. The MySQL package has been tried by hand with TLS. A PostgreSQL connection with a trusted certificate and
hosted databases, such as Neon, have not been tried.

## Where the data is

The files of an SQLite app are in the app's folder. Git ignores them:

| File | What it is |
|---|---|
| `bookshelf.db` | The records |
| `bookshelf.db-wal`, `bookshelf.db-shm` | Recent changes, which SQLite has not yet moved to the main file |
| `bookshelf.db-files` | The folder with [uploaded files](files.md) |

An app for a server keeps uploaded files in the folder `bookshelf-files`.

On a server, [`youngblood backup setup`](backups.md) starts a backup of an SQLite database. On your own computer, Youngblood makes no
backups. Before you copy the files of an SQLite app, stop the app, so that the copy is complete. Copy the
uploaded files together with the database.

To look at the records, use the [console](console.md). To change the tables, write a [migration](resources.md#migrations) in the
SQL of the app's database.

## Differences in MySQL

- When a record is deleted together with the one it requires, other people see it disappear only when they reload the page.
- A migration that fails halfway keeps its first half. Put only one change in each migration.
- Live updates use triggers. The app's user needs the `TRIGGER` privilege. If the server has binary logging, it also needs
  `log_bin_trust_function_creators=1`, or a user with administrator rights. Without them, the app works, but open pages do not
  update by themselves. The app warns about this when it starts.

## Next

- [Resources](resources.md) explains fields and migrations.
- [Deploy](deploy.md) explains how to run the database on a server.
- [Settings](settings.md) lists all environment variables.
