import SwiftUI
import DocumentDecoder
import DocumentDecoderFoundation

struct ContentView: View {
    enum Sample: String, CaseIterable, Identifiable {
        case inlineQuoteAndRef = "Inline Quote & Ref"
        case paragraphQuote = "Paragraph Quote"
        case richHTML = "Rich HTML"

        var id: String { rawValue }

        var html: String {
            switch self {
            case .inlineQuoteAndRef:
                return """
                <p>Today's build is looking much cleaner!<br>Sharing a quick update with inline quote and reference links.<span class="quote-inline"><br>QT: <a class="status-url-link" data-status-account-acct="alice" data-status-id="100000000000000001" href="https://example.social/@alice/100000000000000001" rel="nofollow noopener noreferrer" target="_blank"><span class="invisible">https://</span><span class="ellipsis">example.social/@alice/10000000</span><span class="invisible">0000000001</span></a></span><span class="reference-link-inline"> <a href="https://example.social/@alice/100000000000000002/references" target="_blank" rel="noopener noreferrer" class="status-link unhandled-link" data-status-id="100000000000000002">[Ref]</a></span></p><p><a href="https://example.social/tags/swift" class="mention hashtag" rel="tag">#<span>swift</span></a> <a href="https://example.social/tags/activitypub" class="mention hashtag" rel="tag">#<span>activitypub</span></a> </p>
                """
            case .paragraphQuote:
                return """
                <p class="quote-inline">RE: <a href="https://example.social/@bob/100000000000000003" target="_blank" rel="nofollow noopener" translate="no"><span class="invisible">https://</span><span class="ellipsis">example.social/@bob/1000000000</span><span class="invisible">00000003</span></a></p><p>Hello <strong>ActivityPub</strong>! Check <a href="https://example.com/very/long/path/to/article"><span class="invisible">https://</span><span class="ellipsis">example.com/very/long/path/to/</span><span class="invisible">article</span></a></p>
                """
            case .richHTML:
                return """
                <h1>DocumentDecoder</h1>
                <p>Supports <strong>bold</strong>, <em>italic</em>, <u>underline</u>, <s>strikethrough</s>, and <code>inline code</code>.</p>
                <p>Visit <a href="https://github.com/noppefoxwolf/DocumentDecoder">GitHub</a> for details.<br>Line breaks &amp; entities (&lt;tag&gt;) are decoded too.</p>
                """
            }
        }
    }

    enum ElementMode: String, CaseIterable, Identifiable {
        case standard = "Standard"
        case activityPub = "ActivityPub"
        case omitSuffixes = "Omit Suffixes"

        var id: String { rawValue }
    }

    @State private var selectedSample: Sample = .inlineQuoteAndRef
    @State private var htmlText: String = Sample.inlineQuoteAndRef.html
    @State private var elementMode: ElementMode = .activityPub
    @State private var enableActivityPubEllipsis: Bool = true
    @State private var showZeroWidthSpace: Bool = false

    private var decodedResult: Result<AttributedString, any Error> {
        var decoder = AttributedStringDecoder()
        switch elementMode {
        case .standard:
            decoder.elementDecodingStrategy = .standard
        case .activityPub:
            decoder.elementDecodingStrategy = .activityPub
        case .omitSuffixes:
            decoder.elementDecodingStrategy = .custom { node in
                if node.hasClass(matching: {
                    let lowercased = $0.lowercased()
                    return lowercased == "quote-inline" || lowercased == "reference-link-inline"
                }) {
                    return .omit
                }
                return AttributedStringDecoder.ElementDecodingStrategy.activityPub.action(for: node)
            }
        }
        decoder.ellipsisDecodingStrategy = enableActivityPubEllipsis ? .activityPub : .none
        return Result { try decoder.decode(from: htmlText) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Sample & Strategy") {
                    Picker("Sample", selection: $selectedSample) {
                        ForEach(Sample.allCases) { sample in
                            Text(sample.rawValue).tag(sample)
                        }
                    }
                    .onChange(of: selectedSample) { _, newValue in
                        htmlText = newValue.html
                    }

                    Picker("Element Strategy", selection: $elementMode) {
                        ForEach(ElementMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }

                    Toggle("ActivityPub Ellipsis", isOn: $enableActivityPubEllipsis)
                    Toggle("Visualize Zero-Width Space", isOn: $showZeroWidthSpace)
                }

                Section("HTML Input") {
                    TextEditor(text: $htmlText)
                        .font(.system(.footnote, design: .monospaced))
                        .frame(minHeight: 140)
                }

                Section("Decoded AttributedString") {
                    switch decodedResult {
                    case .success(let attributed):
                        if showZeroWidthSpace {
                            Text(visualizedText(from: attributed))
                                .textSelection(.enabled)
                        } else {
                            Text(attributed)
                                .textSelection(.enabled)
                        }
                    case .failure(let error):
                        Text("Decode error: \(String(describing: error))")
                            .foregroundStyle(.red)
                    }
                }

                if case .success(let attributed) = decodedResult {
                    Section("Runs (\(attributed.runs.count))") {
                        ForEach(Array(attributed.runs.enumerated()), id: \.offset) { index, run in
                            VStack(alignment: .leading, spacing: 4) {
                                let slice = String(attributed[run.range].characters)
                                    .replacingOccurrences(of: "\u{200B}", with: "␣")
                                    .replacingOccurrences(of: "\n", with: "↵")
                                Text("#\(index) \"\(slice)\"")
                                    .font(.system(.footnote, design: .monospaced))

                                if let link = run.link {
                                    Text("link: \(link.absoluteString)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                if let invisible = run.invisible {
                                    Text("invisible: \(invisible)")
                                        .font(.caption)
                                        .foregroundStyle(.orange)
                                }
                                if let ellipsis = run.ellipsis {
                                    Text("ellipsis: \(ellipsis)")
                                        .font(.caption)
                                        .foregroundStyle(.blue)
                                }
                                if let intent = run.inlinePresentationIntent {
                                    Text("intent: \(String(describing: intent))")
                                        .font(.caption)
                                        .foregroundStyle(.purple)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .navigationTitle("DocumentDecoder")
        }
    }

    private func visualizedText(from attributed: AttributedString) -> String {
        String(attributed.characters).replacingOccurrences(of: "\u{200B}", with: "[ZWSP]")
    }
}

#Preview {
    ContentView()
}
