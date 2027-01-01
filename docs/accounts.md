# Accounts

A new app has no user accounts. This guide explains how to add them, who owns a record, and who can read it.

After reading this guide, you will know:

- What changes when you add accounts.
- How to make a resource that everyone can read.
- How to close sign-up and create accounts yourself.
- When an app can do without accounts.

## An app without accounts

Everyone who opens a new app can read and change everything in it. Only the [admin](admin.md) has a login of its own. The app
answers only on the computer that it runs on, so other people cannot reach it.

If you want accounts, add them before you generate resources. The resources that you generate later then have an owner for each
record. No command adds owners to a resource that you have.

## Add accounts

In the app's folder, run:

```bash
youngblood generate authentication
```

The command changes one word in `app.blood`, `has_accounts`, and tells you what is different. In an app that already has books, it
prints:

```
People must now sign in to use the app. They create an account at /sign-up.
To create all accounts yourself in the admin, start the app with BOOKSHELF_SIGN_UP=closed.

In resources that you generate from now on, each record belongs to the person who adds it.
These stay shared, because their records have no owner: books
Everyone who signs in can read and change them.
```

Start the server again. The app now has these pages:

| Address | What it is for |
|---|---|
| `/sign-up` | Create an account, with a name, an email address and a password of at least 12 characters |
| `/sign-in` | Sign in. A session lasts 30 days |
| `/forgot-password` | Get an email with a link to choose a new password |
| `/sessions` | See where you are signed in, and end a session |
| `/connect` | Make and revoke access tokens for assistants and scripts |

The API, the [native apps](native-apps.md) and [assistants](mcp.md) ask for an account too. The API takes the token of a session,
or an access token from `/connect`. An assistant needs an access token. [JSON API](api.md) explains both.

Youngblood does not check that an email address belongs to the person who signs up.

## Who owns a record

After you add accounts, generate a resource:

```bash
youngblood generate scaffold post title:text body:longtext
```

Each post has an `owner_id`, the person who added it. In the app, nobody else can see or change that post. If another person opens its
address, the app answers "That post doesn't exist."

This rule is in the model, `features/posts/posts.blood`. Each function takes the person who asks as `viewer`, and each query uses
`viewer.id`. The pages, the API and the tools all call these functions. Keep it that way when you change the code.

If an admin deletes a person, their records and files are deleted too.

There are no roles, teams or groups. If you need them, write the rule in the model yourself.

## Let everyone read a resource

To let people read posts without an account, change one line in `features/posts/posts.blood`:

```blood
pub const ANYONE_CAN_READ: bool = true
```

Start the server again. Everyone can now read all posts, on the pages, in the API and in the native apps. They can also open the
[files](files.md#who-can-open-a-file) in the posts. Only the person who added a post can change or delete it. Others get the answer
"Only the person who added this post can change it."

Visitors see no form to add a post, and get no [live updates](web-pages.md#live-updates).

For a resource from before the accounts, add a line below `menu:` in its `resource.blood` instead:

```blood
        visitors_can_read: true,
```

Visitors can then read these records, and everyone who signs in can still change them. The pages of such a resource also show
visitors the form to add a record. If a visitor sends it, the app asks them to sign in, and what they typed is lost.

A [page of your own](web-pages.md#add-a-page-of-your-own) also asks people to sign in, until its resource has
`visitors_can_read: true`.

## Close sign-up

By default, everyone who can reach the app can create an account. To stop this, start the app with this setting:

```bash
BOOKSHELF_SIGN_UP=closed youngblood serve
```

`/sign-up` then says "Sign-up is closed". The API and the native apps refuse new accounts too. People who have an account can
still sign in.

To create an account for somebody:

1. Open the [admin](admin.md), choose Users, and then Add user.
2. Enter the name and the email address. Leave the password empty.
3. Ask the person to open `/forgot-password` in the app. The link in the email lets them choose their own password.

This needs [email](email.md). Without it, enter a password in the admin and give it to the person.

## Forgotten passwords

The link in the email works once, for an hour. A new password ends all sessions of that person. Their access tokens keep working
until they revoke them at `/connect`.

The page gives the same answer for each address, so it does not show who has an account. A person can get one link every five
minutes.

Until you set a [mail server](email.md), the app sends no email. It writes the message to the folder `mail`, and the server prints
the name of the file.

## See and end your sessions

Each sign-in starts a session, in a browser or in a [native app](native-apps.md). To see your sessions, choose **Sessions** next to
your name, or open `/sessions`. The page shows when each session started and when it ends, and marks the current one. It does not
show which browser or app a session belongs to.

- **End** signs out that browser or app. Its next request needs a new sign-in.
- **End all other sessions** keeps only the current session.
- **Sign out** ends the current session.

A person sees and ends only their own sessions. The page does not list access tokens. Revoke those at `/connect`.

## Limits on attempts

The app limits how often somebody can try. Each count starts again after 15 minutes.

| What | Limit |
|---|---|
| Wrong passwords for one account from one network address | 10 |
| Wrong passwords for one account from all addresses together | 100 |
| Wrong passwords from one address, for any account | 50 |
| New accounts from one address | 20 |
| Password resets from one address | 20 |

A person who reaches a limit sees how long to wait. The admin can lift a limit on wrong passwords: see
[Unlock an account](admin.md#unlock-an-account).

The app knows network addresses only if it has a public address in `BOOKSHELF_URL`. Without one, only the limits for one account
count.

## Turn off an account

In the admin, open the person and set Is active to No. This ends their sessions, and their access tokens stop working. Their
records stay. At sign-in they see "This account is disabled. Ask whoever runs this app to turn it back on."

## An app without accounts on a public address

An app without accounts does not start with a public address in `BOOKSHELF_URL`:

```
error: Bookshelf has no user accounts. Anyone who can reach https://books.example could read, change and delete all data. Run
youngblood generate authentication. If a proxy already controls access, set BOOKSHELF_ACCESS=everyone instead.
```

If something in front of the app decides who gets in, such as the proxy of your company, set `BOOKSHELF_ACCESS=everyone`. The app
then starts, and prints a warning. It also cannot take [file uploads](files.md), because each file needs an owner.

[Security](security.md) explains what else changes with a public address.

## Sign in another way

Youngblood has sign-in with an email address and a password only. It has no sign-in with Google, passkeys or a second factor. All
of the framework uses the service `youngblood.accounts.Auth`, in [`lib/accounts/accounts.blood`](../lib/accounts/accounts.blood).
An app has no setting to replace it: for that, change `lib/run.blood` in a copy of Youngblood.

## Next

- [Admin](admin.md) shows and changes the records of all people.
- [File uploads](files.md) needs accounts, and works now that you have them.
- [Security](security.md) explains what is protected and what is not.
