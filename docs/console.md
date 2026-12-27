# Console

The console shows the app's records and changes them, without a web page. It is for the person who runs the app, and for scripts
and coding agents.

After reading this guide, you will know:

- How to find, add, change and delete records.
- How to get answers as JSON in a script.
- How to try changes without keeping them.
- Which rules the console follows, and which it skips.

## Open the console

In the app's folder:

```bash
youngblood console
```

The command builds the app first. The app can run at the same time, and it needs a database. If there is none, or if there are
new migrations, start the app once with `youngblood serve`.

At the prompt, write the name of a table:

```
The bookshelf console. Type help for examples, or exit to stop.
bookshelf> books
id  title         author        created_at           updated_at
──  ────────────  ────────────  ───────────────────  ───────────────────
2   Emma          Jane Austen   2026-12-27 14:08:11  2026-12-27 14:08:11
1   Middlemarch   George Eliot  2026-12-27 14:08:11  2026-12-27 14:08:11

2 records
```

Tab completes names, and the up arrow brings back earlier lines. `help` shows examples. `exit` or Ctrl-D stops the console.

The console uses the same [database settings](databases.md#what-comes-first) as the app. For example,
`BOOKSHELF_ENV=production youngblood console` opens the database of the section `production`.

## Find records

| Line | Answer |
|---|---|
| `tables` | All tables, with the number of records |
| `books` | The newest 50 books |
| `books.columns` | The columns, with their types |
| `books.find(3)` | The book with the id 3 |
| `books.first`, `books.last` | The first or last book, by id |
| `books.where(author: "George Eliot")` | The books with this author |
| `books.where(author: "George Eliot").count` | How many there are |
| `books.where(title ~ "mid").order(title).limit(5)` | Up to 5 books with "mid" in the title, in the order of the title |

You can put several tests in `where`, with commas between them. All of them must be true. The operators are `:` or `=`, `!=`,
`<`, `<=`, `>`, `>=`, and `~` for "contains". `~` ignores capital letters.

For the opposite order, write `order(title: desc)`. To skip records, add `offset(10)`.

### Values

- Put text in quotes: `"Emma"` or `'Emma'`.
- A number is whole, as in `12`.
- A flag is `true` or `false`.
- A time is text in UTC, such as `"2026-12-26"` or `"2026-12-26T10:00"`, or a number of seconds since 1970.
- An empty value is `null`. An empty text field is `""` instead, so use `books.where(author: "")` to find books without an
  author.

## Change records

```
books.create(title: "Persuasion", author: "Jane Austen")
books.update(3, title: "Emma")
books.delete(3)
```

`create` and `update` show the record as it is now:

```
id          4
title       Persuasion
author      Jane Austen
created_at  2026-12-27 14:14:01
updated_at  2026-12-27 14:14:01
```

If the resource was generated in an app with [accounts](accounts.md), a new record also needs its owner, as in `owner_id: 1`.

`delete` does not ask first. It also deletes the [records that require this one](resources.md#what-deleting-does).

## Use SQL

The console also takes a statement in SQL:

```
bookshelf> SELECT author, count(*) FROM books GROUP BY author
author        count(*)
────────────  ────────
George Eliot  1
Jane Austen   1

2 records
```

`SELECT`, `WITH`, `VALUES`, `INSERT`, `UPDATE`, `DELETE` and `REPLACE` can run, one statement at a time. The console shows up to
1,000 rows. To change a table, write a [migration](resources.md#migrations).

On PostgreSQL and MySQL, a statement cannot contain comments, square brackets or a backslash, and cannot use a table that has
hidden columns. Such a table works without SQL, as in `users`.

## Use it in a script

Give one line to run it without a prompt. Put single quotes around it. `--json` gives the answer as JSON:

```bash
youngblood console 'books.where(author: "George Eliot")' --json
```

```json
[{"id":3,"title":"Silas Marner","author":"George Eliot","created_at":1798380491,"updated_at":1798380491}]
```

A list is an array, one record is an object, and a count is a number. Times are in seconds since 1970. Only the answer goes to
standard output. If the line fails, the message goes to standard error and the exit status is 1.

A list has up to 50 records here too. If there are more, a note on standard error says so. Add a higher `limit` to get them.

For several steps, put each on its own line in a file. Lines that start with `#` are comments:

```bash
youngblood console < steps.txt
```

The console stops at the first line that fails. The changes from the lines before it stay.

## Try changes without keeping them

```bash
youngblood console --sandbox
```

This undoes every change when the console closes. You see your own changes until then.

With SQLite, close the sandbox soon if the app is running. After your first change, the app cannot save anything until you close
the console. Each attempt fails after about 5 seconds.

## Rules for changes

- The console reaches all records, whoever owns them. Everyone who can open the app's database can use it.
- It never shows passwords, tokens or hidden columns, as in the [admin](admin.md).
- `create`, `update` and `delete` follow the admin's checks, such as the lengths in `resource.blood` and `admin_clean` in
  `app.blood`. They are in the admin's log, without a name.
- They skip the checks in the resource's own code, such as `check` in `books.blood`.
- Changes in SQL follow none of these checks, and are not in the log. The rules of the database itself, such as `NOT NULL`,
  always apply.
- To add an admin, use `youngblood create-admin`. The console does not change admins.
- The console has a small language of its own. It does not run Blood code, so you cannot call the app's functions as you can in
  the Rails console.

## Next

- [Admin](admin.md) has the same records in the browser.
- [Resources](resources.md) explains the tables that the console shows.
