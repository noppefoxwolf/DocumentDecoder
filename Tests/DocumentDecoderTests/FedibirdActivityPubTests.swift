import Testing
import Foundation
import DocumentDecoder
import DocumentDecoderFoundation

@Suite
struct FedibirdActivityPubTests {
    private var activityPubDecoder: AttributedStringDecoder {
        var decoder = AttributedStringDecoder()
        decoder.elementDecodingStrategy = .activityPub
        decoder.ellipsisDecodingStrategy = .activityPub
        return decoder
    }

    @Test
    func urlWithInvisibleAndEllipsisOver30Chars() throws {
        // fedibird/mastodon app/lib/formatter.rb:1128 (cutoff == true)
        let html = """
        <p><a href="https://fedibird.com/@sk_tak/117728283443905743" rel="nofollow noopener noreferrer" target="_blank"><span class="invisible">https://</span><span class="ellipsis">fedibird.com/@sk_tak/117728283</span><span class="invisible">443905743</span></a></p>
        """
        let attributed = try activityPubDecoder.decode(from: html)
        #expect(String(attributed.characters) == "\u{200B}fedibird.com/@sk_tak/117728283…\u{200B}")

        let invisibleRuns = attributed.runs.compactMap(\.invisible)
        #expect(invisibleRuns == ["https://", "443905743"])

        let ellipsisRuns = attributed.runs.compactMap(\.ellipsis)
        #expect(ellipsisRuns == ["fedibird.com/@sk_tak/117728283"])
    }

    @Test
    func urlWithInvisibleAndNoEllipsisWithin30Chars() throws {
        // fedibird/mastodon app/lib/formatter.rb:1128 (cutoff == false -> class="")
        let html = """
        <p><a href="https://fedibird.com/@noppe" rel="nofollow noopener noreferrer" target="_blank"><span class="invisible">https://</span><span class="">fedibird.com/@noppe</span><span class="invisible"></span></a></p>
        """
        let attributed = try activityPubDecoder.decode(from: html)
        #expect(String(attributed.characters) == "\u{200B}fedibird.com/@noppe")
        #expect(attributed.runs.compactMap(\.ellipsis).isEmpty)
        #expect(attributed.runs.compactMap(\.invisible) == ["https://"])
    }

    @Test
    func referenceLinkInlineIsHidden() throws {
        // fedibird/mastodon app/lib/formatter.rb:560
        let html = """
        <p>hello<span class="reference-link-inline"> <a href="https://fedibird.com/@sk_tak/117866193530010331/references" target="_blank" rel="noopener noreferrer" class="status-link unhandled-link" data-status-id="117866193530010331">[参照]</a></span></p>
        """
        let attributed = try activityPubDecoder.decode(from: html)
        #expect(String(attributed.characters) == "hello\u{200B}")
        #expect(attributed.runs.compactMap(\.invisible) == [" [参照]"])
    }

    @Test
    func fedibirdSpanQuoteInlineIsHidden() throws {
        // fedibird/mastodon app/lib/formatter.rb:539 emits <span class="quote-inline">
        let html = """
        <p>hello<span class="quote-inline"><br/>QT: <a href="https://fedibird.com/@sk_tak/117728283443905743"><span class="invisible">https://</span><span class="ellipsis">fedibird.com/@sk_tak/117728283</span><span class="invisible">443905743</span></a></span></p>
        """
        let attributed = try activityPubDecoder.decode(from: html)
        #expect(String(attributed.characters) == "hello\u{200B}")
        #expect(attributed.runs.compactMap(\.invisible) == ["QT: https://fedibird.com/@sk_tak/117728283443905743"])
    }

    @Test
    func originalMediaLinkIsRenderedAsIs() throws {
        // fedibird/mastodon app/lib/formatter.rb:103 STATUS_SUFFIX_CLASSES includes original-media-link
        let html = """
        <p>photo<span class="original-media-link"> <a href="https://fedibird.com/@sk_tak/117866193530010331">media</a></span></p>
        """
        let attributed = try activityPubDecoder.decode(from: html)
        #expect(String(attributed.characters) == "photo media")
        #expect(attributed.runs.contains { $0.link?.absoluteString == "https://fedibird.com/@sk_tak/117866193530010331" })
    }

    @Test
    func hashtagLinkIsDecoded() throws {
        // fedibird/mastodon app/lib/formatter.rb:1133
        let html = """
        <p><a href="https://fedibird.com/tags/fedibird" class="mention hashtag" rel="tag">#<span>fedibird</span></a></p>
        """
        let attributed = try activityPubDecoder.decode(from: html)
        #expect(String(attributed.characters) == "#fedibird")
        #expect(attributed.runs.first?.link?.absoluteString == "https://fedibird.com/tags/fedibird")
    }
}
