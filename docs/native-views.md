# Views of your own

The page of a record in the [iPhone app](iphone.md) and the [Android app](android.md) can show views that you write yourself, such
as stars or a map. You write them in SwiftUI and in Jetpack Compose. The other screens still need no Swift or Kotlin.

After reading this guide, you will know:

- How to put a view on the page of a record.
- How to write it for the iPhone and for Android.
- What the view gets, and what it cannot do.

## 1. Name the view

This guide uses places with a rating:

```bash
youngblood generate scaffold place name:text latitude:text longitude:text rating:number:optional
```

Open `apps/shared/places.blood`, and add `views` below the line with `title`:

```blood
        views: [
            youngblood.client.NativeView { name: "stars", label: "Stars", columns: ["rating"] },
        ],
```

- `name` connects this line to your Swift and Kotlin code.
- `label` is the heading that people see.
- `columns` are the fields that the view gets. Each one has to be in `fields` of the same resource.

Run `blood check` in the folder `apps`.

You can now start the apps. They show the label with the value as text, because no app has a view with this name yet. So you can
write the view for one phone first, and for the other one later.

## 2. Write it for the iPhone

Make the file `apps/ios/App/Stars.swift`. Xcode finds new files in that folder by itself.

```swift
import SwiftUI

struct Stars: View {
    let rating: Int

    var body: some View { Label("\(rating) of 5", systemImage: "star.fill") }
}
```

In `apps/ios/App/Views.swift`, replace the line that starts with `[:]`:

```swift
        [
            "stars": { AnyView(Stars(rating: $0.number("rating") ?? 0)) },
        ]
```

Then run `apps/ios/run`.

## 3. Write it for Android

Make the file `Stars.kt` in the same folder as `MainActivity.kt`. That is `apps/android/app/src/main/java/com/example/bookshelf`.
The first line has to be the same as in `MainActivity.kt`.

```kotlin
package com.example.bookshelf

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable

@Composable
fun Stars(rating: Long) {
    Text("★".repeat(rating.toInt().coerceIn(0, 5)), color = MaterialTheme.colorScheme.primary)
}
```

`MainActivity.kt` has an example in a comment. Remove the `//` in front of it:

```kotlin
    override val views = mapOf<String, NativeView>(
        "stars" to { Stars(it.number("rating") ?: 0) },
    )
```

Then run `apps/android/run`.

## What a view gets

Read the value of a column with the function for its type. If the value is empty, the answer is `nil` in Swift and `null` in
Kotlin. You get the same if the column is not in `columns`, or has another type.

| Function | For fields of the type | Value |
|---|---|---|
| `text("name")` | `text`, `longtext` | A text |
| `number("rating")` | `number`, `time`, `reference`, `file` | A whole number. A time is in Unix seconds, and a reference or a file is an id |
| `flag("is_read")` | `flag` | True or false |

The view shows the new values when the record changes.

- A view is only on the page of a record, below its fields. It cannot be in a list or a form.
- It only gets values. It cannot change the record.
- It decides its own height. On Android, it cannot scroll up and down, because the page does.
- The Mac app does not show these views. It shows the fields.
- An iPhone app with `NATIVE_SCREENS=NO` does not have them either.

## A map on the iPhone

Numbers in Youngblood are whole, so the places keep `latitude` and `longitude` as texts. Add this line to `views` in
`apps/shared/places.blood`:

```blood
            youngblood.client.NativeView { name: "map", label: "Where it is", columns: ["latitude", "longitude"] },
```

Make the file `apps/ios/App/PlaceMap.swift`:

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

Add it to the list in `Views.swift`:

```swift
            "map": { AnyView(PlaceMap(latitude: Double($0.text("latitude") ?? "") ?? 0, longitude: Double($0.text("longitude") ?? "") ?? 0)) },
```

Jetpack Compose has no map of its own. Without a view named `map`, the Android app shows the two values as text.

## How this has been tested

- **iPhone:** [`bin/test-iphone`](../bin/test-iphone) shows a view of its own in the simulator, and checks that it follows a
  change of the record. It compiles the map above, but does not look at it on the screen. The Swift view `Stars` is in the
  [kitchen sink](../examples/kitchen_sink/apps/ios/App/Stars.swift). There is no record of a test of it.
- **Android:** [`bin/test-android`](../bin/test-android) shows the Kotlin view `Stars` in an emulator, and checks that it follows
  a change.

Nobody has recorded a test of these views on a real phone.

## Next

- [Native apps](native-apps.md): what else you can change in the apps.
- [Checklist](../examples/checklist/README.md): an example that uses the same native screens without Youngblood.
