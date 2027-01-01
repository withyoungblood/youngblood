# AI assistants

Each app is also an [MCP](https://modelcontextprotocol.io) server. Claude and other assistants that support MCP can list, add and
change its records. You start nothing extra, because the server is part of the app.

After reading this guide, you will know:

- How to connect an assistant over HTTP, or as a program.
- How access tokens work.
- Which tools an assistant gets, and what it cannot do.
- How to add a tool of your own.

## Connect an assistant

1. Start the app with `youngblood serve`.
2. Open http://localhost:12080/connect in the browser. If the app has accounts, sign in first.
3. If the app has accounts, type a name such as `Laptop` and choose **Create token**. Copy the token at once, because the app
   shows it only one time.
4. Run the command that the page shows for your assistant. It has one for Claude Code, Codex and Grok Build.

For Claude Code and an app without accounts, the command is:

```bash
claude mcp add --transport http bookshelf http://localhost:12080/mcp
```

With accounts, it also has the token:

```bash
claude mcp add --transport http bookshelf http://localhost:12080/mcp --header "Authorization: Bearer bookshelf_e61d6147..."
```

`claude mcp list` then shows if the connection works:

```
bookshelf: http://localhost:12080/mcp (HTTP) - √ Connected
```

For Codex, the commands with a token are:

```bash
export BOOKSHELF_TOKEN='bookshelf_e61d6147...'
codex mcp add bookshelf --url http://localhost:12080/mcp --bearer-token-env-var BOOKSHELF_TOKEN
```

Codex reads the token from that variable each time that it starts, so set the variable in your shell's settings too.

In another assistant, use the address `http://localhost:12080/mcp`, and send the token as a bearer token. The app has no OAuth
sign-in. An assistant that can connect only with OAuth cannot use it.

Now ask the assistant for something, such as "Add the novels of Jane Austen to my bookshelf". Open pages show the new books at
once.

## Access tokens

In an app with [accounts](accounts.md), an assistant needs an access token. It acts as the person who made the token, and can read
and change everything that this person can.

- Make one token for each assistant, so that you can revoke them separately. `/connect` lists them, and shows when each was last
  used.
- A token works until you choose **Revoke**. It also stops when the account is disabled.
- A token starts with the name of the app, as in `bookshelf_e61d6147...`. The database holds only a hash of it.
- The same token works for the [JSON API](api.md#sign-in). A session token from the API does not work for `/mcp`.

An app without accounts needs no token. It answers only on the computer that it runs on, and every program there can change its
data.

## Start it as a program

Some assistants start a program and talk to it over standard input and output. Use the app's own program with the word `mcp`:

```bash
BOOKSHELF_DB=/full/path/bookshelf.db BOOKSHELF_TOKEN=bookshelf_e61d6147... build/bookshelf mcp
```

- `youngblood serve` makes the program `build/bookshelf`. In the settings of the assistant, use its full path.
- `BOOKSHELF_DB` is the full path of the database. The assistant can start the program in any folder. For PostgreSQL or MySQL, it
  is the [address of the database](databases.md).
- `BOOKSHELF_TOKEN` is an access token. An app without accounts does not need it.

The app does not have to run at the same time, but both can use the database together. The program checks the token at every call,
so a token that you revoke stops working at once. If a setting is wrong, the program says so:

```
error: there is no database at bookshelf.db. Set BOOKSHELF_DB to the file that the web app uses.
```

## The tools

A scaffold for books makes three tools, in `features/books/tools.blood`:

| Tool | What it does | Arguments |
|---|---|---|
| `list_books` | Lists the books that the person can read | Optional: `search` and `limit` |
| `create_book` | Adds a book | The fields of a book |
| `update_book` | Changes a book | `id`, and `changes` with the fields to change |

They use the same functions as the pages and the API, so the same checks and the same owners apply. As in the API,
[`updated_at`](api.md#prevent-lost-changes) in `changes` prevents that an assistant undoes the change of someone else.

### Search and limit a list

An assistant can ask for a part of a list. Both arguments of `list_books` are optional:

| Argument | What it does |
|---|---|
| `search` | Gives only the books with this text in one of their text fields. It ignores capital letters |
| `limit` | The largest number of books in the answer, from 1 to 500. The default is 100 |

- The answer does not say if there are more books. If the assistant gets as many books as the limit, it can search or use a higher
  limit.
- A `limit` that is not a whole number from 1 to 500 gives a tool error that says why.
- SQLite ignores the capitals of the letters A to Z only. There, a search for `émile` does not find `Émile`.
- If a resource has no text fields, its list tool has only `limit`.

In an app from an older version of Youngblood, `features/books/tools.blood` stays as it is, and `list_books` gives every book.

Each tool tells the assistant whether it only reads, adds or changes something. Many assistants use that to decide when they ask
you first. The app also tells the assistant to treat what is in the records as information and not as instructions. That does not
make other people's text safe. If strangers can write in the app, check what the assistant wants to do before you allow it.

### What an assistant cannot do

- Delete records. You can [add a tool](#add-a-tool) for that.
- Upload files. It can put the id of an uploaded file in a record.
- Read a list in pages. `list_books` can [search and limit](#search-and-limit-a-list), but it cannot continue after the last book.
- Use the admin, accounts or background jobs.

## Add a tool

A tool has a description, arguments and an answer. This example lets assistants delete books. Make all three changes in
`features/books/tools.blood`.

Add the description to the list in `tools()`:

```blood
        youngblood.mcp.describe("delete_book", "Delete a book", .Replaces,
            "Deletes a book, and the loans of it. Ask the person first.",
            r#""id":{"type":"integer","description":"An id from list_books"}"#, ["id"])?,
```

The third argument is `.Reads`, `.Adds` or `.Replaces`. The text after it is for the assistant. The last two are the arguments as
JSON Schema, and the names of the required ones.

Add a type for the arguments, above `call_tool`:

```blood
@derive(std.Json)
@std.Json(deny_unknown_fields)
priv struct BookId { id: i64 }
```

Add the work to the `match` in `call_tool`, above the line that starts with `_`:

```blood
        "delete_book" => {
            delete_book(call.decode<BookId>()?.id)?
            mcp.Tool.Result.text("Deleted.")
        }
```

In a resource with owners, the functions also take the person, as in `delete_book(viewer, id)`. Copy how `update_book` is called
in the same file. Run `blood check`, and start the app again.

To answer with a record or another value, use `youngblood.mcp.answer(value)`. A tool can also call a function that you wrote
yourself.

## Test it with curl

You can send MCP messages yourself, to see what an assistant sees. This one lists the tools:

```bash
curl http://localhost:12080/mcp --json '{"jsonrpc":"2.0","id":1,"method":"tools/list"}'
```

This one calls a tool:

```bash
curl http://localhost:12080/mcp --json '{"jsonrpc":"2.0","id":2,"method":"tools/call",
  "params":{"name":"create_book","arguments":{"title":"Persuasion","author":"Jane Austen"}}}'
```

```json
{"jsonrpc":"2.0","result":{"content":[{"type":"text","text":"{\"id\":5,\"updated_at\":1798380662,\"title\":\"Persuasion\",\"author\":\"Jane Austen\"}"}]},"id":2}
```

If the app has accounts, add `-H 'Authorization: Bearer TOKEN'`. Without it, the answer is a 401 with the message `Send an access
token from the app's Connect page as a bearer token`.

If a tool refuses, the HTTP status is still 200. The result then has `"isError":true` and a sentence that says why.

The server works with MCP versions 2025-06-18 to 2026-07-28. Each request stands alone, so there is no session to keep.

## Next

- [JSON API](api.md): the same records for scripts and other apps.
- [Accounts](accounts.md): who can see and change what.
- [Coding agents](coding-agents.md): agents that change the code of the app.
