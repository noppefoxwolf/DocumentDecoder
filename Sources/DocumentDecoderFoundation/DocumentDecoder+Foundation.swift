public import Foundation
public import DocumentDecoder
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

extension DocumentDecoder {
    private static let blockElements: Set<String> = [
        "div", "p", "h1", "h2", "h3", "h4", "h5", "h6",
        "ul", "ol", "li", "blockquote", "pre", "hr",
        "table", "tr", "td", "th", "thead", "tbody", "tfoot",
        "section", "article", "header", "footer", "nav", "aside"
    ]

    public func decode(
        from string: String,
        options: AttributedStringDecodingOptions = .default
    ) throws(DocumentDecoderError) -> AttributedString {
        let rootNode: HTMLNode = try decode(from: string)
        let attributedString = attributedString(from: rootNode, options: options)

        let characters = attributedString.characters
        guard let firstNonWhitespace = characters.firstIndex(where: { !$0.isWhitespace }),
              let lastNonWhitespace = characters.lastIndex(where: { !$0.isWhitespace }) else {
            return AttributedString()
        }

        let trimmedEnd = characters.index(after: lastNonWhitespace)
        if firstNonWhitespace == characters.startIndex && trimmedEnd == characters.endIndex {
            return attributedString
        }
        return AttributedString(attributedString[firstNonWhitespace..<trimmedEnd])
    }

    private func attributedString(from node: HTMLNode, options: AttributedStringDecodingOptions) -> AttributedString {
        var result = AttributedString()

        switch node.type {
        case .document:
            for child in node.children {
                result.append(attributedString(from: child, options: options))
            }

        case .element:
            switch options.elementAction(node) {
            case .omit:
                return result
            case .replace(let replacement):
                return replacement
            case .invisible:
                let original = extractText(from: node)
                if !original.isEmpty {
                    var container = AttributeContainer()
                    container.invisible = original
                    let placeholder = AttributedString("\u{200B}", attributes: container)
                    result.append(placeholder)
                }
                return result
            case .default:
                break
            }

            let attributes = attributesForElement(node)

            if node.name?.lowercased() == "br" {
                result.append(AttributedString("\n"))
                return result
            }

            for child in node.children {
                var childAttributedString = attributedString(from: child, options: options)

                if !childAttributedString.characters.isEmpty {
                    mergeElementAttributes(attributes, into: &childAttributedString)
                }

                result.append(childAttributedString)
            }

            if node.hasClass(matching: { $0.lowercased().contains("ellipsis") }) && !result.characters.isEmpty {
                trimTrailingWhitespace(in: &result)
                var container = AttributeContainer()
                container.ellipsis = String(result.characters)
                result.append(AttributedString("…", attributes: container))
            }

            if isBlockElement(node.name) && !result.characters.isEmpty {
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
            result = AttributedString(node.outerHTML)
        }

        return result
    }

    private func mergeElementAttributes(_ attributes: AttributeContainer, into attributedString: inout AttributedString) {
        let range = attributedString.startIndex..<attributedString.endIndex
        #if canImport(Darwin)
        guard let parentIntent = attributes.inlinePresentationIntent else {
            attributedString[range].mergeAttributes(attributes)
            return
        }

        var otherAttributes = attributes
        otherAttributes.inlinePresentationIntent = nil
        attributedString[range].mergeAttributes(otherAttributes)

        for run in attributedString.runs {
            if let existingIntent = run.inlinePresentationIntent {
                attributedString[run.range].inlinePresentationIntent = existingIntent.union(parentIntent)
            } else {
                attributedString[run.range].inlinePresentationIntent = parentIntent
            }
        }
        #else
        attributedString[range].mergeAttributes(attributes)
        #endif
    }

    private func trimTrailingWhitespace(in attributedString: inout AttributedString) {
        let chars = attributedString.characters
        if let lastNonWhitespace = chars.lastIndex(where: { !$0.isWhitespace }) {
            let trimmedEnd = chars.index(after: lastNonWhitespace)
            if trimmedEnd < chars.endIndex {
                attributedString.removeSubrange(trimmedEnd..<chars.endIndex)
            }
        } else {
            attributedString = AttributedString()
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

    private func hasClass(_ node: HTMLNode, matching predicate: (String) -> Bool) -> Bool {
        guard let classAttribute = node.getAttribute("class") else {
            return false
        }
        return classAttribute.split(whereSeparator: \.isWhitespace).contains { predicate($0.lowercased()) }
    }
}
