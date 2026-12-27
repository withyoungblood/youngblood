# JSON API

Every resource that you generate has a JSON API. Scripts, other websites and the app's own iPhone, Mac and Android apps use it.

After reading this guide, you will know:

- How to list, add, change and delete records with `curl`.
- Which errors the API gives, and how to prevent that one person undoes the change of another.
- How to sign in and send a token.
- How to hear about changes as they happen.
- How to let another website use the API.

## Try it

Make a resource and start the app:

```bash
youngblood generate scaffold book title:text author:text:optional
youngblood serve
```

Then add a book from another terminal:

```bash
curl http://localhost:12080/api/v1/books --json '{"title": "Middlemarch", "author": "George Eliot"}'
```

The answer is the new record:

```json
{"id":1,"updated_at":1798380640,"title":"Middlemarch","author":"George Eliot"}
```

`--json` needs curl 7.82 or later. With an older version, use `-H 'Content-Type: application/json' -d '...'`.

The app also documents its own API. These two addresses always match the endpoints in the code:

| Address | What is there |
|---|---|
| `/api/v1/docs` | A page with each endpoint, and a form that sends real requests |
| `/api/v1/openapi.json` | The same as an OpenAPI 3.1 document, for tools that generate code |

If the app has accounts, sign in to the app in the browser before you open them. The page then sends requests as you.

## The endpoints of a resource

| Request | What it does | Answer |
|---|---|---|
| `GET /api/v1/books` | Lists all books that you can read | 200, `{"books": [...]}` |
| `POST /api/v1/books` | Adds a book | 201, the book |
| `GET /api/v1/books/1` | Reads one book | 200, the book |
| `PATCH /api/v1/books/1` | Changes the fields that you send | 200, the book |
| `DELETE /api/v1/books/1` | Deletes the book, and the records that need it | 204, without a body |

The list has every record. It has no pages, filters or search.

The code is in `features/books/api.blood`. `BookJson` there says which fields the API shows. If you add a column to the table, the
API does not show it until you add it to `BookJson`. See [Resources](resources.md) for how to change a resource.

### Field names and values

The names in JSON are the names of the columns. A scaffold with `borrower:text returned:flag book:reference due:time:optional`
gives this:

```json
{"id":1,"updated_at":1798380640,"borrower":"Ada","is_returned":false,"book_id":1,"due_at":1767225600}
```

| Type | Name | Value |
|---|---|---|
| `text`, `longtext` | `borrower` | A text. It is `""` when it is empty |
| `number` | `pages` | A whole number |
| `flag` | `is_returned` | `true` or `false`. A new record gets `false` if you leave it out |
| `time` | `due_at` | Unix seconds |
| `reference` | `book_id` | The id of the other record |
| `file` | `image_id` | The id of an [uploaded file](files.md) |

### Change a record

Send only the fields that you want to change. The others keep their values:

```bash
curl -X PATCH http://localhost:12080/api/v1/books/1 --json '{"title": "Middlemarch (1871)"}'
```

```json
{"id":1,"updated_at":1798380641,"title":"Middlemarch (1871)","author":"George Eliot"}
```

### Empty an optional field

How you empty a field depends on its type:

- For a text, send `""`. The API treats `null` for a text as a field that you left out.
- For an optional number, time, reference or file, send `null`.

```bash
curl -X PATCH http://localhost:12080/api/v1/books/1 --json '{"author": ""}'
curl -X PATCH http://localhost:12080/api/v1/loans/1 --json '{"due_at": null}'
```

`null` for a required field is an error with status 422. The API saves nothing, and `detail` names the field.

### Delete a record

```bash
curl -X DELETE http://localhost:12080/api/v1/books/1
```

This also deletes the records with a required reference to the book, such as its loans. The API does not ask first.

## Prevent lost changes

Two people can change the same record at the same time. To find out, send the `updated_at` that you got when you read the record:

```bash
curl -X PATCH http://localhost:12080/api/v1/books/1 --json '{"title": "Emma", "updated_at": 1798380640}'
```

If someone changed the book after you read it, the API saves nothing and answers with status 412:

```json
{"title":"Precondition Failed","status":412,"detail":"This book was changed after you opened it, so your changes weren't saved."}
```

Read the record again, and then decide what to send. Without `updated_at` in the request, the API saves your change over the other
one.

`updated_at` grows with every change, also when there are two changes in one second. For that reason it can be a few seconds ahead
of the clock. Use it to compare versions, and do not show it as an exact time.

## Errors

Errors have the same form, with the media type `application/problem+json` from RFC 9457. `detail` is a sentence that you can show
to a person:

```json
{"title":"Unprocessable Content","status":422,"detail":"Enter a title."}
```

| Status | When you get it |
|---|---|
| 401 | The app has accounts, and the request has no token or one that no longer works |
| 403 | The request came from another website, the account is disabled, or sign-up is closed |
| 404 | There is no such address or record, or the record belongs to someone else |
| 405 | The address does not take that method |
| 409 | An account with that email address exists already |
| 412 | The record changed after you read it |
| 413 | The request is larger than 1 MiB, or a file is too large. This answer is plain text |
| 422 | A value is missing, `null`, too long or not of the right type, or the API does not know the field |
| 429 | There were too many attempts. Wait for the number of seconds in the header `Retry-After`, if there is one |
| 500 | The app could not use its database or its files. Try again in a moment |

A field that the API does not know is an error, so a spelling mistake does not go unnoticed:

```json
{"title":"Unprocessable Content","status":422,"detail":"Check the field \"pages\". It is missing, unknown or not of the right type."}
```

To give a refusal of your own, use `fail youngblood.invalid("...")` in the resource's model. Pages, the API and assistants then
all give it.

## Sign in

An app without [accounts](accounts.md) needs no token. Everyone who can reach the app can use the whole API.

In an app with accounts, each request needs a token in the header `Authorization`. There are two kinds:

| Token | How to get it | How long it works |
|---|---|---|
| Session token | `POST /api/v1/sessions` with an email address and a password | 30 days, or until you sign out |
| Access token | The page `/connect` in the app | Until you revoke it there |

Use a session token in an app where a person signs in. Use an access token for a script, so that the script does not hold a
password.

```bash
curl http://localhost:12080/api/v1/sessions --json '{"email": "ada@example.com", "password": "correct horse battery"}'
```

```json
{"token":"fb70a4e20321...","user":{"id":1,"name":"Ada","email":"ada@example.com"}}
```

Send the token with each request:

```bash
curl http://localhost:12080/api/v1/books -H 'Authorization: Bearer fb70a4e20321...'
```

Each token gives the rights of the person that it belongs to. A request for the record of another person gets a 404. Keep tokens
as safe as passwords.

These endpoints are for accounts. An app without accounts has only the first:

| Request | What it does |
|---|---|
| `GET /api/v1/app` | Says whether the app has accounts, whether people can sign up, and what visitors can read. It needs no token |
| `POST /api/v1/users` | Creates an account from `name`, `email` and `password`, and answers with a session token |
| `POST /api/v1/sessions` | Signs in |
| `GET /api/v1/me` | Shows the person that the token belongs to |
| `DELETE /api/v1/session` | Signs out. This works only with a session token |

A password has at least 12 characters. After 10 wrong passwords for one account, sign-in gives a 429 for up to 15 minutes. See
[Security](security.md) for the other limits. There is no endpoint to reset a password. People do that at `/forgot-password` in
the browser.

If a resource has [`ANYONE_CAN_READ`](accounts.md) set to `true`, `GET` requests for it need no token.

## Live changes

`GET /api/v1/changes` stays open, and sends [server-sent
events](https://developer.mozilla.org/en-US/docs/Web/API/Server-sent_events) when records change:

```bash
curl -N http://localhost:12080/api/v1/changes
```

Add a book in the browser, and you see this:

```
event: ready
data: {}

event: changed
data: {"resource":"books"}
```

| Event | What to do |
|---|---|
| `ready` | Load what you show. This event comes first, each time that you connect |
| `changed` | Load the records of that resource again. The event does not contain the record |
| `signed_out` | Stop. The token does not work any more |

If the connection ends, connect again after a few seconds. The server does not repeat what you missed, so load everything again at
`ready`. The server looks for changes twice a second. It also sends a line at least every 20 seconds, so a connection that is
silent for longer is broken. One person can have 50 streams open. In an app with accounts, you hear only about records that you
can read, and the request needs a token.

On a page of the app itself, `new EventSource("/api/v1/changes")` is enough, because the browser sends the cookie.

## Use the API from another website

A browser lets only the app's own pages use its API. To let another website use it too, such as a separate frontend or a game,
list its address when you start the app:

```bash
BOOKSHELF_API_ORIGINS=https://game.example,http://localhost:5173 youngblood serve
```

- Write each address as the browser does: without a path, a slash at the end, capital letters or a default port such as `:443`.
- `http://` works only for `localhost` and `127.0.0.1`.
- You cannot allow every website. `*` is an error, and the app does not start.

The cookie of the app does not work from another website. If the app has accounts, sign in through the API and send the token:

```js
const api = "https://books.example/api/v1"

const answer = await fetch(`${api}/sessions`, {
  method: "POST",
  headers: { "Content-Type": "application/json" },
  body: JSON.stringify({ email, password }),
})
if (!answer.ok) throw new Error((await answer.json()).detail)
const { token } = await answer.json()

const headers = { Authorization: `Bearer ${token}` }
const { books } = await (await fetch(`${api}/books`, { headers })).json()
```

`EventSource` cannot send a token. If the app has accounts, read the live changes with `fetch`:

```js
const stream = await fetch(`${api}/changes`, { headers })
const reader = stream.body.pipeThrough(new TextDecoderStream()).getReader()
let text = ""
while (true) {
  const { value, done } = await reader.read()
  if (done) break
  text += value
  const events = text.split("\n\n")
  text = events.pop()
  for (const event of events) console.log(event)
}
```

The setting opens only the paths below `/api/`. Forms, the admin and `/mcp` still refuse other websites.

**List only websites that you trust.** Their pages see the passwords and tokens of the people who sign in there. An app without
accounts lets everyone who can reach it change its data, so the pages of a listed website can change it too.

This setting is for browsers. A program such as `curl` sends no origin, and works without it.

## Next

- [AI assistants](mcp.md): let an assistant work with the same records.
- [Native apps](native-apps.md): the iPhone, Mac and Android apps that use this API.
- [Files](files.md): upload and download files through the API.
