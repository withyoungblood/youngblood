# Back up an app

An SQLite app on a server can copy its database and uploaded files to a bucket all the time. If you lose the server, the next deploy brings the
data back. [Litestream](https://litestream.io) copies the
database, and [rclone](https://rclone.org) copies the files. They run in the app's container.

After reading this guide, you will know:

- How to start the backup.
- What happens when a server is new or empty.
- How to go back to an earlier time.
- What the backup does not contain.

This is for SQLite apps that you put on one server with [`youngblood deploy`](deploy.md). For PostgreSQL and MySQL, see
[PostgreSQL and MySQL](deploy.md#postgresql-and-mysql).

## What was tested

The backup was tested with Litestream 0.5.21, rclone 1.76.1, an S3 server on the same computer, and a container in place of the server. The test
deployed an app, added records and an uploaded file, destroyed the server and deployed to an empty one. All of them were there. It
also went back to an earlier time, and undid that. Not tested are Amazon S3, Cloudflare R2, a real server, and the removal of deleted
files after 30 days. Try it with data that you can lose first.

## Start the backup

First create these at Amazon S3, Cloudflare R2 or another service that works like S3:

- A private bucket. The records in it are not encrypted by Youngblood, so nobody else may read it.
- An access key that can list, read, write and delete in that bucket, and nowhere else.

Then run this in the app's folder:

```bash
youngblood backup setup
```

The command asks for the bucket, the address of the service, the region and the key. For Amazon S3, leave the address empty. It
tries the bucket before it changes a file. To start the backup, commit the changes and deploy:

```bash
git add --all . && git commit -m "Back up the app"
youngblood deploy
```

The plan of the deploy now has a line with the place of the backup:

```
  Backup    my-backups/bookshelf
```

Run the command again to use another bucket or a new key. Also run it again if you set up the backup before it copied uploaded files.

## What it changes

| File | What is new |
|---|---|
| `config/deploy.yml` | The bucket, the folder in it, the region and the address of the service. The names start with `BOOKSHELF_BACKUP_` |
| `Dockerfile` | Litestream, rclone and their settings. Litestream starts the app through the script `with-files` |
| `.kamal/secrets` | Two lines that read the key |
| `.kamal/backup_keys` | The key. Git ignores this file |

Keep a copy of `.kamal/backup_keys` in a safe place. You need it to deploy from another computer. To read the key from a password
manager, change the two lines in `.kamal/secrets`, and delete the file.

## How the copies work

- Each change reaches the bucket after about one second. If the server is lost, you lose the changes of about the last second.
- Uploaded files reach it within about one minute. If the server is lost, a new file can be missing while its record is there.
- When the app stops, for example for a deploy, the last changes and files are copied first. A large file that needs more than 8
  seconds then waits until the app runs again.
- When the app deletes a file, the bucket keeps it for 30 more days in the folder `files-deleted`.
- If the bucket does not answer, the app keeps working. The changes are copied later.
- The bucket keeps 30 days of changes. To change this, edit `retention` in the `Dockerfile`.

Your own computer makes no backup. `youngblood serve` works as before.

## Check the backup

[`youngblood doctor`](doctor.md) asks the app on the server if its last change is in the bucket:

```
Deploy
  ok: The backup goes to my-backups/bookshelf
  ok: All changes are in the backup. The last one is from 2026-12-27 14:29:12 UTC
```

This is about the database only. The log of the app says if uploaded files could not be copied. The doctor returns 1 if changes wait, or if the server cannot read the bucket. So you can also run it every day in a script. A check does not
replace a test: go back to an earlier time once, before you need it.

## A new or empty server

If the server has no data, the app gets the database and the uploaded files from the backup before it starts. To move to another server, or to replace a lost
one, change the address in `config/deploy.yml` and run `youngblood deploy`. For a large database or many files, this can take some minutes. The
deploy waits up to 15 minutes. If the files need longer, deploy again. It goes on where it stopped.

If the backup cannot be read, the app does not start with an empty database. The deploy stops and says why. Correct the problem,
and deploy again. The app starts with an empty database only if its folder in the bucket has no backup.

**Stop the old server first.** Only one server at a time may write to a folder in the bucket. Two of them can ruin the backup. For
the same reason, each app needs its own folder. A second copy of the app, for example for tests, is also another app here.

## Go back to an earlier time

Use this when someone deleted records by mistake, or when a migration damaged the data. Look first. `--dry-run` changes nothing:

```bash
youngblood backup restore --at "2026-12-27 14:30" --dry-run
```

```
Restore the database of bookshelf from my-backups/bookshelf:
  From the backup  last change at 2026-12-27 14:29:12 UTC
  On the server    last change at 2026-12-27 15:02:40 UTC. This one is replaced, and stays there as a file.
```

The time is in UTC. Without `--at`, the command uses the newest copy. Run it without `--dry-run` to replace the database. It asks
first, and then does this:

1. It stops the app. Litestream copies the last changes.
2. It gets the copy and checks it. If that fails, the app starts again with the database that it had.
3. It moves the database from before to a file in the volume, and puts the copy in its place.
4. It starts the app. If the app stops again, you see the end of its log. The copy can be older than a migration. Then the app runs
   the migration again.

At the end, the command prints the `--at` that undoes this. The backup also keeps what you replaced. The file from before contains
all records, so delete it when you no longer need it.

Files that the app deleted in the last 30 days come back when a record in the copy needs them. Files from after that time are deleted
when the app starts, because no record needs them. The bucket keeps them for 30 days, so undoing the restore brings them back.

## What is not in the backup

- **Files that you keep somewhere else.** This is only about the app's own folder for [uploaded files](files.md).
- **The settings.** They are in Git. The files with keys and passwords in `.kamal` are not, so keep a copy of them.

## Add it by hand

If you changed the `Dockerfile` or `config/deploy.yml`, the command can say that it cannot add the backup. Create a new app with
`youngblood new`, run `youngblood backup setup` in it, and look at `git diff`. Copy these changes to your app, with the name of your
app in place of the new one's.

## Next

- [Deploy](deploy.md) explains the other settings for the server.
- [Security](security.md) says who can read the data.
