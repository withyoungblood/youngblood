# Testing

An app has tests from the start, and each resource that you generate adds one. This guide covers how to run them and how to
write your own.

After reading this guide, you will know:

- What the generated tests check.
- How to run all tests, or only one.
- How to write a test for a rule.
- What the tests need in an app with PostgreSQL or MySQL.

## Run the tests

In the app's folder:

```bash
blood test
```

```
ok listed=0 picked=2 executed=2 passed=2 failed=0 skipped=0 refused=0
```

`blood` is the compiler, which `youngblood` uses too. The first run compiles the library and can take a minute or more. Later
runs are faster. The app does not have to run, and the tests do not change its data.

Run `blood check` first when you change code. It finds type errors in a few seconds, and runs nothing. The native apps in
`apps/` are a workspace of their own, so run `blood check` in that folder too.

## What the generated tests check

| File | What it checks |
|---|---|
| `app_tests.blood` | Every table is in the admin, or hidden from it on purpose |
| `features/books/books_tests.blood` | The functions of the model. They are in the table below |
| `background/send_reminder_tests.blood` | Comes with a job. See [Jobs](jobs.md) |

The test of a resource depends on the app and its fields:

| Resource | What its test does |
|---|---|
| Without accounts | Adds a book, changes it and deletes it. Also checks that a change based on an old copy is refused. A second test searches the list and walks its pages |
| With accounts | Checks that nobody else can delete a book, or see it unless `ANYONE_CAN_READ` is `true`. A second test searches the list and walks its pages |
| With a reference or a file | The same first test, but stores the record with SQL and does not try to add or change one. The [example below](#test-a-resource-with-a-reference) does |

All tests run the app's [migrations](resources.md#migrations) first, so they also find a mistake in the SQL of a migration.

The generated tests do not cover the pages, the API, the tools or the native apps. Open these yourself after you change them.

## Write a test

Tests are in files whose names end in `_tests.blood`, next to the code. Add this one at the end of
`features/books/books_tests.blood`:

```blood
test "a book needs a title" {
    provide { std.sys.Clock.Test, sql.sqlite.MemoryWith(migrations: bookshelf.migrations()) } {
        let message = try { let _ = create_book(BookInput { title: "  " })?; "" } catch {
            youngblood.Refusal { message, .. } => message,
            _ => ?,
        }
        assert message == "Enter a title."
        assert list_books()?.is_empty()
    }
}
```

- `provide` gives the test an empty database in memory with the app's tables, and a clock for tests. For PostgreSQL and MySQL,
  copy the `provide` lines from a generated test instead. Each test starts with an empty database.
- `create_book` needs no prefix, because the file has the same `namespace` as the model.
- `?` after a call makes the test fail if the call fails.
- `try` and `catch` take the refusal that this test expects. `_ => ?` lets all other errors fail the test.
- `assert` fails the test if what follows is not true.

In an app with accounts, the functions also take the person who asks. Add the people first, as the generated test does:

```blood
        let _ = sql"INSERT INTO users(email, name) VALUES('a@x.org', 'Ada')".exec()?
        let ada = youngblood.User { id: 1, email: "a@x.org", name: "Ada" }
        let book = create_book(ada, BookInput { title: "Emma" })?
```

### Test a resource with a reference

Add the other record first, with its full name. This is in `features/loans/loans_tests.blood`, for a loan with `book:reference`:

```blood
test "a loan needs a book that exists" {
    provide { std.sys.Clock.Test, sql.sqlite.MemoryWith(migrations: bookshelf.migrations()) } {
        let book = bookshelf.books.create_book(bookshelf.books.BookInput { title: "Emma" })?
        let loan = create_loan(LoanInput { borrower: "Ada", book_id: .Some(book.id) })?
        assert !loan.is_returned

        let refused = try { let _ = create_loan(LoanInput { borrower: "Ada", book_id: .Some(99) })?; false } catch {
            youngblood.Refusal { .. } => true,
            _ => ?,
        }
        assert refused
    }
}
```

## Run one test

| Command | What it runs |
|---|---|
| `blood test -k "needs a title"` | The tests with this text in their name |
| `blood test features/books/books_tests.blood` | The tests in this file |
| `blood test --failed` | The tests that failed last time |
| `blood test --list` | Nothing. It lists the names |

If no test matches, the command fails and says `no matching tests`.

`blood test --help` lists the other options, and `blood guide testing` explains what else a test can do.

## Read a failure

A failed `assert` shows the file, the line and both values:

```
bookshelf.books.a book needs a title (depth 0, Direct) native
  fail cases=1: blood failure: assert failed in bookshelf:bookshelf.books.a book needs a title#42f17e23352b (features/books/books_tests.blood:27)
"Enter a title." != "Enter the title."

  rerun: blood test 'bookshelf.books.a book needs a title' --engine native
listed=0 picked=5 executed=5 passed=4 failed=1 skipped=0 refused=0
```

`returned error sql.Error` means that the database refused something, but not what. Look for these causes first:

- A migration still has the text `write the SQL here`, or its SQL has a mistake. All tests that use the database then fail.
- A query in the model names a column that the table does not have, or leaves out one that the type has.
- The app uses PostgreSQL or MySQL, and the tests cannot reach the server.

If `every table is in the admin, or hidden from it on purpose` fails, a table is missing from the [admin](admin.md). Add a
`youngblood.admin.Table` for it to a resource. To keep the table out of the admin, set `is_hidden: true` on it.

## Tests with a server

An SQLite app needs nothing for its tests. The tests of a PostgreSQL or MySQL app need a server that runs. They use the first of
these:

1. The address in `TEST_DATABASE_URL`.
2. The section `test` in `config/database.yml`.

```bash
TEST_DATABASE_URL=postgres://postgres:password@localhost:5432/postgres blood test
```

Each test makes an empty schema on PostgreSQL, or an empty database on MySQL, and drops it at the end. The user needs the right
to create these. The names start with `youngblood_test_`. The tests do not touch the records in the database that the address
names.

## Next

- [Resources](resources.md) explains the model that these tests use.
- [Doctor](doctor.md) finds problems with the tools and the database.
