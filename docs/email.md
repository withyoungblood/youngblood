# Email

An app can send email in plain text. In development, it writes each message to a file, so you can read the message and nobody gets
it.

After reading this guide, you will know:

- How to send a message and where to find it in development.
- How to connect the app to a mail provider.
- What occurs when a message cannot be delivered.
- How to deliver messages in a way of your own.

## Send a message

Call `youngblood.mail.send` in any function that has the database, such as `create_book` in `features/books/books.blood`:

```blood
youngblood.mail.send(youngblood.mail.Email { to: "ada@example.com", subject: "Hello", text: "Your book is due." })?
```

The message goes into the [job queue](jobs.md), so the page does not wait for the mail server. In a transaction, the message is
sent only if the transaction is committed.

`send` refuses an address that is not valid. The subject must be one line of up to 200 characters. A message has one recipient and
no attachments, and its text is not HTML.

## Read messages in development

Without a mail server in the settings, the app writes each message to a new file in the folder `mail`. The server prints where:

```
mail for ada@example.com was written to mail/20261227-140831-1.txt, and not sent
```

```
From: app@localhost
To: ada@example.com
Subject: Hello

Your book is due.
```

Git ignores the folder. Only you can open the files, because a message can have a link in it that signs someone in.

In an app with [accounts](accounts.md), you can try this with `/forgot-password`. Enter the address of an account, and open the
link from the file.

## Use a mail provider

A mail provider sends the messages for you. It gives you a host, a user name and a password. Set them as environment variables
where the app runs:

```bash
BOOKSHELF_SMTP_HOST=smtp.example.com
BOOKSHELF_SMTP_USER=books
BOOKSHELF_SMTP_PASSWORD=...
BOOKSHELF_MAIL_FROM=books@example.com
```

`BOOKSHELF_MAIL_FROM` is the sender's address. Most providers accept only an address or a domain that you registered with them. If
the server needs no password, leave out the user and the password.

The port is 587, unless you set `BOOKSHELF_SMTP_PORT`. On port 465, the connection is encrypted from the start. On all other
ports, the app asks for encryption with STARTTLS.

The app always encrypts the connection to a provider. It sends nothing if:

- The server does not offer encryption.
- The server's certificate is not valid for the host.
- The server does not support TLS 1.3.

The computer needs a list of certificate authorities, such as the package `ca-certificates`. The image that
[`youngblood deploy`](deploy.md) makes has one. The app does not read `SSL_CERT_FILE`.

For an app on a server, put these settings in `config/deploy.yml`. [Deploying](deploy.md#send-email-from-the-server) shows how to
keep the password out of Git.

Sending through a provider was tested with a mail server on the same computer, on port 465 and with STARTTLS. We have no record of
a test with a real provider.

## Use a mail server on the same computer

If a mail server such as Postfix runs on the computer of the app, set only its port and the sender:

```bash
BOOKSHELF_SMTP_PORT=25
BOOKSHELF_MAIL_FROM=books@example.com
```

This connection is not encrypted, because it does not leave the computer. A program such as Mailpit, which catches messages and
shows them, works in the same way with its own port.

In a container, "the same computer" is the container. Use `BOOKSHELF_SMTP_HOST` there.

## When a message is not delivered

The app tries again later, as with every [job that fails](jobs.md#when-a-job-fails). The server prints the reason:

```
error: job youngblood.email (12) failed and will be tried again: Could not reach a mail server on port 12190 of this computer.
```

If the mail server refuses the message for good, with a code in the 500s, the job fails immediately. Find these jobs at `/admin`,
and select "Run again" when the problem is corrected. The password is never in the log or in the reason.

A message can arrive twice if the app stops at the wrong moment. If the provider accepts a message and cannot deliver it, only the
provider knows. Look for such messages at the provider.

## Deliver in a way of your own

`youngblood.mail.Mailer` is the service that delivers a message. To deliver in another way, such as through a provider's web API,
write a layer for it. This one only prints each message, and shows the form. Put it in a new file `mailer.blood` in the app's
folder:

```blood
/// Delivers email for this app.
namespace bookshelf

pub layer PrintMail: youngblood.mail.Mailer needs { std.sys.Stdio } {
    fn deliver(email: youngblood.mail.Email) fails { youngblood.mail.Undelivered } {
        std.sys.Stdio.write_out("To ${email.to}: ${email.subject}\n${email.text}\n") catch {
            _ => fail youngblood.mail.Undelivered { reason: "Cannot write the message.", is_final: false },
        }
    }
}
```

In `main.blood`, replace `youngblood.mail.FromSettings(settings.mail.clone())` with `PrintMail`. All messages then go through your
layer, also those for a forgotten password.

If delivery fails, use `Undelivered`. Set `is_final: true` if another attempt cannot help. Do not put a password in `reason`,
because the log and the admin show it. With a layer of your own, the app does not use the `BOOKSHELF_SMTP_...` settings.

## Next

- [Background jobs](jobs.md): send a message when a record changes, or every day.
- [Settings](settings.md#email): all email settings.
