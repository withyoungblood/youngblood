# What is supported

This page lists the computers, phones and databases that Youngblood works with, and what it cannot do yet.

Youngblood is new. Expect changes between versions. The cryptography and TLS in Blood are not audited, and Blood's website advises
against their use in production. Until that changes, use Youngblood for local and private apps. [Security](security.md) has the details.

## Computers, phones and databases

| Part | What is supported |
|---|---|
| Your computer, and the server | macOS on Apple silicon, and Linux on x86-64 and ARM |
| [Database](databases.md) | SQLite, PostgreSQL, and MySQL 8.0.19 or later |
| [iPhone app](iphone.md) | iOS 17.4 and later, shown with SwiftUI. To build it, you need a Mac with Xcode |
| [Mac app](mac.md) | Apple silicon with macOS 15, drawn by Blood |
| [Android app](android.md) | Android 9 and later on ARM, shown with Jetpack Compose. To build it, you need a JDK, the Android SDK and its NDK |

There is no version for Windows, for Macs with an Intel processor, or for MariaDB.

## Known limits

- The server accepts connections only from its own computer. To give it a public address, use [`youngblood deploy`](deploy.md), or put
  an HTTPS proxy in front of it.
- Email is plain text. It goes out through a mail provider, or a mail server on the same computer. Without one, the app writes messages to a
  folder. See [Email](email.md).
- [File uploads](files.md) need accounts. The native apps show which records have a file, but cannot open or upload one.
- The lists that a scaffold makes show all records, without pages or a search field. The [admin](admin.md) has both.
- [Assistants](mcp.md) can list, search, add and change records, but cannot delete them.
- An SQLite app on a server has a [backup](backups.md) only after `youngblood backup setup`. For PostgreSQL and
  MySQL, nothing makes backups.

## What has been tested

- The iPhone app is tested in the simulator and the Android app in an emulator, not on real phones.
- The screens of the Mac app are tested without opening its window.
- `youngblood deploy` is tested with a container in place of the server. We have no record of a deploy to a real server.
- Youngblood is tried with PostgreSQL 16 and MySQL 8.0.46.
