# Checklist

A to-do list for iPhone and Android with native screens, and **without Youngblood**. It shows that the package `native_screens`
(`clients/screens` in this repository) works for any Blood app: `checklist.blood` knows what is on each screen and what each press
does, and the package shows that with SwiftUI and Jetpack Compose. There is no server, and the list is gone when the app closes.

| File | What is there |
|---|---|
| `checklist.blood` | The app: `State`, `Msg`, `Field`, `State.screens` and `State.on` |
| `checklist_tests.blood` | Its tests, which use the app by key as a phone does |
| `exports.blood` | The C functions that a phone calls: open, use a key, read the screens as JSON, close |
| `ios/App/main.m` | All that the iPhone app has of its own |
| `android/src/main/kotlin/checklist/MainActivity.kt`, `android/bridge.c` | The same for Android |

## Run it

```bash
blood pkg lock   # once: finds the newest native_screens
blood test
ios/run          # on a Mac with Xcode, in the iPhone simulator
android/run      # with a JDK, the Android SDK in ANDROID_HOME and its NDK, on an ARM emulator or phone
```

The package comes from GitHub, as in an app of your own. `bin/copy-checklist FOLDER`, in the root of this repository, makes a copy that
uses the code in `clients/screens` instead. `bin/test-checklist-iphone OUTPUT-FOLDER` tries that copy in the simulator and
`bin/test-checklist-android OUTPUT-FOLDER` in an Android emulator, and both leave pictures.
