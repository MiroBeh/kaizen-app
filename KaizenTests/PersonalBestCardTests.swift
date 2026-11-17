import SwiftUI
import Testing

@testable import Kaizen

@Suite("Personal Best card")
@MainActor
struct PersonalBestCardTests {

    @Test("The card renders at 1080 × 1350, the 4:5 a story takes at full width")
    func rendersAtStorySize() throws {
        let card = PersonalBestCard(exercise: "Barbell Bench Press", set: "85 × 5", date: .now)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        let image = try #require(renderer.uiImage)
        #expect(image.size.width * image.scale == 1080)
        #expect(image.size.height * image.scale == 1350)
        #expect(card.image != nil)
    }
}
