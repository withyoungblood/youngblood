# Getting started

In this guide you make a small app for the books on your shelf and the people who borrow them. You start with an empty folder
and end with pages, a JSON API, accounts and tests.

After reading this guide, you will know:

- How to install Youngblood and create an app.
- What a generator writes, and where that code is.
- How to change the generated code, the data and the tests.
- How to let one resource point at another one.
- How to add accounts.

You need to know how to use a terminal and what a web form is. You do not need to know [Blood](https://blood-lang.org), the
language of the app. If you want to learn it on the way, run `blood guide`.

## Install Youngblood

You need Git, Clang 16 or later, and one of these computers:

- A Mac with Apple silicon. `xcode-select --install` installs Clang and Git.
- Linux on x86-64 or ARM. On Debian and Ubuntu, `sudo apt install git clang curl` installs what you need.

Then install the `youngblood` command. This fetches the [latest release](https://github.com/withyoungblood/youngblood/releases/latest):

```bash
curl -fsSL https://github.com/withyoungblood/youngblood/releases/latest/download/install.sh | sh
```

This also installs Blood, if that is missing. If your terminal cannot find `youngblood` yet, the installer prints a command that
adds `~/.youngblood/bin` and `~/.blood/bin` to `PATH`. Run it, and start a new terminal.

Check that it works:

```bash
youngblood version
```

You should see the Youngblood version, then `channel    release`, then Blood. To build the command from source:

```bash
git clone https://github.com/withyoungblood/youngblood.git
youngblood/install.sh
```

If something does not work, run `youngblood doctor`. It shows [what is wrong and how to correct it](doctor.md).

## Create the app

```bash
youngblood new bookshelf
cd bookshelf
```

The command lists each file that it creates, and downloads the packages of the app. It ends with the next steps:

```
Created bookshelf. Next:

  cd bookshelf
  youngblood generate scaffold book title:text author:text:optional
  youngblood serve
```

The app has its own folder and Git repository. These are the parts that you use in this guide:

| Path | What is in it |
|---|---|
| `app.blood` | What the app is made of: its resources, jobs and migrations. The generators add lines here |
| `features/` | A folder for each resource. The first generator creates it |
| `config/database.yml` | Where the app keeps its records. The default is a SQLite file |
| `public/` | Pictures and other files that everyone can read |
| `apps/` | The iPhone, Mac and Android apps |
| `package.blood` | The packages that the app uses |
| `README.md` | The addresses and settings of this app |
| `AGENTS.md`, `.features/` | What coding agents need to know |

Run the other commands of this guide in this folder.

## Add books

A resource is a kind of record that the app keeps. Generate one for books, with a title and an author:

```bash
youngblood generate scaffold book title:text author:text:optional
```

```
  create  features/books/books.blood
  create  features/books/books_tests.blood
  create  features/books/resource.blood
  create  features/books/pages.blood
  create  features/books/api.blood
  create  features/books/tools.blood
  create  .features/books.yaml
  create  apps/shared/books.blood
  add     app.blood: bookshelf.books.resource(mut parts)?,
  ...
  add     app.blood: sql.Migration { version: 7, name: "create_books", up: bookshelf.books.CREATE_BOOKS },
  add     apps/shared/app.blood: books(),
```

At the end, the command checks the code. The first check compiles the library, so it can take a minute or more. Later ones take
a few seconds.

Each file in `features/books/` has one task:

| File | What it does |
|---|---|
| `books.blood` | The table, the queries and the rules for a book |
| `pages.blood` | The web pages |
| `api.blood` | The JSON API |
| `tools.blood` | What an AI assistant can do with books |
| `resource.blood` | Puts these together, with a menu entry and a place in the admin |
| `books_tests.blood` | A test |

This code is yours. Youngblood does not change it later. [Resources](resources.md) explains the files and the types of fields.

## Start the app

```bash
youngblood serve
```

```
Building bookshelf. The first build takes about 1 minute.
Ran 7 migration(s) on bookshelf.db.
Bookshelf is running at http://localhost:12080
```

A migration is a change to the database. `serve` runs the new ones each time it starts. Here, one of them creates the table for
books, and the others create the tables that Youngblood needs.

Open http://localhost:12080/books in a browser. The list is empty. Below it is a form with the title "Add a book". Enter
`Middlemarch` and `George Eliot`, and click **Save**. The book is now in the list. A search field looks in the title and the
author. Click the book to see its page, where you can edit or delete it.

To stop the app, press Ctrl-C in its terminal. For the next steps, leave it on.

## Use the JSON API

The app also serves the same books as JSON. Keep the page with the list open, and add a book from a second terminal:

```bash
curl http://localhost:12080/api/v1/books \
  -H 'Content-Type: application/json' \
  -d '{"title": "Emma", "author": "Jane Austen"}'
```

```json
{"id":2,"updated_at":1798380703,"title":"Emma","author":"Jane Austen"}
```

Look at the page again. Emma is in the list, and you did not reload it. Open pages show each change, whoever made it.

http://localhost:12080/api/v1/docs lists all requests, with a form to try them. An AI assistant can use the books too:
http://localhost:12080/connect says how to connect one. More about these is in [JSON API](api.md) and [AI assistants](mcp.md).

## Look at the data

The console shows and changes records without a page. Run it in the folder of the app, in the second terminal:

```bash
youngblood console
```

Type `books`:

```
id  title        author        created_at           updated_at
──  ───────────  ────────────  ───────────────────  ───────────────────
2   Emma         Jane Austen   2026-12-27 14:11:43  2026-12-27 14:11:43
1   Middlemarch  George Eliot  2026-12-27 14:11:43  2026-12-27 14:11:43

2 records
```

Try `books.where(author: "George Eliot")` and `books.count` too. `help` shows more examples, and `exit` stops the console.
[Console](console.md) explains the rest.

Before you change code, commit what you have:

```bash
git add --all
git commit -m "Keep books"
```

## Change a rule

The app lets you add the same book twice. Change that in `features/books/books.blood`. Find the function `create_book`, and add
the two lines that start with `let count` and `if count`:

```blood
    let book = check(input)?
    let count = sql"SELECT count(*) FROM books WHERE title = ${book.title} AND author = ${book.author}".scalar<i64>()?
    if count > 0 { fail youngblood.invalid("This book is on the shelf already.") }
    sql"""
        INSERT INTO books(title, author)
```

The query is SQL. `${book.title}` goes to the database as a value and never as a part of the SQL, so a title cannot change the
query. `fail youngblood.invalid` stops the function and tells the person why.

`blood check` finds mistakes in the code within seconds:

```bash
blood check
```

```
ok: check
```

The running app still has the old code. Press Ctrl-C in its terminal, and start it again with `youngblood serve`.

Now add Emma by Jane Austen again on the page. The form keeps what you typed, and shows "This book is on the shelf already." The
API and assistants use the same function, so they refuse the book too. If you repeat the `curl` command from before, the answer
is:

```json
{"title":"Unprocessable Content","status":422,"detail":"This book is on the shelf already."}
```

This rule is only for new books. A rule that also applies when someone edits a book goes in the function `check`, further down
in the same file.

## Test the rule

The generator wrote a test for books in `features/books/books_tests.blood`. Add one for your rule at the end of that file:

```blood
test "the same book cannot be added twice" {
    provide { std.sys.Clock.Test, sql.sqlite.MemoryWith(migrations: bookshelf.migrations()) } {
        let _ = create_book(BookInput { title: "Emma", author: "Jane Austen" })?
        let refused = try { let _ = create_book(BookInput { title: " Emma ", author: "Jane Austen" })?; false } catch {
            youngblood.Refusal { .. } => true,
            _ => ?,
        }
        assert refused && list_books()?.len() == 1
    }
}
```

Run all tests:

```bash
blood test
```

```
ok listed=0 picked=3 executed=3 passed=3 failed=0 skipped=0 refused=0
```

The first run can take a minute. Each test gets an empty database in memory, so your books stay as they are. The other two tests
came with the app and with the resource. See [Testing](testing.md) for more.

## Add loans

A loan says who has a book. It points at a book with a field of the type `reference`:

```bash
youngblood generate scaffold loan borrower:text returned:flag book:reference
```

The name of the reference is the name of the other resource in the singular, so that resource has to exist first. Stop the app,
and start it again. The first lines show that it created the new table:

```
Ran 1 migration(s) on bookshelf.db.
```

Open http://localhost:12080/loans. The form has a field for the borrower, a choice of yes or no, and a list of your books. Lend
Middlemarch to Ada.

If you delete a book, the app also deletes its loans. The page where you edit the book says how many there are.

## Show the loans of a book

A book's page does not show its loans yet. You add this in two files.

First, write the query. In `features/loans/loans.blood`, add this function above `get_loan`:

```blood
/// The loans of one book that are not returned.
pub fn open_loans_of(book_id: i64) -> Vec<Loan> needs { sql.Db } fails { sql.Error } {
    sql"SELECT id, updated_at, borrower, is_returned, book_id FROM loans WHERE book_id = $book_id AND is_returned = 0 ORDER BY borrower".query_as<Loan>()?
}
```

The field `returned` is a flag, so its column is `is_returned`.

Then show the result. In `features/books/pages.blood`, find `"show" =>` and give the loans to the page:

```blood
            show_page(book, bookshelf.loans.open_loans_of(book.id)?)
```

Further down in the same file, replace the whole function `show_page` with this one:

```blood
priv fn show_page(b: Book, loans: Vec<bookshelf.loans.Loan>) -> youngblood.web.Answer {
    let rows = html.Html.concat([html"""
        <li><a href="/loans/${l.id}">${l.borrower}</a></li>
        """ for l in loans])
    .Page { status: 200, title: "Book", content: html"""
        <h1 data-live>${b.title}</h1>
        <dl class="record" data-live>
            <dt>Author</dt><dd>${b.author}</dd>
        </dl>
        <p><a class="button" href="/books/${b.id}/edit">Edit</a></p>
        <h2>On loan to</h2>
        <ul class="rows" data-live>$rows</ul>
        """ }
}
```

Run `blood check`, and start the app again. The page of Middlemarch now has the heading "On loan to" with Ada below it. Click
the name, edit the loan, and set **Returned** to yes. Ada is no longer on the page of the book.

A name such as `<b>Ada</b>` is shown as text, because `html` escapes each value that you put in it.

Commit your work again before you go on:

```bash
git add --all
git commit -m "Lend books"
```

## Add accounts

Until now, everyone who opens the app can read and change everything. That is safe because the app only answers on your own
computer. To let people sign in, run:

```bash
youngblood generate authentication
```

```
  change  app.blood

People must now sign in to use the app. They create an account at /sign-up.
To create all accounts yourself in the admin, start the app with BOOKSHELF_SIGN_UP=closed.

In resources that you generate from now on, each record belongs to the person who adds it.
These stay shared, because their records have no owner: books loans
Everyone who signs in can read and change them.
```

Start the app again, and open http://localhost:12080/books. The app asks you to sign in. Create an account at
http://localhost:12080/sign-up, with a password of 12 characters or more. The books and loans are still there, and everyone who
signs in shares them.

The API asks for an account too. The `curl` command from before now gets this answer:

```json
{"title":"Unauthorized","status":401,"detail":"Sign in first."}
```

If each person should have records of their own, generate the accounts before the resources in your next app.
[Accounts](accounts.md) explains how a program signs in, and how to let visitors read a resource.

## Open the admin

The admin shows all tables, and has its own login. This prints a password for it:

```bash
youngblood create-admin you@example.com
```

Sign in with it at http://localhost:12080/admin. There you can search for records, change them, and see who changed what. See
[Admin](admin.md).

## Next

- [Native apps](native-apps.md) start with the same books and loans on an iPhone, a Mac or an Android phone.
- [Deploy](deploy.md) puts the app on a server of your own. Read [Security](security.md) first: the cryptography and TLS in
  Blood are not audited, and Youngblood is for local and private apps until that changes.
- [Commands](commands.md) lists everything that `youngblood` can do.
