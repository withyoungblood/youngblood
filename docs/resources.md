# Resources

A resource is one kind of record in your app, such as a book. This guide covers how to generate one, what the command writes,
and how to change or remove it later.

After reading this guide, you will know:

- How to name a resource and choose types for its fields.
- What happens to related records when someone deletes a record.
- What each generated file does.
- How to add a column to a resource that has records.
- How to remove a resource.

## Generate a resource

Run this in the app's folder:

```bash
youngblood generate scaffold book title:text author:text:optional
```

The command lists each file that it writes and each line that it adds. Then it checks the code:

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

blood check
ok: check

blood check, in apps
ok: check

To start the app, run youngblood serve. This also runs new migrations.
```

Start the app with `youngblood serve`. If the app is already running, stop it first with Ctrl-C. The books are then at
http://localhost:12080/books, and as JSON at http://localhost:12080/api/v1/books.

To see the list of changes without making them, add `--dry-run`. The command never replaces a file that exists.

## Names

Give the singular, in lower case: `book` or `reading_list`. Names can have letters, digits and single underscores, up to 40
characters. From `reading_list`, the command makes these:

| Name | Used for |
|---|---|
| `reading_list` | One record in the code, as in `create_reading_list` |
| `reading_lists` | The table, the folder in `features/` and the address `/reading_lists` |
| `ReadingList` | The type in the code |

The command makes the plural with the usual English rules: `box` becomes `boxes`, and `category` becomes `categories`. If the
plural is irregular, give it yourself:

```bash
youngblood generate scaffold person name:text --plural=people
```

The command refuses a name that Blood, Youngblood or the database uses, such as `user` or `file`, and says what to do instead.
It also refuses a field whose name contains `password`, `secret`, `token` or `hash`, because the generated pages show all
fields.

## Field types

Each field has a name and a type, as in `title:text`:

| Type | In the database | In forms |
|---|---|---|
| `text` | Text | One line, up to 200 characters |
| `longtext` | Text | Several lines, up to 50,000 characters |
| `number` | Integer | Whole number |
| `flag` | 0 or 1, in a column named `is_…` | Yes or no |
| `time` | Unix seconds, in a column named `…_at` | Date and time, in UTC |
| `file` | Id of an uploaded file, in a column named `…_id` | A file to upload, up to 10 MB |
| `reference` | Id of another record, in a column named `…_id` | A choice of the records that the person can use |

So `returned:flag` becomes the column `is_returned`, and `due:time` becomes `due_at`. The code, the API and the console use the
column's name.

A `file` field needs accounts, because each file has an owner. [Files](files.md) explains uploads.

### Optional fields

A field is required unless you add `:optional`, as in `author:text:optional`. A flag cannot be optional, because it is always
yes or no.

An optional text without a value is stored as empty text. All other optional fields are stored as `NULL`.

### The title of a record

The first required `text` field is the title. The list is in the order of this field, and references and the admin show it as
the record's name. A resource without such a field shows `Loan 3` instead, with the newest record first.

The list shows the title and the first two other fields, but no `longtext`. The page of one record shows all fields.

## References

A `reference` points at a record of another resource. The field has the name of that resource, which must exist first:

```bash
youngblood generate scaffold loan borrower:text returned:flag book:reference
```

The form for a loan then has a list of books to choose from. The API refuses a `book_id` that does not exist.

### What deleting does

| The reference is | When someone deletes the book |
|---|---|
| Required, as in `book:reference` | Its loans are deleted too, and so are the records that require those loans |
| Optional, as in `book:reference:optional` | The loans stay, and their `book_id` becomes empty |

In an app with accounts, this includes loans that other people added. The page for editing a book says what goes with it, above
the button **Delete**:

```
Deleting it also deletes the records that need it, and whatever needs those: 2 in loans.
```

The API deletes without this warning.

## Who owns the records

In an app without accounts, everyone can read and change every record. If the app has accounts when you generate a resource, its
table also has a column `owner_id`. Each record then belongs to the person who adds it. [Accounts](accounts.md) explains this,
and how to let everyone read a resource.

## What the command writes

The code is yours to edit. `youngblood update` does not change it.

| File | What it is for |
|---|---|
| `features/books/books.blood` | The model: the SQL of the table, and the functions that read and save books. `check` refuses values that are not correct |
| `features/books/books_tests.blood` | A test of the model. See [Testing](testing.md) |
| `features/books/resource.blood` | What the resource adds to the app: the menu, the pages, the API, the tools, the admin and live updates |
| `features/books/pages.blood` | The web pages and the form. See [Web pages](web-pages.md) |
| `features/books/api.blood` | The JSON endpoints, and which fields they show. See [API](api.md) |
| `features/books/tools.blood` | The tools for AI assistants. See [MCP](mcp.md) |
| `apps/shared/books.blood` | What the iPhone, Mac and Android apps show. See [Native apps](native-apps.md) |
| `.features/books.yaml` | A map that says where the code is, for people and coding agents. See [Coding agents](coding-agents.md) |

The command also adds five lines to `app.blood` and one to `apps/shared/app.blood`. They go above comments such as
`// youngblood:resources`. Keep these comments. If one is missing, the command prints the line for you to add by hand.

The pages, the API and the tools all call the functions in `books.blood`. Put a rule in `check` there, and it applies to all
three. The admin and the [console](console.md#rules-for-changes) do not use `check`.

## Migrations

A migration is a change to the database, in SQL. The migrations are in a list at the end of `app.blood`. The app runs the new
ones when it starts, in order:

```
Ran 1 migration(s) on bookshelf.db.
```

Make one with a name that says what it does:

```bash
youngblood generate migration add_isbn_to_books
```

This adds a constant at the end of `app.blood`. Write the SQL there. The app does not start until you do.

- Never edit a migration that has run. This includes `CREATE_BOOKS` in `books.blood`. The app then refuses to start, and names
  the migration.
- If a migration fails, SQLite and PostgreSQL undo all of it. [MySQL cannot](databases.md#differences-in-mysql).
- There is no command that undoes a migration. Make a new one with the opposite change.

## Add a column

No command adds a field to a resource that exists. This example adds an optional `isbn` to the books above. The books that are
there keep their data.

To see every line that a field needs, you can also generate the same resource in a new app elsewhere, with the extra field, and
compare the two folders `features/books`.

### 1. Change the table

Run `youngblood generate migration add_isbn_to_books`. Then replace the text of the new constant at the end of `app.blood`:

```blood
const ADD_ISBN_TO_BOOKS: str = "ALTER TABLE books ADD COLUMN isbn TEXT NOT NULL DEFAULT ''"
```

For other types, use these definitions in SQLite:

| Field | Definition |
|---|---|
| `summary:longtext:optional` | `summary TEXT NOT NULL DEFAULT ''` |
| `pages:number:optional` | `pages INTEGER` |
| `read:flag` | `is_read INTEGER NOT NULL DEFAULT 0 CHECK (is_read IN (0, 1))` |
| `read:time:optional` | `read_at INTEGER` |
| `shelf:reference:optional` | `shelf_id INTEGER REFERENCES shelves(id) ON DELETE SET NULL` |

PostgreSQL uses `BIGINT` instead of `INTEGER`. For MySQL, copy the types from a table that the command generated there. A
required column needs a `DEFAULT`, which the records that exist get.

### 2. Change the model

In `features/books/books.blood`, add the field to both types:

```blood
pub struct Book { pub id: i64, pub updated_at: i64, pub title: str, pub author: str, pub isbn: str }
pub struct BookInput { pub title: str, pub author: str = "", pub isbn: str = "" }
```

Then add it to the SQL. The column goes in the `SELECT` of `list_books`, `page_books` and `get_book`, and in the `RETURNING` of
`create_book` and `update_book`. The two statements that save also need the value:

```blood
        INSERT INTO books(title, author, isbn)
        VALUES(${book.title}, ${book.author}, ${book.isbn})
        RETURNING id, updated_at, title, author, isbn
```

```blood
        UPDATE books SET title = ${book.title}, author = ${book.author}, isbn = ${book.isbn}, updated_at = max(updated_at + 1, unixepoch())
```

In `check`, add the field to the `BookInput` that it makes, and to the test of the length:

```blood
    let book = BookInput { title: input.title.trim(), author: input.author.trim(), isbn: input.isbn.trim() }
```

Leave `CREATE_BOOKS` as it is. The migration adds the column in a new database too.

### 3. Change the pages

In `features/books/pages.blood`, change four places:

- `read_form` reads the field from the form: `isbn: youngblood.web.field(req, "isbn")`.
- `"edit"` in `show` fills the form with the stored value: `isbn: book.isbn`.
- `show_page` shows it: `<dt>ISBN</dt><dd>${b.isbn}</dd>`.
- `form` gets an input:

```
            <label>ISBN<input name="isbn" value="${input.isbn}" maxlength="$MAX_CHARS"></label>
```

To show it in the list too, add it to `list_page`.

### 4. Change the API and the tools

In `features/books/api.blood`, add the field to three types. `BookJson` has what the API shows, `NewBook` what a new book takes,
and `BookUpdate` what a change can have:

```blood
    pub isbn: str,          // in BookJson
    pub isbn: str = "",     // in NewBook
    pub isbn: Option<str>,  // in BookUpdate
```

Above each, a line such as `@youngblood.api.Schema(max_length: 200, example: "9780141439549")` describes it in the API's
documentation. Then pass the value on in three functions:

- `answer`, below `"create"`: `isbn: sent.isbn`
- `merged`: `isbn: sent.isbn ?? old.isbn`
- `book_json`: `isbn: b.isbn.clone()`

In `features/books/tools.blood`, add `isbn: args.isbn` below `"create_book"` in `call_tool`. Add the field to the properties of
`create_book` and to `changes` in `update_book`, so that assistants know about it:

```
"isbn":{"type":"string"}
```

### 5. Change the admin and the native apps

The admin finds the new column by itself. To limit a text there, add a line to `fields` in `features/books/resource.blood`:

```blood
                youngblood.admin.Field { column: "isbn", max_chars: MAX_CHARS },
```

The iPhone, Mac and Android apps show what `apps/shared/books.blood` lists:

```blood
            youngblood.client.Field { column: "isbn", label: "ISBN", kind: .Text, is_optional: true },
```

Build the native apps again to see the field.

### 6. Check and start

```bash
blood check
(cd apps && blood check)
blood test
youngblood serve
```

`blood check` does not find a query without the new column, but `blood test` does. If the field is required, also give it a
value in `books_tests.blood`.

Neither finds an optional field that you forgot in a page, the API or a tool. Such a place saves the field as empty, even if it
had a value. So add a book with an ISBN, then change only its title, once in the page and once through the API. The ISBN has to
stay.

## Remove a resource

If you have just generated the resource and have not started the app since, no migration has run. If you committed your work
before, take the files back with Git:

```bash
git restore app.blood apps/shared/app.blood
rm -r features/notes .features/notes.yaml apps/shared/notes.blood
```

After the app has started, the database has the table. These steps remove a resource `note` and delete its records:

1. If another resource has a reference to it, remove that field or that resource first.
2. Run `youngblood generate migration drop_notes`, and write the SQL `DROP TABLE notes`.
3. Move the constant `CREATE_NOTES` from `features/notes/notes.blood` to the end of `app.blood`. Write `const` instead of
   `pub const`. In the list of migrations, change `bookshelf.notes.CREATE_NOTES` to `CREATE_NOTES`. Keep both migrations, so that
   old and new databases go through the same steps.
4. In `app.blood`, delete the four lines with `bookshelf.notes.` that are left: `resource`, `show`, `answer` and `call_tool`.
5. In `apps/shared/app.blood`, delete the line `notes(),`.
6. Delete `features/notes`, `.features/notes.yaml` and `apps/shared/notes.blood`.
7. If you wrote code or feature maps that use the resource, change them too.
8. Run `blood check`, the same in `apps`, and `blood test`. Then start the app.

The deleted records do not come back when you undo this in Git. Make a copy of the database first if you may need them.

## Next

- [Testing](testing.md) explains how to test a rule that you add.
- [Web pages](web-pages.md) explains how to change the generated pages.
- [Accounts](accounts.md) gives each record an owner.
