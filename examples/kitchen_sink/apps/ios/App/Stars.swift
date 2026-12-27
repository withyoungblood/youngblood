import SwiftUI

struct Stars: View {
    let rating: Int

    var body: some View { Label("\(rating) of 5", systemImage: "star.fill") }
}
