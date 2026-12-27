# Android app

The folder `apps/android` has an app for Android 9 and later. It shows the resources of your app with Jetpack Compose.

After reading this guide, you will know:

- How to start the app in an emulator or on a phone.
- How to build a version for other people.
- What to change before you publish it.

[Native apps](native-apps.md) explains what the app shows and how it finds the server.

## Install the tools

You can build the app on a Mac or on Linux. You need:

- Java 17 or later.
- The Android SDK, with `ANDROID_HOME` set to its folder. [Android Studio](https://developer.android.com/studio) installs it.
- The Android NDK 27.3.13750724.

On a Mac, the SDK is normally here:

```bash
export ANDROID_HOME="$HOME/Library/Android/sdk"
```

On Linux, it is normally in `$HOME/Android/Sdk`. Install the NDK with this command:

```bash
"$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" "ndk;27.3.13750724"
```

`youngblood doctor` checks these tools, and prints the command for each one that is missing.

## Start it

1. Start the server with `youngblood serve`.
2. Start an emulator, or connect a phone with USB debugging. Connect only one.
3. Run this in another terminal:

```bash
apps/android/run
```

The script builds the app, installs it and starts it. At the end it prints `Started Bookshelf.` The first build takes longer,
because Gradle downloads what it needs.

A phone on a USB cable can use the server on your computer. The script sends `localhost` on the phone to your computer with `adb
reverse`. If you connect the phone again, run the script again.

After a change in `apps/shared` or `apps/android`, run it again.

**The app runs only on ARM.** All recent phones have an ARM processor, and so does the emulator on a Mac with Apple silicon. A
normal emulator on a computer with an Intel or AMD processor cannot run it, because Blood builds for no other kind of Android
device.

## Build a version for other people

A release build accepts only an `https` address. [Deploy](deploy.md) the server first, and then run:

```bash
cd apps/android
./gradlew assembleRelease -Pserver=https://bookshelf.example
```

Without the address, the build stops with this message:

```
A release build needs -Pserver=https://... with the address of your server
```

To keep the address, change the line `val server` in `app/build.gradle.kts`.

The project has no key to sign a release, and Android installs only signed apps. Make a key and sign the app as [Android's
guide](https://developer.android.com/studio/publish/app-signing) says. Do not put the key in Git. `.gitignore` leaves out
`*.keystore` and `*.jks`.

## Before you publish it

Change these in `app/build.gradle.kts`:

- `applicationId`: Google Play does not take `com.example`. Use a name under your own domain. You cannot change it after the first
  release.
- `versionCode` and `versionName`: raise them for each release.

Do not change `namespace`: your Kotlin code and `run` use it. The icon is `app/src/main/res/drawable/icon.xml`.

In an app from an older version of Youngblood, the line with `am start` in `run` has the first `applicationId`. Change it there too.

## Files in the folder

| File | What it is |
|---|---|
| `run` | Builds the app and starts it on the emulator or phone |
| `build-blood` | Compiles the Blood code. Gradle runs it by itself |
| `app/build.gradle.kts` | The settings of the app |
| `main.blood` | Connects the app to `apps/shared` |
| `MainActivity.kt`, below `app/src/main/java` | A list of [your own Compose views](native-views.md) |

`run` passes its arguments to Gradle, as in `apps/android/run -Pserver=https://bookshelf.example`.

### Update an older app

In an older app, Blood drew the Android screens. `youngblood update` moves such an app to Jetpack Compose, if nobody changed the
files in `apps/android`. If someone did, the app keeps its old screens, which still work. The command then lists the files that
you changed, and says how to move the app yourself.

## Good to know

- The app uses light or dark colours, as the phone does.
- The session is encrypted with a key in Android's key store. It is still there after the person closes the app.
- For the limits that all native apps have, see [What the apps cannot do yet](native-apps.md#what-the-apps-cannot-do-yet).

## How this has been tested

[`bin/test-android`](../bin/test-android) makes a new app and uses it in an emulator as a person does. It creates an account, adds
and deletes a book, chooses an author and a date, looks for changes from elsewhere, and signs out. It last passed on GitHub on 27
December 2026, in an emulator with Android 11. Small changes to the shared code came after that run. That emulator has an x86
processor and translates ARM code, and the test adds a small correction to the app for it.

Nobody has recorded a test on a real phone, or of a release build in use.

## Next

- [Views of your own](native-views.md): show something of your own with Jetpack Compose.
- [Deploy](deploy.md): give the server an `https` address.
