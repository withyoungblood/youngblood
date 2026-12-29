# Security

This page says what Youngblood protects, and what it does not. Read it before you let other people use an app.

After reading this guide, you will know:

- The limits that matter before an app goes online.
- How sign-in, sessions and records are protected.
- What browsers and other websites can do.
- What you have to do yourself.

## Before you go online

**Blood's own cryptography and TLS are unaudited, and its website advises against using them in production.** No independent
expert has checked them. Until that changes, use Youngblood for local and private apps.

This affects an app in these places:

- Blood's cryptography hashes passwords and tokens.
- Blood's TLS encrypts the connections to a [mail provider](email.md#use-a-mail-provider), and to a [database](databases.md) on
  another computer.
- With [`youngblood deploy`](deploy.md), Kamal's proxy encrypts the connection to visitors, and not Blood.

Youngblood itself is new as well. We have no record of an independent security review of it.

## Without accounts, everyone can change everything

A new app has no accounts. Everyone who can open it can read, change and delete all records. That is safe only while the app stays
on your own computer, so the app protects that:

- It accepts connections only from its own computer.
- It refuses to start with a public address in `BOOKSHELF_URL`, unless you also set `BOOKSHELF_ACCESS=everyone`.
- It refuses a request for another host name, and one that came through a proxy or a tunnel.

The admin has its own sign-in, also in an app without accounts. Before other people use the app, run
[`youngblood generate authentication`](accounts.md).

## Whose records are private

In an app with accounts, each record of a resource that you generate belongs to the person who adds it. The generated code looks
for the owner in each query. Another person gets the same answer as for a record that does not exist. This applies to pages, the
API, the native apps and assistants.

There are exceptions:

- Resources from before you added accounts have no owner. Everyone who signs in can read and change them.
- With `ANYONE_CAN_READ: bool = true`, everyone can read the resource without an account. That includes the files in its records.
- [Admins](admin.md) see and change the records of all people. They cannot see passwords or tokens, and cannot open uploaded
  files.
- The [console](console.md), and everyone who can read the database file, reach everything.
- Everyone can read the files in the folder [`public`](web-pages.md).

The rule is in your own code. If you change a query, keep the part with the owner. Two people in a [test](testing.md) show whether
it still works.

## Passwords and sessions

| What | How it is protected |
|---|---|
| Passwords | 12 characters or more. Stored as an Argon2id hash with a salt of its own (19 MiB, 2 passes) |
| Sessions | A random token of 32 bytes. The database has only its SHA-256 hash. A session ends after 30 days, or when the person signs out or ends it at `/sessions` |
| Admin sessions | The same, with accounts of their own. They end after 12 hours |
| Access tokens | For assistants and scripts. Shown once, and stored as a hash. They work until someone revokes them at `/connect` |
| Password reset | The link works once, for one hour. A person gets at most one link every five minutes |

The session cookie has `HttpOnly` and `SameSite=Lax`, so scripts in a page cannot read it. With an address in `BOOKSHELF_URL`, it
also has `Secure`, and browsers send it only over HTTPS.

A person can [see and end their sessions](accounts.md#see-and-end-your-sessions). A password reset ends all sessions of the
person. If an admin changes the password or disables the account, that ends them too. A disabled account's access tokens stop
working. After a change of password, access tokens keep working until someone deletes them.

Sign-in and `/forgot-password` do not tell a stranger whether an account exists. Sign-up does, because it has to say that an email
address is taken.

## Limits on attempts

With a public address, the app counts attempts for 15 minutes. Over the limit, it answers with status 429 and says when to try
again.

| What | Limit in 15 minutes |
|---|---|
| Wrong passwords for one account, from one address | 10 |
| Wrong passwords for one account, from anywhere | 100 |
| Wrong passwords from one address, for all accounts | 50 |
| New accounts from one address | 20 |
| Requests for a password reset from one address | 20 |

The sign-in limits apply to the admin too, with a count of its own. Without a public address, the app does not know the visitor's
address. Only the two limits for one account then apply.

The address is the last one in the header `X-Forwarded-For`, which the proxy adds. If you put another proxy or a content delivery
network in front of Kamal's proxy, the app sees the address of that one. All visitors then share the limits. An IPv6 address
counts as its first half.

Someone can lock an account for up to 15 minutes with 100 wrong passwords. A password reset ends the lock.

Other requests have no limit. A person who is signed in can send as many as the server can answer.

## Forms and other websites

The app accepts a form only if the browser says that it comes from the app's own address. This stops another website that sends a
form in the name of a person who is signed in. The API has the same check for requests with the session cookie.

Other websites cannot use the app from a browser. With [`BOOKSHELF_API_ORIGINS`](api.md), you can let the pages of a website use
the JSON API. List only websites that you trust. The session cookie does not work for them, so people sign in there with their
password, and the website's code can read it.

An AI assistant at `/mcp` needs an access token. It can add and change the records of the person who made the token, but cannot
delete them. See [AI assistants](mcp.md).

## What pages can load and run

Each answer has a `Content-Security-Policy`, which tells the browser what the page may do:

- Pages load styles and pictures from the app only, and nothing from other websites.
- Pages with [live updates](web-pages.md), `/connect` and the API documentation run one script file of Youngblood's. Other pages run no
  scripts.
- Only a page with [`runs_wasm`](games.md) can run your own scripts. They have to be in files in `public`.
- Another website cannot show the app in a frame.

The text of records is escaped in pages, so HTML in a book's title is shown as text.

With a public address, the app sends `Strict-Transport-Security`. Browsers then use only HTTPS for that address, for one year
after each visit. The site has to keep HTTPS for that time. Subdomains are not affected.

## Uploaded files

Only people with an account can upload [files](files.md).

- PNG, JPEG, GIF and WebP images, PDFs and plain text are accepted. The app looks at the content, and does not trust the name.
- Each file can be up to 10 MB, unless you change `max_file_bytes` in `app.blood`.
- Images open in the browser. Other files are always downloaded.
- The app does not look for viruses. Do not trust a PDF from a person that you do not know.
- There is no limit on the number of files or on the space that a person uses.

The app holds an upload in memory until it has arrived. It checks who sends it before it reads a large one.

## Data on the server

The app creates the SQLite file, the folder for uploads and the files in `mail` so that only its own user can open them. In the
container, it does not run as `root`.

The data is not encrypted on the disk. Everyone with access to the server or to a [backup](deploy.md#back-up-the-app) can read it.
If you need encryption, use an encrypted disk.

## Known limits

- Blood's cryptography and TLS are unaudited.
- There is no second step at sign-in, such as a code from a phone, and no sign-in with another service.
- Sign-up does not check that the email address belongs to the person.
- The app does not check if a password is on a list of leaked passwords.
- Access tokens do not expire, and each one can do what its owner can do through the API.
- The [page of sessions](accounts.md#see-and-end-your-sessions) does not show which browser or app a session belongs to.
- People have no page to delete their account. An admin can do that.
- The admin's log says which fields changed, and not their values. The app does not record who signed in.
- Nothing makes backups until you run [`youngblood backup setup`](backups.md), which is only for SQLite.

## A list for the first day online

1. Read [the first section](#before-you-go-online), and decide if the app is private enough.
2. Add [accounts](accounts.md). If only people that you know may use the app, set `BOOKSHELF_SIGN_UP=closed`.
3. Look at each resource from before you added accounts, because everyone who signs in shares it.
4. Set a [mail provider](email.md#use-a-mail-provider), so that people can reset their passwords.
5. Start the [backup](backups.md), or [make one yourself](deploy.md#back-up-the-app), and restore it on another computer.
6. Keep passwords out of Git. `.kamal/secrets` and `config/database.yml` are in Git.
7. Update the server's system, and run [`youngblood update`](updating.md) when a new version comes out.

## Next

- [Accounts](accounts.md): sign-up, sign-in and records that belong to people.
- [Deploy an app](deploy.md): put the app on a server.
