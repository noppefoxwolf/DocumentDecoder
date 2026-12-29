import Testing
import Foundation
@testable import DocumentDecoder
@testable import DocumentDecoderFoundation

@Suite
struct EllipsisAttributeTests {
    @Test
    func retainsOriginalString() throws {
        var attributed = AttributedString("visible…")
        let original = "original text"
        let ellipsisRange = attributed.index(beforeRun: attributed.endIndex)..<attributed.endIndex
        attributed[ellipsisRange].ellipsis = original
        let stored = try #require(attributed[ellipsisRange].ellipsis)
        #expect(stored == original)
    }

    @Test
    func decoderAddsEllipsisAttribute() throws {
        let html = """
        <p class=\"ellipsis\">This text should be truncated</p>
        """
        var decoder = AttributedStringDecoder()
        decoder.elementDecodingStrategy = .activityPub
        decoder.ellipsisDecodingStrategy = .activityPub
        let attributed = try decoder.decode(from: html)
        let text = String(attributed.characters)
        #expect(text.contains("This text should be truncated…"))
        var found = false
        for run in attributed.runs {
            if let original = run.ellipsis {
                found = true
                #expect(original == "This text should be truncated")
            }
        }
        #expect(found, "Expected ellipsis attribute to be present")
    }

    @Test
    func preservesChildAttributesWhenTrimmingTrailingWhitespace() throws {
        let html = "<div class=\"ellipsis\"><a href=\"https://example.com\"><strong>Bold</strong></a>   </div>"
        var decoder = AttributedStringDecoder()
        decoder.elementDecodingStrategy = .activityPub
        decoder.ellipsisDecodingStrategy = .activityPub
        let attributed = try decoder.decode(from: html)

        #expect(String(attributed.characters) == "Bold…")
        let boldRun = attributed.runs.first { String(attributed[$0.range].characters) == "Bold" }
        #expect(boldRun?.link == URL(string: "https://example.com"))
        #if canImport(Darwin)
        #expect(boldRun?.inlinePresentationIntent?.contains(.stronglyEmphasized) == true)
        #endif
    }

    @Test
    func preservesNestedInlinePresentationIntentsAndTrimsWhitespaceOnly() throws {
        var decoder = AttributedStringDecoder()
        decoder.elementDecodingStrategy = .activityPub
        decoder.ellipsisDecodingStrategy = .activityPub
        #if canImport(Darwin)
        let nested = try decoder.decode(from: "<strong><em>Both</em></strong>")
        let intent = nested.runs.first?.inlinePresentationIntent
        #expect(intent?.contains(.stronglyEmphasized) == true)
        #expect(intent?.contains(.emphasized) == true)
        #endif

        let whitespaceOnly = try decoder.decode(from: "   \n  ")
        #expect(whitespaceOnly.characters.isEmpty)
    }
}
