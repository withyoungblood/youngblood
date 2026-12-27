# Mac app

The folder `apps/desktop` has a Mac app. One window shows the resources, the records and the open record next to each other, and
you can do everything with the keyboard.

After reading this guide, you will know:

- How to build the app and open it.
- Which keys it has.
- How to use it with a server on another computer.

[Native apps](native-apps.md) explains what the app shows.

## Build it and open it

You need:

- A Mac with Apple silicon and macOS 15 or later.
- The Xcode Command Line Tools 16.3 or later. Xcode itself is not necessary. `xcode-select --install` installs the tools.
- Blood, which the installer of Youngblood also installs.

Start the server:

```bash
youngblood serve
```

Then run this in another terminal:

```bash
apps/desktop/build-app
open "apps/desktop/build/Bookshelf.app"
```

`build-app` prints `Made` and the full path of the app. After a change in `apps/shared` or `apps/desktop`, quit the app and run
both commands again.

## Use the keyboard

| Key | What it does |
|---|---|
| Up, Down | Selects a record |
| Command-1 to Command-9 | Opens a resource |
| Command-N | Starts a new record |
| Command-E | Edits the selected record |
| Command-S | Saves the form |
| Command-Backspace | Deletes the selected record, after a question |
| Command-R | Loads the records again |
| Escape | Closes the form or the question |

The menu bar does not have New, Save and Delete yet. If you close the window while a form has changes, the app asks first.

## Use another server

The address of the server is at the top of `apps/desktop/main.blood`:

```blood
const SERVER: str = "http://localhost:12080"
```

When the server has an address of its own, change this line and build the app again. The address has to start with `https://`,
unless the server is on the same Mac.

To try another address without a new build, start the program inside the app from a terminal:

```bash
BOOKSHELF_SERVER=https://bookshelf.example apps/desktop/build/Bookshelf.app/Contents/MacOS/bookshelf
```

If the address is not safe or not valid, the app does not open, and prints this:

```
error: BOOKSHELF_SERVER must look like https://app.example. Plain http works only for this computer.
```

You see the same message if the address in `main.blood` is wrong.

## Give it to other people

`build-app` signs the app for your own Mac only. To give it to other people, you need an Apple developer account. Sign the app
with your certificate, and let Apple check it
([notarization](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)). Youngblood has
no command for this.

Before you do, change `CFBundleIdentifier` in `apps/desktop/Info.plist` from `local.bookshelf.desktop` to a name under your own
domain. The version is in the same file.

## Good to know

- Blood draws the window itself, so it does not look like other Mac apps everywhere. [Views of your own](native-views.md) do not
  show here. The fields do.
- The session is in the Keychain. It is still there after you quit the app.
- For the limits that all native apps have, see [What the apps cannot do yet](native-apps.md#what-the-apps-cannot-do-yet).

## How this has been tested

GitHub built the app on a Mac and checked its signature on 26 December 2026. The "Native apps"
[workflow](../.github/workflows/native-apps.yml) does that when someone starts it. The code changed after that build. Tests on
Linux check the shortcuts and draw the screens without a window.

There is no record of a test in which a person used the window. [`TESTING.md`](../examples/kitchen_sink/TESTING.md#mac-app) of the
kitchen sink lists what to try.

## Next

- [Native apps](native-apps.md): change what the app shows.
- [Deploy](deploy.md): give the server an `https` address.
