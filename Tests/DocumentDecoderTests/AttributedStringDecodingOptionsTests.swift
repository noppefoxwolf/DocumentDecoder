import Testing
import Foundation
import DocumentDecoder
import DocumentDecoderFoundation

@Suite
struct AttributedStringDecodingOptionsTests {
    @Test
    func omitReferenceLinkInline() throws {
        let html = """
        <p>hello<span class="reference-link-inline"> <a href="https://fedibird.com/@sk_tak/117866193530010331/references">[参照]</a></span></p>
        """
        let options = AttributedStringDecodingOptions { node in
            if node.hasClass(matching: { $0.lowercased() == "reference-link-inline" }) {
                return .omit
            }
            return AttributedStringDecodingOptions.defaultElementAction(for: node)
        }

        let decoder = DocumentDecoder()
        let attributedString: AttributedString = try decoder.decode(from: html, options: options)
        let text = String(attributedString.characters)

        #expect(text == "hello")
        #expect(!text.contains("\u{200B}"))
    }

    @Test
    func keepReferenceLinkInlineVisible() throws {
        let html = """
        <p>hello<span class="reference-link-inline"> <a href="https://fedibird.com/@sk_tak/117866193530010331/references">[参照]</a></span></p>
        """
        let options = AttributedStringDecodingOptions { node in
            if node.hasClass(matching: { $0.lowercased() == "reference-link-inline" }) {
                return .default
            }
            return AttributedStringDecodingOptions.defaultElementAction(for: node)
        }

        let decoder = DocumentDecoder()
        let attributedString: AttributedString = try decoder.decode(from: html, options: options)
        let text = String(attributedString.characters)

        #expect(text == "hello [参照]")
        let hasReferenceLink = attributedString.runs.contains { run in
            run.link?.absoluteString == "https://fedibird.com/@sk_tak/117866193530010331/references"
        }
        #expect(hasReferenceLink)
    }

    @Test
    func omitSpanQuoteInlineAndReferenceLinkInline() throws {
        let html = """
        <p>VivaldiからのWebサイトの共有でページタイトルが出てこない問題、いつの間にか解決したっぽい？<br>どこかの更新で対策してくれたのかな、ありがたい。<span class="quote-inline"><br>QT: <a class="status-url-link" data-status-account-acct="sk_tak" data-status-id="117728283443905743" href="https://fedibird.com/@sk_tak/117728283443905743" rel="nofollow noopener noreferrer" target="_blank"><span class="invisible">https://</span><span class="ellipsis">fedibird.com/@sk_tak/117728283</span><span class="invisible">443905743</span></a></span><span class="reference-link-inline"> <a href="https://fedibird.com/@sk_tak/117866193530010331/references" target="_blank" rel="noopener noreferrer" class="status-link unhandled-link" data-status-id="117866193530010331">[参照]</a></span></p><p><a href="https://fedibird.com/tags/%E3%81%8D%E3%81%A4%E3%81%AD%E3%81%8B%E3%82%8F%E3%81%84%E3%81%84" class="mention hashtag" rel="tag">#<span>きつねかわいい</span></a> <a href="https://fedibird.com/tags/fedibird" class="mention hashtag" rel="tag">#<span>fedibird</span></a> </p>
        """
        let options = AttributedStringDecodingOptions { node in
            if node.hasClass(matching: { $0.lowercased() == "quote-inline" || $0.lowercased() == "reference-link-inline" }) {
                return .omit
            }
            return AttributedStringDecodingOptions.defaultElementAction(for: node)
        }

        let decoder = DocumentDecoder()
        let attributedString: AttributedString = try decoder.decode(from: html, options: options)
        let text = String(attributedString.characters)

        let expectedText = """
        VivaldiからのWebサイトの共有でページタイトルが出てこない問題、いつの間にか解決したっぽい？
        どこかの更新で対策してくれたのかな、ありがたい。

        #きつねかわいい #fedibird
        """
        #expect(text == expectedText)
    }

    @Test
    func customizeParagraphInsideQuoteInline() throws {
        let html = """
        <div class="quote-inline"><p>quoted paragraph</p></div><p>body</p>
        """
        let options = AttributedStringDecodingOptions { node in
            if node.name?.lowercased() == "p",
               node.hasAncestor(where: { $0.hasClass(matching: { $0.lowercased() == "quote-inline" }) }) {
                return .replace(AttributedString("[quote]\n"))
            }
            return AttributedStringDecodingOptions.defaultElementAction(for: node)
        }

        let decoder = DocumentDecoder()
        let attributedString: AttributedString = try decoder.decode(from: html, options: options)
        let text = String(attributedString.characters)

        #expect(text == "[quote]\nbody")
    }

    @Test
    func omittedParagraphDoesNotAddExtraNewlines() throws {
        let html = """
        <p>first</p><p><span class="reference-link-inline">[参照]</span></p><p>second</p>
        """
        let options = AttributedStringDecodingOptions { node in
            if node.hasClass(matching: { $0.lowercased() == "reference-link-inline" }) {
                return .omit
            }
            return AttributedStringDecodingOptions.defaultElementAction(for: node)
        }

        let decoder = DocumentDecoder()
        let attributedString: AttributedString = try decoder.decode(from: html, options: options)
        let text = String(attributedString.characters)

        #expect(text == "first\n\nsecond")
    }
}
