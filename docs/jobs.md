# Background jobs

A job is work that runs after the request that asked for it, or on a schedule. The page does not wait for it.

After reading this guide, you will know:

- How to add a job and start it when someone saves a record.
- How to run a job at regular times.
- What occurs when a job fails.
- How to test a job.

The examples use the app `bookshelf` from [Getting started](getting-started.md), with a resource `book`. The jobs send email to a
librarian. In development, the app writes each [email](email.md) to a file, so you can try them without a mail server.

## Add a job

```bash
youngblood generate job announce_book
```

```
  create  background/announce_book.blood
  create  background/announce_book_tests.blood
  create  .features/announce_book.yaml
  add     app.blood: youngblood.jobs.Job { name: "announce_book" },
  add     app.blood: "announce_book" => bookshelf.background.announce_book(...)?,
```

The first line in `app.blood` tells the app that the job exists. The second line starts your function when the job runs.

Write the work in `background/announce_book.blood`. Replace the contents of the file with this:

```blood
namespace bookshelf.background

@derive(std.Json)
pub struct AnnounceBook { pub id: i64 }

/// Tells the librarian about a new book.
pub fn announce_book(args: AnnounceBook) needs { sql.Db } fails { youngblood.Refusal, sql.Error } {
    // Someone may have deleted the book by now. Then there is nothing to do.
    let title = sql"SELECT title FROM books WHERE id = ${args.id}".scalar_opt<str>()? ?? return
    youngblood.mail.send(youngblood.mail.Email { to: "librarian@example.com", subject: "New book", text: "$title is in the library." })?
}
```

`AnnounceBook` holds what the job needs to know. Put the id of a record in it, and not the record itself. The record can change
before the job runs.

In an app with [accounts](accounts.md), the generated job gets a `user_id` instead of an `id`. It looks up the person first,
because the account can be gone when the job runs.

## Queue a job from a resource

`youngblood.jobs.enqueue` puts a job in the queue. You can call it anywhere in the app that has the database.

To announce each new book, change the end of `create_book` in `features/books/books.blood`. Keep the record in `made`, queue the
job, and return the record:

```blood
    let book = check(input)?
    let made = sql"""
        INSERT INTO books(title, author)
        VALUES(${book.title}, ${book.author})
        RETURNING id, updated_at, title, author
        """.returning_one<Book>()?
    youngblood.jobs.enqueue("announce_book", bookshelf.background.AnnounceBook { id: made.id })?
    made
```

The pages, the JSON API and the assistant tools all call `create_book`. The job therefore runs for a book from any of them. The
[admin](admin.md) and the [console](console.md) write to the database without this function, so they do not queue the job.

Start the app with `youngblood serve`, and add a book. The server prints:

```
mail for librarian@example.com was written to mail/20261227-140831-1.txt, and not sent
```

The server runs the queue itself, so there is nothing else to start. It looks for new jobs every second, and runs one job at a
time.

To run a job later, use `youngblood.jobs.enqueue_in`. This waits for at least one hour:

```blood
youngblood.jobs.enqueue_in(3_600, "announce_book", bookshelf.background.AnnounceBook { id: made.id })?
```

The queue is in the app's database. It is still there after the app stops and starts again. If you queue a job in a transaction,
it runs only if the transaction is committed.

## Repeat a job

This job sends the number of books once a day:

```bash
youngblood generate job report_books
```

Replace the contents of `background/report_books.blood`:

```blood
namespace bookshelf.background

/// It runs by itself, so it has no arguments.
@derive(std.Json)
pub struct ReportBooks {}

/// Sends the librarian the number of books.
pub fn report_books(_args: ReportBooks) needs { sql.Db } fails { youngblood.Refusal, sql.Error } {
    let count = sql"SELECT count(*) FROM books".scalar<i64>()?
    youngblood.mail.send(youngblood.mail.Email { to: "librarian@example.com", subject: "Books today", text: "The library has $count books." })?
}
```

A job that repeats gets no arguments, so its type must have no required fields. Then add `every_seconds` to its line in
`app.blood`:

```blood
youngblood.jobs.Job { name: "report_books", every_seconds: 86_400 },
```

To see it work, use `every_seconds: 10` for a moment.

The times are multiples of `every_seconds` in UTC. With `3_600`, a job runs every hour on the hour. With `86_400`, it runs at
midnight UTC. You cannot choose another time of day.

- A new schedule starts at its next time, and not immediately.
- If the app was off at one or more of the times, the job runs once when the app starts.
- If the previous run is not finished, or waits for another try, the app skips the new run.

## When a job fails

The server prints the reason and tries the job again. A job gets up to five attempts. The waits between them are 30 seconds, 2
minutes, 8 minutes and 32 minutes. To change the number of attempts, add `max_attempts` to the job's line in `app.blood`.

After the last attempt, the job is marked as `failed`. Find it at `/admin`, below "Background jobs", and select "Run again" to
give it all its attempts again. The admin shows the reason, but hides the job's arguments, because they can be private. A job that
succeeds is deleted from the queue.

If the app cannot read the arguments, or has no job with that name, the job fails immediately. Another attempt would give the same
result.

## Write jobs that can run twice

A job can run more than once, because the app can stop after the work is done and before it records that. Write the job so that a
second run does no harm. In this guide, the librarian gets the same email twice, which is harmless. A job that adds a record must
first check that the record is not there.

If two servers use the same database, keep each job shorter than five minutes. After that time, the other server takes the job as
lost, and starts it too.

When you stop the server with Ctrl-C, it first finishes the job that runs.

## Test a job

`youngblood.jobs.run_due()` runs all jobs that are due, and returns their number. The generated test queues the job with an id
that does not exist. Replace the test in `background/announce_book_tests.blood` with one that adds a book:

```blood
namespace bookshelf.background

test "a new book is announced" {
    provide { std.sys.Clock.Test, std.sys.Stdio.Null, std.sys.Random.Live, std.sys.MemFs, youngblood.mail.ToFolder("mail"), sql.sqlite.MemoryWith(migrations: bookshelf.migrations()), bookshelf.Bookshelf } {
        let _ = bookshelf.books.create_book(bookshelf.books.BookInput { title: "Middlemarch" })?
        assert youngblood.jobs.run_due()? == 2 // the job, and the email that it sends
        let sent = std.sys.Fs.list("mail")?
        assert sent.len() == 1
        assert std.sys.Fs.read_text("mail/${sent[0].name}")?.contains("Middlemarch is in the library.")
    }
}
```

For a job that repeats, move the test's clock forward. The first `run_due` only records when the next run is:

```blood
        assert youngblood.jobs.run_due()? == 0
        std.sys.Clock.Test.advance(std.time.seconds(86_400))
        assert youngblood.jobs.run_due()? == 2
```

The generated test of `report_books` queues the job with an `id`, which its type no longer has. Replace the lines inside its
`provide` block with the three lines above. Then run `blood test`.

The [kitchen sink](../examples/kitchen_sink/background) has one more example of each kind, in an app with accounts.

## Next

- [Email](email.md): send the messages for real.
- [Testing](testing.md): the other tests in an app.
