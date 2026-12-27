# Admin

Each app has an admin site at `/admin`. There you can find, add, change and delete the records of all people. It works without
code of your own, and has its own login.

After reading this guide, you will know:

- How to create an admin and sign in.
- What an admin can do, and what the admin never shows.
- How to read the log of changes.
- How to check what an admin types, and how to change what the admin shows.

## Create an admin

In the app's folder, run:

```bash
youngblood create-admin you@example.com
```

It builds the app if necessary, and then prints a password:

```
Sign in at /admin with this password. You cannot see it again.
0d87b19b989ece493415170c93d627
```

Start the app with `youngblood serve`, open http://localhost:12080/admin, and sign in.

If you lose the password, run the same command again. It makes a new password, signs the admin out everywhere, and unlocks the
login. The command needs access to the database, so people who can only open the website cannot use it. For an app on a server,
see [Deploy](deploy.md).

Admins and people with [accounts](accounts.md) are separate. An admin cannot sign in to the app itself, and a person cannot sign
in to the admin. An app without accounts has an admin too. The sign-in of an admin lasts 12 hours.

## Find and change records

The first page lists the tables, how many records each one has, and the ten latest changes. Choose a table to see its records.

- A list has the newest records first, 50 on each page.
- Search looks in all text columns.
- A field for another record, such as the book of a loan, is a list to choose from. Above 500 records, you type the id instead.
- Times are in UTC.

Before you delete a record, the admin shows which records go with it. If a record that must stay needs it, the admin refuses, and
lists what to change first.

If somebody else changed the same field while you had the form open, the admin does not save at once. It says which field changed.
Save again to replace the other change.

## What is in the admin

Each resource that you generate is in the admin. Youngblood adds these tables:

| Table | What you can do there |
|---|---|
| Users | Add, change and delete people. Set a new password, or [turn an account off](accounts.md#turn-off-an-account) |
| Access tokens | See who has them and when they were last used. Delete one to stop it |
| Files | See the name, type, size and owner of each [upload](files.md), and delete it. You cannot open the content |
| Background jobs | See [jobs](jobs.md) that wait, run or failed. A failed job has the button Run again |
| Admins | Add an admin, or turn one off. You cannot delete an admin or turn yourself off |
| Log | See who changed what |
| Sign-in failures | See the counts of wrong passwords, and delete one to unlock an account |

An app without accounts does not show Users, Access tokens and Files.

The admin never shows a column whose name contains `password`, `secret`, `token` or `hash`. This applies to your own tables too.

## The log

Each change in the admin adds a line to the log, with the time, the admin, the record and the names of the changed fields. The log
does not hold the old or new values. Nobody can change or delete its lines in the admin.

The first page shows the latest lines as sentences:

```
you@example.com edited the book “Silas Marner” (title)
Someone at the server's command line created the admin “you@example.com”
```

The second line comes from `youngblood create-admin`. Changes in the [console](console.md) with `create`, `update` and `delete`
appear in the same way. The log does not have changes from the app's own pages, the API, assistants, or SQL.

## Unlock an account

After too many [wrong passwords](accounts.md#limits-on-attempts), a person has to wait for up to 15 minutes. To let them try again
now:

1. Open Sign-in failures and search for the email address.
2. Delete each line with that address.

If you still find no line that explains the limit, it is for a network address. That line has no email address. Its column Client
has the network address.

## Check what an admin types

The admin checks required fields, lengths and types. It does not run the checks in a resource's own code, such as `check` in
`books.blood`.

To add a check, change `admin_clean` in `app.blood`. It gets each text that an admin types, and returns the text to store:

```blood
    fn admin_clean(table: str, column: str, value: str) -> str fails { youngblood.Refusal } {
        let text = value.trim()
        if table == "books" && column == "title" && text.ends_with(".") {
            fail youngblood.invalid("A title does not end with a full stop.")
        }
        text
    }
```

An admin who saves such a title sees the message above the form, and nothing is saved. In a new app, `admin_clean` only removes
spaces at the start and the end. The console uses it too.

`admin_clean` gets text columns only, not numbers, times or choices. For a rule that must always hold, add a constraint to the
table in [a migration](resources.md).

## Change what the admin shows

A resource describes its table in `resource.blood`. The admin reads the columns from the database, so a new column appears by
itself.

```blood
        admin: [youngblood.admin.Table {
            table: "books", singular: "book", plural: "books", title: "title",
            fields: [
                youngblood.admin.Field { column: "title", max_chars: MAX_CHARS },
                youngblood.admin.Field { column: "author", max_chars: MAX_CHARS },
            ],
        }],
```

| Setting | What it does |
|---|---|
| `title` | The column that names a record |
| `can_create`, `can_edit`, `can_delete` | Set one to `false` to forbid it |
| `is_hidden: true` | Keeps the table out of the admin |
| `fields` | The columns that need more than the default |

In a `Field`, `max_chars` sets the longest text. `input` changes how the column looks:

- `.LongText` gives several lines.
- `.Choice { options: ["new", "used"] }` gives a list to choose from.
- `.ReadOnly` shows the value, but nobody can change it.
- `.Hidden` leaves the column out.

A new table that you make by hand needs a `Table` too. A test in `app_tests.blood` fails until it has one, or until it has
`is_hidden: true`.

## Next

- [Accounts](accounts.md) explains the people in the table Users.
- [Console](console.md) shows and changes the same records in the terminal.
- [Background jobs](jobs.md) explains the jobs in the admin.
