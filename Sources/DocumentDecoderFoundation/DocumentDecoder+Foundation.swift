import Foundation
import DocumentDecoder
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

    public func decode(from string: String) throws -> AttributedString {
        let rootNode: HTMLNode = try decode(from: string)
        let attributedString = try attributedString(from: rootNode)

        let characters = attributedString.characters
        guard let firstNonWhitespace = characters.firstIndex(where: { !$0.isWhitespace && !$0.isNewline }),
              let lastNonWhitespace = characters.lastIndex(where: { !$0.isWhitespace && !$0.isNewline }) else {
            return AttributedString()
        }

        let trimmedEnd = characters.index(after: lastNonWhitespace)
        if firstNonWhitespace == characters.startIndex && trimmedEnd == characters.endIndex {
            return attributedString
        }
        return AttributedString(attributedString[firstNonWhitespace..<trimmedEnd])
    }

    private func attributedString(from node: HTMLNode) throws -> AttributedString {
        var result = AttributedString()

        switch node.type {
        case .document:
            for child in node.children {
                let childAttributedString = try attributedString(from: child)
                result.append(childAttributedString)
            }

        case .element:
            if hasInvisibleClass(node) || hasQuoteInlineParagraph(node) || hasReferenceLinkInlineElement(node) {
                let original = extractText(from: node)
                if !original.isEmpty {
                    var container = AttributeContainer()
                    container.invisible = original
                    let placeholder = AttributedString("\u{200B}", attributes: container)
                    result.append(placeholder)
                }
                return result
            }

            let attributes = attributesForElement(node)

            if node.name?.lowercased() == "br" {
                result.append(AttributedString("\n"))
                return result
            }

            for child in node.children {
                var childAttributedString = try attributedString(from: child)

                if !childAttributedString.characters.isEmpty {
                    mergeElementAttributes(attributes, into: &childAttributedString)
                }

                result.append(childAttributedString)
            }

            if hasEllipsisClass(node) && !result.characters.isEmpty {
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
                    } else if !endsWithDoubleNewline(chars) {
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

    private func endsWithDoubleNewline(_ chars: AttributedString.CharacterView) -> Bool {
        guard chars.last == "\n",
              let lastIndex = chars.indices.last,
              lastIndex > chars.startIndex else {
            return false
        }
        let prevIndex = chars.index(before: lastIndex)
        return chars[prevIndex] == "\n"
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

    private func hasEllipsisClass(_ node: HTMLNode) -> Bool {
        guard let classAttribute = node.getAttribute("class") else {
            return false
        }
        return classAttribute.split(whereSeparator: \.isWhitespace).contains { $0.lowercased().contains("ellipsis") }
    }

    private func hasInvisibleClass(_ node: HTMLNode) -> Bool {
        guard let classAttribute = node.getAttribute("class") else {
            return false
        }
        return classAttribute.split(whereSeparator: \.isWhitespace).contains { $0.lowercased() == "invisible" }
    }

    private func hasQuoteInlineParagraph(_ node: HTMLNode) -> Bool {
        guard node.name?.lowercased() == "p",
              let classAttribute = node.getAttribute("class") else {
            return false
        }
        return classAttribute.split(whereSeparator: \.isWhitespace).contains { $0.lowercased() == "quote-inline" }
    }

    private func hasReferenceLinkInlineElement(_ node: HTMLNode) -> Bool {
        guard let classAttribute = node.getAttribute("class") else {
            return false
        }
        return classAttribute.split(whereSeparator: \.isWhitespace).contains { $0.lowercased() == "reference-link-inline" }
    }
}
