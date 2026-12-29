import Testing
import DocumentDecoder
import DocumentDecoderFoundation
import Foundation

@Suite
struct QuoteInlineTests {
    @Test
    func quoteInline() async throws {
        let html = """
        <p class="quote-inline">RE: <a href="https://mastodon.social/@noppe/110169367468437948" target="_blank" rel="nofollow noopener" translate="no"><span class="invisible">https://</span><span class="ellipsis">mastodon.social/@noppe/1101693</span><span class="invisible">67468437948</span></a></p><p>dawn</p>
        """
        
        let decoder = AttributedStringDecoder(elementDecodingStrategy: .activityPub, ellipsisDecodingStrategy: .activityPub)
        let attributedString = try decoder.decode(from: html)
        let text = String(attributedString.characters)
        
        let expectedText = "​dawn"
        
        #expect(text == expectedText)
    }

    @Test
    func spanQuoteInlineAndReferenceLinkInline() async throws {
        let html = """
        <p>VivaldiからのWebサイトの共有でページタイトルが出てこない問題、いつの間にか解決したっぽい？<br>どこかの更新で対策してくれたのかな、ありがたい。<span class="quote-inline"><br>QT: <a class="status-url-link" data-status-account-acct="sk_tak" data-status-id="117728283443905743" href="https://fedibird.com/@sk_tak/117728283443905743" rel="nofollow noopener noreferrer" target="_blank"><span class="invisible">https://</span><span class="ellipsis">fedibird.com/@sk_tak/117728283</span><span class="invisible">443905743</span></a></span><span class="reference-link-inline"> <a href="https://fedibird.com/@sk_tak/117866193530010331/references" target="_blank" rel="noopener noreferrer" class="status-link unhandled-link" data-status-id="117866193530010331">[参照]</a></span></p><p><a href="https://fedibird.com/tags/%E3%81%8D%E3%81%A4%E3%81%AD%E3%81%8B%E3%82%8F%E3%81%84%E3%81%84" class="mention hashtag" rel="tag">#<span>きつねかわいい</span></a> <a href="https://fedibird.com/tags/fedibird" class="mention hashtag" rel="tag">#<span>fedibird</span></a> </p>
        """

        let decoder = AttributedStringDecoder(elementDecodingStrategy: .activityPub, ellipsisDecodingStrategy: .activityPub)
        let attributedString = try decoder.decode(from: html)
        let text = String(attributedString.characters)

        let expectedText = """
        VivaldiからのWebサイトの共有でページタイトルが出てこない問題、いつの間にか解決したっぽい？
        どこかの更新で対策してくれたのかな、ありがたい。
        QT: \u{200B}fedibird.com/@sk_tak/117728283…\u{200B}\u{200B}

        #きつねかわいい #fedibird
        """

        #expect(text == expectedText)

        let links = attributedString.runs.compactMap { run -> (String, String)? in
            guard let link = run.link else { return nil }
            return (String(attributedString[run.range].characters), link.absoluteString)
        }
        #expect(links.contains { $0.0 == "\u{200B}" && $0.1 == "https://fedibird.com/@sk_tak/117728283443905743" })
        #expect(links.contains { $0.0 == "fedibird.com/@sk_tak/117728283" && $0.1 == "https://fedibird.com/@sk_tak/117728283443905743" })
        #expect(links.contains { $0.0 == "#きつねかわいい" && $0.1 == "https://fedibird.com/tags/%E3%81%8D%E3%81%A4%E3%81%AD%E3%81%8B%E3%82%8F%E3%81%84%E3%81%84" })
        #expect(links.contains { $0.0 == "#fedibird" && $0.1 == "https://fedibird.com/tags/fedibird" })
    }
}
