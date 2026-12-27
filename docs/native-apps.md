# Native apps

Each new app has an iPhone app, a Mac app and an Android app in the folder `apps`. They show the same records as the web pages,
and get them through the app's [JSON API](api.md). This guide covers what the three share.

After reading this guide, you will know:

- How a resource gets into the native apps.
- How to change what they show.
- How the apps find the server.
- What they can do, and what they cannot do yet.

## Start one

Make a resource, and start the server:

```bash
youngblood generate scaffold book title:text author:text:optional
youngblood serve
```

Then run one of these in another terminal:

| App | Command | What you need | Guide |
|---|---|---|---|
| iPhone | `apps/ios/run` | A Mac with Xcode | [iPhone](iphone.md) |
| Mac | `apps/desktop/build-app` | A Mac with Apple silicon and macOS 15 | [Mac](mac.md) |
| Android | `apps/android/run` | A JDK, the Android SDK and its NDK | [Android](android.md) |

The app shows a list of books. You can add, change and delete them there. If you add a book in the browser, it also shows in the
native app.

`youngblood doctor` says which of these tools are missing on your computer.

## What is in the folder

| Folder | What is there |
|---|---|
| `apps/shared` | The resources that all three apps show |
| `apps/ios` | The iPhone app and its Xcode project |
| `apps/desktop` | The Mac app |
| `apps/android` | The Android app and its Gradle project |

The apps are written in Blood too. The Blood code describes each screen, such as a list with a button **New**. SwiftUI shows it on
the iPhone, and Jetpack Compose on Android, with the phone's own controls. Blood draws the screens of the Mac app itself. You
write no Swift or Kotlin, unless you want [a view of your own](native-views.md).

`apps` is separate from the server, so the server builds without the code of the native apps. `youngblood generate scaffold`
checks both.

## How a resource gets into the apps

`youngblood generate scaffold` writes a description of the resource to `apps/shared/books.blood`:

```blood
pub fn books() -> youngblood.client.Resource {
    youngblood.client.Resource {
        path: "books", one: "book", label: "Books", title: "title",
        fields: [
            youngblood.client.Field { column: "title", label: "Title", kind: .Text },
            youngblood.client.Field { column: "author", label: "Author", kind: .Text, is_optional: true },
        ],
    }
}
```

It also adds `books(),` to the list in `apps/shared/app.blood`. Build the native apps again to see the new resource.

You can edit these files:

- To change the name of the resource or a field in the apps, change its `label`.
- To change the name of a record in lists, change `title` to another text column.
- To change the order of the resources, move the lines in `apps/shared/app.blood`. The phones show the first four at the bottom of
  the screen, and the others under **More**.
- To change the order of the fields, move the lines in `fields`.
- To hide an optional field, remove its line. The API still sends it, and the apps ignore it.

### Add a field later

If you add a column to an existing resource, do the server first:

1. Add the column with a migration, and add it to the model and the API. See [Resources](resources.md).
2. Add a line for the column to `fields` in `apps/shared/books.blood`.
3. Run `blood check` in the folder `apps`.
4. Build the native apps again.

`kind` is `.Text`, `.LongText`, `.Number`, `.Flag`, `.Time`, `.File` or `.Reference { path: "authors" }`.

Every column in `fields` has to be in the JSON of the API. If one is missing, the app shows this in place of the list:

```
The server gave an answer this app doesn't understand. They may be different versions.
```

For this reason, put a new server online before you give people a new native app. Keep old columns in the API while people still
use an older native app.

## How the apps find the server

Each app has one server address, which you set when you build it. At first that is `http://localhost:12080`, the server on your
own computer.

| App | Where `SERVER` is | For one build |
|---|---|---|
| iPhone | The build settings of the Xcode project | `apps/ios/run SERVER=https://bookshelf.example` |
| Mac | `apps/desktop/main.blood` | Set `BOOKSHELF_SERVER` when you start the app from a terminal |
| Android | The line `val server` in `apps/android/app/build.gradle.kts` | `apps/android/run -Pserver=https://bookshelf.example` |

If your server uses another port, set the same port for the phone scripts:

```bash
BOOKSHELF_PORT=3000 youngblood serve
BOOKSHELF_PORT=3000 apps/ios/run
```

`run` always sets the address itself. It uses `localhost`, unless you give another address as above.

An address must start with `https://`. Plain `http://` works only for `localhost` and `127.0.0.1`, because passwords go over this
connection. To use an app on a phone away from your computer, [deploy](deploy.md) the server first.

## Accounts

The app asks the server if it has [accounts](accounts.md):

- **Without accounts,** the app opens the first resource. Everyone who can reach the server can change everything.
- **With accounts,** the app asks the person to sign in or to create an account. It keeps the session, encrypted, for up to 30
  days.
- **With a resource that everyone can read,** the app also offers **Look around without signing in**. Visitors can read that
  resource only.

You do not have to build the apps again after `youngblood generate authentication`.

## Changes from elsewhere

While an app is open, it listens to the [live changes](api.md#live-changes) of the server, and loads records again when they
change. If the connection ends, it tries again after about five seconds. A phone app stops listening in the background, and loads
everything again when the person comes back.

If someone else changes a record while you edit it, **Save** shows this message:

```
This book was changed somewhere else after you opened it. Save again to keep your changes, or cancel to see the others.
```

## What the apps cannot do yet

- Open or upload files. They show that a record has a file, and people use the web app for the rest. A new record with a required
  file has to come from the web app.
- Work without a connection. If the server does not answer, a form keeps what you typed, but the app does not store records.
- Search a list, or load it in parts. The apps load every record.
- Reset a password. People do that in the browser.
- Send notifications.
- Show pages that you wrote for the web, such as a game.

## How this has been tested

The code that the three apps share has tests that draw the screens without a window. They run with `bin/check` in the repository
of Youngblood. The iPhone app has been used in the simulator, and the Android app in an emulator. Nobody has recorded a test on a
real phone. The Mac app has been built on a Mac, but there is no record of a test of its window. The guide of each app says more.

## Next

- [iPhone](iphone.md), [Mac](mac.md) or [Android](android.md): build and start one of the apps.
- [Views of your own](native-views.md): show a map or stars on a record's page.
