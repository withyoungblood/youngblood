# iPhone app

The folder `apps/ios` has an iPhone app for iOS 17.4 and later. It shows the resources of your app with Apple's own controls.

After reading this guide, you will know:

- How to start the app in the simulator.
- How to put it on your own iPhone.
- What to change before you publish it.

[Native apps](native-apps.md) explains what the app shows and how it finds the server.

## Start it in the simulator

You need:

- A Mac with Apple silicon.
- Xcode, with an iPhone simulator. If there is none, add one in the settings of Xcode, under **Components**.
- Blood, which the installer of Youngblood also installs.

Start the server:

```bash
youngblood serve
```

Then run this in another terminal:

```bash
apps/ios/run
```

The script builds the app, opens the simulator and starts the app there. At the end it prints `Started Bookshelf.` It uses the
simulator that is open, or else the first iPhone that Xcode has.

After a change in `apps/shared` or `apps/ios`, run it again.

## Put it on your own iPhone

An iPhone cannot reach `localhost` on your Mac, and the app accepts only `https` addresses for other computers. So
[deploy](deploy.md) the server first.

1. Open `apps/ios/Bookshelf.xcodeproj` in Xcode.
2. Select the target **Bookshelf**. Under **Signing & Capabilities**, choose your team.
3. Change the bundle identifier from `com.example.bookshelf` to a name under your own domain.
4. Under **Build Settings**, set `SERVER` to the address of your server, such as `https://bookshelf.example`.
5. Connect the iPhone, select it at the top of the window, and choose **Product > Run**.

In an app from an older version of Youngblood, the last lines of `run` have the first bundle identifier. Change it there too.

If `SERVER` still starts with `http:`, Xcode shows a warning when you build for an iPhone.

## Before you publish it

- Add an app icon. The project has none.
- Set the version under **General**. It starts at 0.1.
- Look at the privacy questions of the App Store. The app sends what people type to your server.

Youngblood has no command that sends the app to the App Store. Use **Product > Archive** in Xcode.

## Files in the folder

| File | What it is |
|---|---|
| `run` | Builds the app and starts it in the simulator |
| `build-blood` | Compiles the Blood code. Xcode runs it by itself |
| `Bookshelf.xcodeproj` | The Xcode project, with the settings |
| `main.blood` | Connects the app to `apps/shared` |
| `App/Views.swift` | A list of [your own SwiftUI views](native-views.md) |
| `App/App.m`, `App/Keychain.m`, `App/Metal.m` | Load the code of Youngblood and Blood. You do not have to change them |
| `Info.plist` | The other settings of the app |

`run` passes its arguments to `xcodebuild`, so you can change a setting for one build:

```bash
apps/ios/run SERVER=https://bookshelf.example
```

`youngblood update` also brings `build-blood` and the Xcode project up to date. It keeps the settings that you normally change in
Xcode. If you changed something else in one of these files, the update leaves that file as it is.

## Let Blood draw the screens

SwiftUI shows the screens. Blood can draw them itself instead:

```bash
apps/ios/run NATIVE_SCREENS=NO
```

To keep it that way, change `NATIVE_SCREENS` to `NO` in the build settings. The app then shows the fields of a record, without
[views of your own](native-views.md).

## Good to know

- The app is for iPhones only. It has no version for the iPad.
- It stays upright, and always uses dark colours.
- The session is in the Keychain. It is still there after the person closes the app.
- For the limits that all native apps have, see [What the apps cannot do yet](native-apps.md#what-the-apps-cannot-do-yet).

## How this has been tested

[`bin/test-iphone`](../bin/test-iphone) makes a new app and uses it in the simulator as a person does. It creates an account,
adds, changes and deletes a book, looks for changes from elsewhere, and signs out. It also builds the app with
`NATIVE_SCREENS=NO`, and checks that it starts. It last passed on GitHub on 27 December 2026. Small changes to the shared code
came after that run.

Nobody has recorded a test on a real iPhone, with VoiceOver, of a Release build or of a version for the App Store.

## Next

- [Views of your own](native-views.md): show something of your own with SwiftUI.
- [Deploy](deploy.md): give the server an `https` address.
