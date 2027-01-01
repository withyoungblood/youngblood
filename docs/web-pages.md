# Web pages

A Youngblood app sends complete HTML pages from the server. This guide explains the pages that a scaffold makes, and how to add
one of your own.

After reading this guide, you will know:

- Which files make a page, and what Youngblood adds to it.
- How to add a page with a form.
- How to use pictures and other files from the folder `public`.
- How open pages show changes without a reload.
- Which scripts and styles the browser accepts.

## The pages of a resource

When you run `youngblood generate scaffold book title:text author:text:optional`, books get these pages:

| Address | What it does |
|---|---|
| `GET /books` | Shows books, 50 on each page, with a search field, and a form to add one |
| `POST /books` | Adds a book |
| `GET /books/7` | Shows one book |
| `GET /books/7/edit` | Shows the form to change the book, and a button to delete it |
| `POST /books/7` | Changes the book |
| `POST /books/7/delete` | Deletes the book |

Two files in `features/books/` make them. Both are yours to edit:

| File | What is in it |
|---|---|
| `pages.blood` | The list of pages, and the HTML of each page |
| `resource.blood` | What books add: the menu entry, pages, [API](api.md), [tools](mcp.md) and [admin](admin.md) table |

The pages read and change books through the functions in `books.blood`. [Resources](resources.md) explains that file.

### Search and pages

The list shows 50 books on each page. If there are more, the page has the links Previous and Next.

A search field looks in the text fields. Capitals make no difference. The address keeps the search and the page, as in
`/books?q=eliot&page=2`. A reload, and [live updates](#live-updates), keep them.

If nothing matches, the page says so. A page number that is missing or out of range shows the first page or the last page.

The [JSON API](api.md) and the [native apps](native-apps.md) still list every record.

### From a request to a page

1. Youngblood finds the page in the list in `pages.blood`. Each `Page` has a method, a path and the name of an action.
2. If the app has [accounts](accounts.md), Youngblood checks who is signed in. It also refuses a form that another website sent.
3. `app.blood` passes the request to the function `show` of the resource.
4. `show` does the work for the action, and returns an answer.
5. Youngblood puts the menu, the header and the stylesheet around the content.

`show` returns one of these answers:

| Answer | Use it for |
|---|---|
| `.Page { status, title, content }` | A page. `content` is HTML |
| `.Redirect { path }` | A form that succeeded. The browser then loads `path` |
| `.Other { response }` | Any other HTTP response |

## Add a page of your own

This example adds a page at `/authors`. It counts the books of each author, and has a form that corrects a name in all books.

1. Create the file `features/authors/authors.blood`:

```blood
/// A page with every author, and a form to correct a name in all books at once.
namespace bookshelf.authors

pub fn resource() -> youngblood.Resource {
    youngblood.Resource {
        name: "authors",
        menu: .Some(("Authors", "/authors")),
        pages: [
            youngblood.web.Page { action: "list", method: .Get, path: "/authors" },
            youngblood.web.Page { action: "rename", method: .Post, path: "/authors" },
        ],
    }
}

@derive(sql.Row)
pub struct Author { pub name: str, pub books: i64 }

pub fn list_authors() -> Vec<Author> needs { sql.Db } fails { sql.Error } {
    sql"SELECT author AS name, count(*) AS books FROM books WHERE author <> '' GROUP BY author ORDER BY author".query_as<Author>()?
}

pub fn show(action: str, req: http.Request) -> youngblood.web.Answer
    needs { sql.Db }
    fails { youngblood.Refusal, sql.Error }
{
    match action {
        "list" => list_page(200, "")?,
        "rename" => {
            let old = youngblood.web.field(req, "old")
            let new = youngblood.web.field(req, "new").trim()
            if new.is_empty() { return list_page(422, "Enter the new name.")? }
            let _ = sql"UPDATE books SET author = $new, updated_at = max(updated_at + 1, unixepoch()) WHERE author = $old".exec()?
            .Redirect { path: "/authors" }
        }
        _ => fail youngblood.missing("There is nothing here."),
    }
}

priv fn list_page(status: u16, message: str) -> youngblood.web.Answer needs { sql.Db } fails { sql.Error } {
    let authors = list_authors()?
    let rows = html.Html.concat([html"""
        <li>${a.name}<span class="muted">${a.books}</span></li>
        """ for a in authors])
    .Page { status, title: "Authors", content: html"""
        <h1>Authors</h1>
        <ul class="rows" data-live>$rows</ul>
        <h2>Correct a name</h2>
        ${youngblood.web.notice(message)}
        <form class="stack" method="post" action="/authors">
            <label>Author${youngblood.web.select("old", [(a.name.clone(), a.name.clone()) for a in authors], "", true)}</label>
            <label>New name<input name="new" maxlength="200" required></label>
            <button>Save</button>
        </form>
        """ }
}
```

2. In `app.blood`, add a line above `// youngblood:resources`:

```blood
            bookshelf.authors.resource(),
```

3. In the same file, add a line above `// youngblood:show`:

```blood
            "authors" => bookshelf.authors.show(action, req)?,
```

4. Run `blood check`. It finds mistakes in a few seconds.
5. Stop the server, and run `youngblood serve` again.

The menu now has Authors. This example is for an app without accounts that uses SQLite. For PostgreSQL or MySQL, write the value of
`updated_at` as `${youngblood.db.larger(sql"updated_at + 1", youngblood.db.now())}`.

If the app has accounts, `show` needs to know who asks. Add `viewer: youngblood.User` to its parameters, and pass `viewer` in
`app.blood`. Then use `viewer.id` in the SQL. The scaffolds that you make after `youngblood generate authentication` do the same.

If a resource has a table of its own, let `youngblood generate scaffold` write the first version. That is less work, and the
result has an API, assistant tools and an admin table too.

## HTML in Blood

Write HTML in `html"""` templates. `$name` and `${book.title}` insert a value. The template escapes text, so a title with `<b>` in
it shows those characters.

- To repeat a part, build a list of templates and join them with `html.Html.concat`.
- Do not put values in a `<select>` in a template. A template leaves out all markup there. Use `youngblood.web.select`.
- To refuse a request, use `fail youngblood.missing("...")`, `invalid`, `forbidden` or `conflict`. Youngblood shows a page with
  your text.

Run `blood guide` to learn more about the language.

## Forms

These functions in `youngblood.web` read what the person sent. For each one there is a function that makes the input or its value:

| Read it with | Type | Make the input with |
|---|---|---|
| `field(req, "title")` | Text, or an empty string | `<input name="title" value="$title">`, or `long_text` for several lines |
| `number_field(req, "pages", "Pages")` | `Option<i64>` | `<input>` with `number_value` as its value |
| `flag_field(req, "is_lent")` | `bool` | `select` with `yes_or_no()` as its options |
| `time_field(req, "due_at", "Due")` | `Option<i64>`, in Unix seconds | `time_input`, which uses UTC |
| `file_field(req, "cover_id", "Cover")` | `Option<i64>`, the id of a file | `file_input`. See [File uploads](files.md#a-form-of-your-own) |

The last argument, such as `"Pages"`, is the name of the field in an error message. `path_id(req)` reads the number for `{id}` in
the path.

Follow these rules for a form:

- Send a change with `method="post"`. Youngblood checks that the form comes from the app itself. You need no token in the form.
- Check the values on the server. Attributes such as `required` and `maxlength` only help the person.
- If a value is wrong, show the same page again with status 422, the text that the person typed, and
  `youngblood.web.notice(message)`.
- If the change succeeds, answer with `.Redirect`. A reload then does not send the form again.

A form can hold up to 1 MB, unless its page has `takes_files: true`.

A scaffold's edit form also sends `updated_at`, the time of the last change that the person saw. If somebody else changed the book
since then, the app does not save. It shows "This book was changed after you opened it, so your changes weren't saved."

## Settings of a page

`Page` has three settings besides its method, path and action. All are `false` unless you set them:

| Setting | What it does |
|---|---|
| `needs_account` | Asks visitors to sign in, even if they can [read the resource](accounts.md#let-everyone-read-a-resource) |
| `takes_files` | Lets the form [upload files](files.md) |
| `runs_wasm` | Lets the page run WebAssembly and [scripts of your own](games.md#a-page-of-your-own) |

If two pages have the same method and path, the app does not start. It prints
`error: the paths of two pages or endpoints conflict. Change one of them.`

## Files in the folder `public`

Put pictures, styles, scripts and other files of the app in the folder `public`. The app serves them from the root of the site:

| File | Address |
|---|---|
| `public/robots.txt` | `/robots.txt` |
| `public/logo.svg` | `/logo.svg` |
| `public/game/level 1.glb` | `/game/level%201.glb` |

A page can then show the logo with `<img src="/logo.svg" alt="">`.

- Everyone can read these files without signing in. Put nothing private there. For files that people upload, see [File
  uploads](files.md).
- A page of the app or of Youngblood comes before a file with the same address.
- You can change a file while the app runs. Browsers ask each time whether their copy is still current.
- The app does not serve a list of a folder, or names that start with a dot.
- Do not put symbolic links in the folder. Blood refuses to build an app that has one there.
- A file can be up to 64 MB. The app keeps it in memory while it sends it.
- An HTML file here runs no scripts. For scripts, make a page with [`runs_wasm`](games.md#a-page-of-your-own).

`BOOKSHELF_PUBLIC` names a different folder. The app also works without one. [`youngblood deploy`](deploy.md) puts the folder on
the server. If you deploy in another way, copy the folder together with the program.

## Live updates

Open two browser windows at `/books`, and add a book in one. The other shows it within about a second. This also works when the
change comes from the API, an assistant, the admin or a native app.

The app sends only the kind of record that changed. The page then loads itself again in the background, and shows the new content.
If the person is filling in a form, the page keeps what they typed:

- It replaces only the elements that have the attribute `data-live`, such as the list of books.
- If the page has no such element, a notice says that something changed, and asks the person to reload.

The page `/authors` above updates too, because it is in the same app as books. To announce changes in a table of your own, add it to
`live` in the resource. A scaffold does this for you:

```blood
        live: [youngblood.live.Watched { table: "books", everyone: true }],
```

With `everyone: true`, all people who use the app hear about a change. Without it, only the person in the column `owner_id` does.

Visitors who are not signed in get no live updates. A page with `runs_wasm` does not update by itself. In a MySQL app, the
database user needs an extra privilege for live updates: see [Databases](databases.md). Other programs can listen as well: see
[JSON API](api.md).

The pages also work if the browser runs no JavaScript. They then stay as they were loaded.

## Colors and styles

The stylesheet of Youngblood has a light and a dark version, and is at `/style.css`. These classes are useful in a page of your own:
`lead`, `muted`, `rows` for a list, `stack` for a form, `search` for a search field, `pages` for Previous and Next, `notice`,
`button` for a link that looks like a button, and `quiet`.

To change the colors, add `stylesheet` to `AppInfo` in `app.blood`. This example keeps all other styles, and makes the buttons
green:

```blood
        youngblood.AppInfo {
            id: "bookshelf", name: "Bookshelf", about: "Made with Youngblood.", has_accounts: false,
            stylesheet: "${youngblood.web.STYLESHEET}:root { --button: #1f6f43; --button-hover: #18573a; }",
        }
```

Without `${youngblood.web.STYLESHEET}`, your text replaces the whole stylesheet. [`STYLESHEET`](../lib/web/layout.blood) lists the
variables, such as `--bg`, `--text` and `--accent`. The [admin](admin.md) has its own styles, which do not change.

## What the browser refuses

Each page has a policy that tells the browser what it can load. This limits the damage if somebody gets HTML of their own into a
page.

| | All pages | Pages with `runs_wasm` |
|---|---|---|
| Styles and pictures from the app itself | Yes | Yes |
| Your own scripts, from files in `public` | No | Yes |
| WebAssembly | No | Yes |
| Fonts, sound and video from the app itself | No | Yes |
| A `<script>` with its code in the page, or a `style` attribute | No | No |
| Anything from another website | No | No |
| Being shown in a frame of another website | No | No |

Youngblood's own script for live updates, `/live.js`, is an exception, and so are its scripts for `/connect` and the API
documentation.

If a script does not run or a font does not load, open the browser's developer tools. The console names the rule that refused it.

## Next

- [Accounts](accounts.md) lets people sign in, and gives each record an owner.
- [Games](games.md) explains pages with scripts and WebAssembly.
- [Resources](resources.md) explains the files behind the pages.
