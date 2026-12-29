public import Foundation
public import DocumentDecoder
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

extension DocumentDecoder {
    public func decode(
        from string: String,
        options: AttributedStringDecodingOptions = .default
    ) throws(DocumentDecoderError) -> AttributedString {
        let rootNode: HTMLNode = try decode(from: string)
        var renderer = AttributedStringRenderer(options: options)
        return renderer.render(rootNode)
    }
}

private struct AttributedStringRenderer {
    private static let blockElements: Set<String> = [
        "div", "p", "h1", "h2", "h3", "h4", "h5", "h6",
        "ul", "ol", "li", "blockquote", "pre", "hr",
        "table", "tr", "td", "th", "thead", "tbody", "tfoot",
        "section", "article", "header", "footer", "nav", "aside"
    ]

    let options: AttributedStringDecodingOptions
    private var result = AttributedString()

    init(options: AttributedStringDecodingOptions) {
        self.options = options
    }

    mutating func render(_ rootNode: HTMLNode) -> AttributedString {
        append(rootNode, inheritedAttributes: AttributeContainer())

        let characters = result.characters
        guard let firstNonWhitespace = characters.firstIndex(where: { !$0.isWhitespace }),
              let lastNonWhitespace = characters.lastIndex(where: { !$0.isWhitespace }) else {
            return AttributedString()
        }

        let trimmedEnd = characters.index(after: lastNonWhitespace)
        if firstNonWhitespace == characters.startIndex && trimmedEnd == characters.endIndex {
            return result
        }
        return AttributedString(result[firstNonWhitespace..<trimmedEnd])
    }

    private mutating func append(_ node: HTMLNode, inheritedAttributes: AttributeContainer) {
        switch node.type {
        case .document:
            for child in node.children {
                append(child, inheritedAttributes: inheritedAttributes)
            }

        case .element:
            switch options.elementAction(node) {
            case .omit:
                return
            case .replace(let replacement):
                result.append(replacement)
                return
            case .invisible:
                let original = extractText(from: node)
                if !original.isEmpty {
                    var container = inheritedAttributes
                    container.invisible = original
                    result.append(AttributedString("\u{200B}", attributes: container))
                }
                return
            case .render:
                break
            }

            if node.name?.lowercased() == "br" {
                result.append(AttributedString("\n", attributes: inheritedAttributes))
                return
            }

            var mergedAttributes = mergeAttributes(
                inherited: inheritedAttributes,
                element: attributesForElement(node)
            )
            options.decorate(node, &mergedAttributes)

            let contentStart = result.endIndex
            for child in node.children {
                append(child, inheritedAttributes: mergedAttributes)
            }

            if node.hasClass(matching: { $0.lowercased().contains("ellipsis") }) && contentStart < result.endIndex {
                trimTrailingWhitespace(from: contentStart)
                let ellipsisText = String(result.characters[contentStart..<result.endIndex])
                var container = mergedAttributes
                container.ellipsis = ellipsisText
                result.append(AttributedString("…", attributes: container))
            }

            if isBlockElement(node.name) && contentStart < result.endIndex {
                let chars = result.characters
                let endsWithNewline = chars.last == "\n"
                if node.name?.lowercased() == "p" {
                    if !endsWithNewline {
                        result.append(AttributedString("\n\n"))
                    } else if !chars.suffix(2).elementsEqual("\n\n") {
                        result.append(AttributedString("\n"))
                    }
                } else if !endsWithNewline {
                    result.append(AttributedString("\n"))
                }
            }

        case .text:
            let text = node.outerHTML
            if !text.isEmpty {
                result.append(AttributedString(text, attributes: inheritedAttributes))
            }
        }
    }

    private func mergeAttributes(
        inherited: AttributeContainer,
        element: AttributeContainer
    ) -> AttributeContainer {
        var merged = inherited
        #if canImport(Darwin)
        let combinedIntent: InlinePresentationIntent?
        switch (inherited.inlinePresentationIntent, element.inlinePresentationIntent) {
        case (let lhs?, let rhs?):
            combinedIntent = lhs.union(rhs)
        case (let lhs?, nil):
            combinedIntent = lhs
        case (nil, let rhs?):
            combinedIntent = rhs
        case (nil, nil):
            combinedIntent = nil
        }
        merged.merge(element, mergePolicy: .keepNew)
        merged.inlinePresentationIntent = combinedIntent
        #else
        merged.merge(element, mergePolicy: .keepNew)
        #endif
        return merged
    }

    private mutating func trimTrailingWhitespace(from start: AttributedString.Index) {
        let slice = result.characters[start..<result.endIndex]
        if let lastNonWhitespace = slice.lastIndex(where: { !$0.isWhitespace }) {
            let trimmedEnd = result.characters.index(after: lastNonWhitespace)
            if trimmedEnd < result.endIndex {
                result.removeSubrange(trimmedEnd..<result.endIndex)
            }
        } else {
            result.removeSubrange(start..<result.endIndex)
        }
    }

    private func attributesForElement(_ node: HTMLNode) -> AttributeContainer {
        var container = AttributeContainer()

        guard let tagName = node.name?.lowercased() else {
            return container
        }

        switch tagName {
        case "strong", "b":
            #if canImport(Darwin)
            container.inlinePresentationIntent = .stronglyEmphasized
            #endif
        case "em", "i":
            #if canImport(Darwin)
            container.inlinePresentationIntent = .emphasized
            #endif
        case "u":
            #if canImport(UIKit) || canImport(AppKit)
            container.underlineStyle = .single
            #endif
        case "strike", "s", "del":
            #if canImport(UIKit) || canImport(AppKit)
            container.strikethroughStyle = .single
            #endif
        case "a":
            if let href = node.getAttribute("href"),
               let url = URL(string: href) {
                container.link = url
            }
            container.html = HTMLAttributeValue(attributes: node.attributes)
            #if canImport(UIKit) || canImport(AppKit)
            container.foregroundColor = Color.tintColor
            #endif
        case "h1", "h2", "h3", "h4", "h5", "h6":
            #if canImport(Darwin)
            container.inlinePresentationIntent = .stronglyEmphasized
            #endif
        case "code", "pre":
            #if canImport(Darwin)
            container.inlinePresentationIntent = .code
            #endif
        default:
            break
        }

        return container
    }

    private func isBlockElement(_ tagName: String?) -> Bool {
        guard let tagName = tagName?.lowercased() else { return false }
        return Self.blockElements.contains(tagName)
    }

    private func extractText(from node: HTMLNode) -> String {
        switch node.type {
        case .text:
            return node.outerHTML
        case .element, .document:
            return node.children.map { extractText(from: $0) }.joined()
        }
    }
}
