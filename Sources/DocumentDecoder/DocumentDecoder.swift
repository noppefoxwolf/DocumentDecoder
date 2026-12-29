public struct DocumentDecoder: Sendable {
    public init() {}

    public func decode(from string: String) throws(DocumentDecoderError) -> sending HTMLNode {
        try parse(htmlString: string)
    }

    private func parse(htmlString: String) throws(DocumentDecoderError) -> sending HTMLNode {
        let rootNode = HTMLNode(type: .document)
        var currentNode = rootNode
        var parentNodes: [HTMLNode] = [rootNode]

        let utf8 = htmlString.utf8
        let endIndex = utf8.endIndex
        var pos = utf8.startIndex

        while pos < endIndex {
            if utf8[pos] == UInt8(ascii: "<") {
                let nextPos = utf8.index(after: pos)

                // 特別なタグ: コメント、DOCTYPE、またはその他の宣言
                if nextPos < endIndex && (utf8[nextPos] == UInt8(ascii: "!") || utf8[nextPos] == UInt8(ascii: "?")) {
                    if let commentEnd = findHTMLCommentEnd(in: utf8, from: pos) {
                        pos = commentEnd
                        continue
                    }

                    // DOCTYPE宣言やその他の宣言の終わりの ">" を探す
                    var endPos = nextPos
                    var nestedLevel = 0
                    var foundEnd = false

                    while endPos < endIndex {
                        let byte = utf8[endPos]
                        if byte == UInt8(ascii: "<") {
                            nestedLevel += 1
                        } else if byte == UInt8(ascii: ">") {
                            if nestedLevel == 0 {
                                foundEnd = true
                                break
                            }
                            nestedLevel -= 1
                        }
                        utf8.formIndex(after: &endPos)
                    }

                    if foundEnd {
                        pos = utf8.index(after: endPos)
                    } else {
                        let textContent = String(htmlString[pos..<endIndex])
                        currentNode.addChild(HTMLNode(type: .text, text: textContent))
                        pos = endIndex
                    }
                    continue
                }

                // 閉じタグ
                if nextPos < endIndex && utf8[nextPos] == UInt8(ascii: "/") {
                    let tagNameStart = utf8.index(after: nextPos)
                    var endPos = tagNameStart
                    while endPos < endIndex && utf8[endPos] != UInt8(ascii: ">") {
                        utf8.formIndex(after: &endPos)
                    }

                    if endPos < endIndex {
                        let rawTagName = htmlString[tagNameStart..<endPos]
                        let trimmedTagName = trimWhitespace(rawTagName)
                        let lowerTagName = trimmedTagName.lowercased()

                        // スタックの末尾から一致する開きタグを探索し、見つかった階層まで閉じる
                        if let matchIndex = parentNodes.lastIndex(where: { $0.name?.lowercased() == lowerTagName }),
                           matchIndex > 0 {
                            parentNodes.removeSubrange(matchIndex..<parentNodes.endIndex)
                            if let last = parentNodes.last {
                                currentNode = last
                            }
                        }

                        pos = utf8.index(after: endPos)
                    } else {
                        let textContent = String(htmlString[pos..<endIndex])
                        currentNode.addChild(HTMLNode(type: .text, text: textContent))
                        pos = endIndex
                    }
                } else {
                    // 開きタグ
                    var endPos = nextPos
                    var inQuotes = false
                    var quoteByte = UInt8(ascii: "\"")

                    while endPos < endIndex {
                        let byte = utf8[endPos]
                        if inQuotes {
                            if byte == quoteByte {
                                inQuotes = false
                            }
                        } else if byte == UInt8(ascii: "\"") || byte == UInt8(ascii: "'") {
                            inQuotes = true
                            quoteByte = byte
                        } else if byte == UInt8(ascii: ">") {
                            break
                        }
                        utf8.formIndex(after: &endPos)
                    }

                    if endPos < endIndex {
                        var tagContent = htmlString[nextPos..<endPos]
                        var isSelfClosing = false

                        // 末尾の空白と "/" を除去してセルフクロージングを判定
                        while let last = tagContent.last, last.isWhitespace {
                            tagContent = tagContent.dropLast()
                        }
                        if tagContent.last == "/" {
                            isSelfClosing = true
                            tagContent = tagContent.dropLast()
                        }

                        let tagName: String
                        let attributeSlice: Substring

                        if let firstSpace = tagContent.firstIndex(where: { $0.isWhitespace }) {
                            tagName = String(tagContent[..<firstSpace])
                            let afterTagName = tagContent.index(after: firstSpace)
                            attributeSlice = afterTagName < tagContent.endIndex ? tagContent[afterTagName...] : ""
                        } else {
                            tagName = String(tagContent)
                            attributeSlice = ""
                        }

                        let node = HTMLNode(type: .element, name: tagName)
                        if !attributeSlice.isEmpty {
                            node.attributes = parseAttributes(attributeSlice)
                        }

                        currentNode.addChild(node)

                        if !isSelfClosing && !isSelfClosingTag(tagName) {
                            parentNodes.append(node)
                            currentNode = node
                        }

                        pos = utf8.index(after: endPos)
                    } else {
                        let textContent = String(htmlString[pos..<endIndex])
                        currentNode.addChild(HTMLNode(type: .text, text: textContent))
                        pos = endIndex
                    }
                }
            } else {
                // テキストノード
                var endPos = pos
                while endPos < endIndex && utf8[endPos] != UInt8(ascii: "<") {
                    utf8.formIndex(after: &endPos)
                }

                let textSlice = htmlString[pos..<endPos]
                if hasNonWhitespace(textSlice) || isSignificantWhitespace(textSlice) {
                    currentNode.addChild(HTMLNode(type: .text, text: String(textSlice)))
                }

                pos = endPos
            }
        }

        return rootNode
    }

    private func trimWhitespace(_ substring: Substring) -> Substring {
        var result = substring.drop(while: \.isWhitespace)
        while let last = result.last, last.isWhitespace {
            result = result.dropLast()
        }
        return result
    }

    private func findHTMLCommentEnd(in utf8: String.UTF8View, from start: String.Index) -> String.Index? {
        guard utf8[start...].starts(with: "<!--".utf8) else { return nil }

        let endIndex = utf8.endIndex
        var cursor = utf8.index(start, offsetBy: 4)
        while cursor < endIndex {
            if utf8[cursor] == UInt8(ascii: "-") {
                let n1 = utf8.index(after: cursor)
                if n1 < endIndex && utf8[n1] == UInt8(ascii: "-") {
                    let n2 = utf8.index(after: n1)
                    if n2 < endIndex && utf8[n2] == UInt8(ascii: ">") {
                        return utf8.index(after: n2)
                    }
                }
            }
            utf8.formIndex(after: &cursor)
        }
        return nil
    }

    private func parseAttributes(_ attributeSlice: Substring) -> [String: String] {
        var attributes: [String: String] = [:]
        let utf8 = attributeSlice.utf8
        let endIndex = utf8.endIndex
        var pos = utf8.startIndex

        while pos < endIndex {
            while pos < endIndex && isASCIIWhitespace(utf8[pos]) {
                utf8.formIndex(after: &pos)
            }
            if pos >= endIndex { break }

            let nameStart = pos
            while pos < endIndex && utf8[pos] != UInt8(ascii: "=") && !isASCIIWhitespace(utf8[pos]) {
                utf8.formIndex(after: &pos)
            }
            let name = String(attributeSlice[nameStart..<pos])

            while pos < endIndex && isASCIIWhitespace(utf8[pos]) {
                utf8.formIndex(after: &pos)
            }

            var value = ""

            if pos < endIndex && utf8[pos] == UInt8(ascii: "=") {
                utf8.formIndex(after: &pos)

                while pos < endIndex && isASCIIWhitespace(utf8[pos]) {
                    utf8.formIndex(after: &pos)
                }

                if pos < endIndex {
                    let byte = utf8[pos]
                    if byte == UInt8(ascii: "\"") || byte == UInt8(ascii: "'") {
                        let quoteByte = byte
                        utf8.formIndex(after: &pos)
                        let valueStart = pos

                        while pos < endIndex && utf8[pos] != quoteByte {
                            utf8.formIndex(after: &pos)
                        }

                        value = String(attributeSlice[valueStart..<pos])
                        if pos < endIndex && utf8[pos] == quoteByte {
                            utf8.formIndex(after: &pos)
                        }
                    } else {
                        let valueStart = pos
                        while pos < endIndex && !isASCIIWhitespace(utf8[pos]) && utf8[pos] != UInt8(ascii: ">") {
                            utf8.formIndex(after: &pos)
                        }
                        value = String(attributeSlice[valueStart..<pos])
                    }
                }
            }

            if !name.isEmpty {
                attributes[name] = value
            }
        }

        return attributes
    }

    @inline(__always)
    private func isASCIIWhitespace(_ byte: UInt8) -> Bool {
        byte == UInt8(ascii: " ")
            || byte == UInt8(ascii: "\t")
            || byte == UInt8(ascii: "\n")
            || byte == UInt8(ascii: "\r")
            || byte == 0x0C
    }

    fileprivate static let selfClosingTags: Set<String> = [
        "area", "base", "br", "col", "embed", "hr", "img",
        "input", "link", "meta", "param", "source", "track", "wbr"
    ]

    private func isSelfClosingTag(_ tagName: String) -> Bool {
        Self.selfClosingTags.contains(tagName.lowercased())
    }

    private func hasNonWhitespace(_ text: Substring) -> Bool {
        text.contains { !$0.isWhitespace }
    }

    private func isSignificantWhitespace(_ text: Substring) -> Bool {
        guard let first = text.first else {
            return false
        }

        // Fast path for single character (most common case)
        let secondIndex = text.index(after: text.startIndex)
        if secondIndex == text.endIndex {
            return first == " " || first == "\u{00A0}" || first == "\u{3000}"
        }

        var count = 0
        for char in text {
            count += 1
            if count > 5 {
                return false
            }
            if !char.isWhitespace {
                return false
            }
            if char == "\n" || char == "\r" || char == "\t" || char == "\u{000B}" || char == "\u{000C}" {
                return false
            }
        }

        return true
    }
}

public enum DocumentDecoderError: Error {
    case invalidEncoding
    case malformedHTML
}

public final class HTMLNode {
    public enum NodeType {
        case document
        case element
        case text
    }

    public let type: NodeType
    public var name: String?
    public var text: String?
    public var attributes: [String: String] = [:]
    public private(set) var children: [HTMLNode] = []
    public weak var parent: HTMLNode?

    public init(type: NodeType, name: String? = nil, text: String? = nil) {
        self.type = type
        self.name = name
        self.text = text
    }

    public func addChild(_ node: HTMLNode) {
        children.append(node)
        node.parent = self
    }

    public func querySelector(_ selector: String) -> HTMLNode? {
        let lowerSelector = selector.lowercased()
        return findFirst(lowercasedSelector: lowerSelector)
    }

    private func findFirst(lowercasedSelector: String) -> HTMLNode? {
        if type == .element, let name = name, name.lowercased() == lowercasedSelector {
            return self
        }

        for child in children {
            if let match = child.findFirst(lowercasedSelector: lowercasedSelector) {
                return match
            }
        }

        return nil
    }

    public func querySelectorAll(_ selector: String) -> [HTMLNode] {
        var results: [HTMLNode] = []
        collectAll(lowercasedSelector: selector.lowercased(), into: &results)
        return results
    }

    private func collectAll(lowercasedSelector: String, into results: inout [HTMLNode]) {
        if type == .element, let name = name, name.lowercased() == lowercasedSelector {
            results.append(self)
        }

        for child in children {
            child.collectAll(lowercasedSelector: lowercasedSelector, into: &results)
        }
    }

    public func getAttribute(_ name: String) -> String? {
        return attributes[name]
    }

    public var innerHTML: String {
        children.map { $0.outerHTML }.joined()
    }

    public var outerHTML: String {
        switch type {
        case .document:
            return innerHTML
        case .element:
            guard let tagName = name else { return "" }

            let attributesString = attributes.isEmpty ? "" : " " + attributes.map { key, value in
                if value.isEmpty {
                    return key
                } else {
                    return "\(key)=\"\(value)\""
                }
            }.joined(separator: " ")

            if children.isEmpty && isSelfClosingTag(tagName) {
                return "<\(tagName)\(attributesString)>"
            } else {
                return "<\(tagName)\(attributesString)>\(innerHTML)</\(tagName)>"
            }
        case .text:
            return decodeHTMLEntities(text ?? "")
        }
    }

    func isSelfClosingTag(_ tagName: String) -> Bool {
        DocumentDecoder.selfClosingTags.contains(tagName.lowercased())
    }

    // HTMLエンティティをデコードする関数
    func decodeHTMLEntities(_ string: String) -> String {
        HTMLStringDecoder.decode(string)
    }

    public func hasClass(_ className: String) -> Bool {
        hasClass { $0 == className }
    }

    public func hasClass(matching predicate: (Substring) -> Bool) -> Bool {
        guard let classAttribute = attributes["class"] else {
            return false
        }

        var index = classAttribute.startIndex
        let end = classAttribute.endIndex
        while index < end {
            while index < end, classAttribute[index].isWhitespace {
                classAttribute.formIndex(after: &index)
            }
            let tokenStart = index
            while index < end, !classAttribute[index].isWhitespace {
                classAttribute.formIndex(after: &index)
            }
            if tokenStart < index, predicate(classAttribute[tokenStart..<index]) {
                return true
            }
        }
        return false
    }

    public func hasAncestor(where predicate: (HTMLNode) -> Bool) -> Bool {
        var current = parent
        while let ancestor = current {
            if predicate(ancestor) {
                return true
            }
            current = ancestor.parent
        }
        return false
    }

    public var classList: [String] {
        guard let classAttribute = attributes["class"] else {
            return []
        }

        return classAttribute.split(whereSeparator: \.isWhitespace).map(String.init)
    }
}
