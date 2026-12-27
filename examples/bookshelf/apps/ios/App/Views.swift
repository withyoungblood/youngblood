// The app's own SwiftUI views, by the names that `views` in apps/shared uses. README.md has an example.
//
// NATIVE_SCREENS=NO leaves them out, because Blood draws the screens then.
#if NATIVE_SCREENS_YES
import NativeScreens
import SwiftUI

// The screens find this by its name.
@objc(AppViews)
final class AppViews: NativeViews {
    override var views: [String: (NativeValues) -> AnyView] {
        [:] // such as ["stars": { AnyView(Stars(rating: $0.number("rating") ?? 0)) }]
    }
}
#endif
