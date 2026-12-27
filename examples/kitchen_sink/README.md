# Kitchen sink

An example app that uses everything [Youngblood](../../README.md) can do. You run it with a script in Youngblood's repository.
You don't need the `youngblood` command for it.

## Run it on a Mac

1. Install what it needs:
   - Xcode Command Line Tools, with `xcode-select --install`. They include Clang and Python.
   - [Blood](https://blood-lang.org) 0.0.23. In a new terminal, `blood --version` should print that number.
2. Go to the top folder of your clone of Youngblood. It is the one that contains `bin` and `examples`, and not this folder:

   ```bash
   cd path/to/youngblood
   ```

3. Start the app, and leave this terminal open. The first time takes about a minute.

   ```bash
   bin/kitchen-sink start
   ```

4. Open the app at http://localhost:12080, and sign in as `ada@example.com` with the password `kitchen sink password`. This
   account has sample data.
5. Open the admin at http://localhost:12080/admin, and sign in as `admin@example.com`. Its password is in the terminal, under
   **Admin**, and is a new one each time you start the app. You don't need to create an admin.
6. To try the Mac app, open a second terminal, go to the same folder, and run the command below. It takes Apple silicon,
   macOS 15 and version 16.3 of the Command Line Tools. Sign in as Ada there too.

   ```bash
   bin/kitchen-sink mac
   ```

Press Ctrl-C in the first terminal to stop. What you added is still there the next time, unless you run
`bin/kitchen-sink start --fresh`.

`bin/kitchen-sink iphone` opens the iPhone app in the simulator, which takes Xcode. `bin/kitchen-sink android` opens the Android
app in an emulator, which takes the Android SDK and NDK. [TESTING.md](TESTING.md) lists what to try in each client.

| Address | What is there |
|---|---|
| http://localhost:12080 | The app. Sign in as Ada, or as `grace@example.com` with the same password, who has none of Ada's records |
| http://localhost:12080/admin | The admin, for `admin@example.com` only |
| http://localhost:12080/api/v1/docs | The JSON API, with a form that sends real requests |
| http://localhost:12080/connect | Access tokens, and how to connect an AI assistant |

## What every app's README says

This is for an app of your own. In this example, use the commands above.

### Native apps

`apps/` is for the iPhone, Mac and Android apps, which are in Blood too and use the JSON API of this server. Each has a
folder there. `apps/shared` says which resources they all show, and `generate scaffold` adds each new one to it.

`apps/desktop` is the Mac app. On a Mac with Apple silicon and macOS 15, start the server and then run:

```bash
apps/desktop/build-app
open "apps/desktop/build/Kitchen sink.app"
```

The app is signed for that Mac only. Change `SERVER` in `apps/desktop/main.blood` when the server gets an address of its own.

`apps/android` is the Android app. It needs a JDK, the Android SDK in `ANDROID_HOME` and its NDK. Start the server, and an emulator or a phone with USB
debugging. Then this builds the app and starts it there:

```bash
apps/android/run
```

It has native screens: the Blood code describes them, and Jetpack Compose shows them. You write no Kotlin for them, unless
you want a view of your own. The app is built for ARM only, which all recent phones and the emulator on a Mac with Apple silicon use.

`apps/ios` is the iPhone app, for iOS 17.4 and later. On a Mac with Xcode, start the server and then run this. It builds the app and
starts it in the iPhone simulator:

```bash
apps/ios/run
```

To put it on your own iPhone, open `apps/ios/KitchenSink.xcodeproj`, choose your team under Signing & Capabilities, and set `SERVER` in
the build settings to your server's `https` address. Replace `com.example` in the bundle identifier with your own domain before
you publish the app.

The iPhone app's screens are described in Blood and shown with Apple's own controls. You write no Swift for them, unless you want a
view of your own. Blood can draw the screens itself instead:

```bash
apps/ios/run NATIVE_SCREENS=NO
```

To keep it that way, change `NATIVE_SCREENS` in the build settings.

### A view of your own

A record's page can show views that you write yourself, such as a map. Say so in the resource's file in `apps/shared`, below its `title`.
`columns` are the fields that the view gets:

```
        views: [youngblood.client.NativeView { name: "map", label: "Where it is", columns: ["latitude", "longitude"] }],
```

For the iPhone, write the view in SwiftUI, in a new file such as `apps/ios/App/PlaceMap.swift`. Xcode finds it there by itself:

```swift
import MapKit
import SwiftUI

struct PlaceMap: View {
    let latitude, longitude: Double

    var body: some View {
        let place = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        let region = MKCoordinateRegion(center: place, latitudinalMeters: 1_000, longitudinalMeters: 1_000)
        Map(position: .constant(.region(region)), interactionModes: []) { Marker("", coordinate: place) }
            .frame(height: 200)
    }
}
```

Then give it its name in `apps/ios/App/Views.swift`, in place of the `[:]`:

```swift
        [
            "map": { AnyView(PlaceMap(latitude: Double($0.text("latitude") ?? "") ?? 0, longitude: Double($0.text("longitude") ?? "") ?? 0)) },
        ]
```

For Android, write the view in Jetpack Compose. Make a new file next to `MainActivity.kt`, which is below `apps/android/app/src/main/java`,
and start it with the same `package` line. Compose has no map of its own, so this one, `Stars.kt`, shows a column `rating` instead:

```kotlin
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable

@Composable
fun Stars(rating: Long) {
    Text("★".repeat(rating.toInt().coerceIn(0, 5)), color = MaterialTheme.colorScheme.primary)
}
```

Then give it its name in `MainActivity.kt`, where this line is a comment:

```kotlin
        "stars" to { Stars(it.number("rating") ?: 0) },
```

`text`, `number` and `flag` give a column's value, or nil (null in Kotlin) if it is empty. Numbers are whole, so the map's two columns are texts. A time is a
number, in Unix seconds. An app without a view of that name shows the values as text. The screens that Blood draws
itself, such as the Mac app's, only show the fields.

### Add a resource

```bash
youngblood generate scaffold book title:text author:text:optional
```

This writes the table, pages, JSON endpoints, assistant tools, admin entry and a test into `features/books/`, and a
description for the apps into `apps/shared`. Each resource has a folder in `features/`. The code is yours to edit. Stop the
server before you start it again with the new resource.

A new app has no accounts. Everyone who opens it can read and change every record, which is safe because the app only answers
on the computer that it runs on.

### Add accounts

```bash
youngblood generate authentication
```

People then sign in, and records of the resources you generate after this belong to the person who adds them. To let everyone
read one of those resources without signing in, change `ANYONE_CAN_READ` to `true` in its model, such as
`features/books/books.blood`. That covers its pages, the API, the native apps and the files in its records, and only the
person who added a record can change it.

Resources from before have records without an owner, so everyone who signs in shares them. Assistants and scripts need an access
token from `/connect` from then on.

### Run something in the background

```bash
youngblood generate job send_reminder
```

Write the work in `background/send_reminder.blood`, which also says how to queue it. The server runs it, and tries again
if it fails. Jobs that keep failing are at `/admin`.

### Change a table

```bash
youngblood generate migration add_finished_to_books
```

Write the SQL in the new constant at the end of `app.blood`. The server runs new migrations when it starts.

### Put it online

```bash
youngblood deploy
```

This puts the app on a Linux server, with [Kamal](https://kamal-deploy.org). The first time, it asks for the server and the domain, and
writes them to `config/deploy.yml`. The passwords come from `.kamal/secrets`. `youngblood deploy --help` says what you need.

In an app with accounts, this makes an admin on the server and prints its password:

```bash
kamal app exec --reuse "kitchen_sink create-admin you@example.com"
```

### Settings

`config/database.yml` says which database the app uses in development and in production. The rest are environment variables:

| Variable | Meaning |
|---|---|
| `KITCHEN_SINK_PORT` | The port, normally 12080. Only this computer can connect to it |
| `KITCHEN_SINK_BIND` | The address to listen on, normally `127.0.0.1`. In a container it is `0.0.0.0`, and then `KITCHEN_SINK_URL` is required |
| `KITCHEN_SINK_ENV` | The section of `config/database.yml` to use, normally `development` |
| `KITCHEN_SINK_DB` | The database file, instead of the one in `config/database.yml` |
| `KITCHEN_SINK_FILES` | The folder for uploaded files, normally `kitchen_sink.db-files`. Back it up together with the database |
| `KITCHEN_SINK_PUBLIC` | The folder for static files, normally `public` |
| `KITCHEN_SINK_URL` | The public address when an HTTPS proxy is in front, such as `https://kitchen_sink.example` |
| `KITCHEN_SINK_SIGN_UP` | `closed` stops visitors from creating accounts |
| `KITCHEN_SINK_ACCESS` | `everyone` lets an app without accounts have a public address, when something in front of it decides who gets in |
| `KITCHEN_SINK_API_ORIGINS` | Other websites whose pages may use the JSON API, separated by commas, such as `https://game.example,http://localhost:5173`. Normally none |
| `KITCHEN_SINK_SMTP_PORT` | The port of a mail server on this computer. Without it, mail is written to the folder `mail` |
| `KITCHEN_SINK_SMTP_HOST` | A mail server on another computer, such as `smtp.example.com`. The port is then 587, unless `KITCHEN_SINK_SMTP_PORT` is set. The connection is always encrypted |
| `KITCHEN_SINK_SMTP_USER`, `KITCHEN_SINK_SMTP_PASSWORD` | The account at that mail server |
| `KITCHEN_SINK_MAIL_FROM` | The address that mail comes from. Required to send mail |

Blood's own cryptography and TLS are unaudited, and its website advises against using them in production. Use this app
locally or privately until that changes.
