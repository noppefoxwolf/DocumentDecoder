enum HTMLStringDecoder {
    static func decode(_ string: String) -> String {
        let utf8 = string.utf8
        guard utf8.contains(0x26) else { return string } // '&'

        var result = ""
        result.reserveCapacity(utf8.count)

        let endIndex = utf8.endIndex
        var lastIndex = utf8.startIndex
        var index = lastIndex

        while index < endIndex {
            guard utf8[index] == 0x26 else { // '&'
                utf8.formIndex(after: &index)
                continue
            }

            let ampIndex = index
            var cursor = utf8.index(after: ampIndex)

            if cursor < endIndex && utf8[cursor] == 0x23 { // '#'
                utf8.formIndex(after: &cursor)
                var isHex = false
                if cursor < endIndex && (utf8[cursor] == 0x78 || utf8[cursor] == 0x58) { // 'x' / 'X'
                    isHex = true
                    utf8.formIndex(after: &cursor)
                }

                let digitsStart = cursor
                var codePoint: UInt32 = 0
                var overflow = false

                if isHex {
                    while cursor < endIndex, let digit = hexValue(utf8[cursor]) {
                        if codePoint > 0x10FFFF {
                            overflow = true
                        } else {
                            codePoint = (codePoint &<< 4) | digit
                        }
                        utf8.formIndex(after: &cursor)
                    }
                } else {
                    while cursor < endIndex, let digit = decimalValue(utf8[cursor]) {
                        if codePoint > 0x10FFFF {
                            overflow = true
                        } else {
                            codePoint = codePoint &* 10 &+ digit
                        }
                        utf8.formIndex(after: &cursor)
                    }
                }

                if cursor > digitsStart, cursor < endIndex, utf8[cursor] == 0x3B { // ';'
                    let afterSemi = utf8.index(after: cursor)
                    if !overflow, let scalar = UnicodeScalar(codePoint) {
                        result += string[lastIndex..<ampIndex]
                        result.unicodeScalars.append(scalar)
                        lastIndex = afterSemi
                    }
                    index = afterSemi
                    continue
                }
            } else {
                let nameStart = cursor
                while cursor < endIndex && isASCIIAlphanumeric(utf8[cursor]) {
                    utf8.formIndex(after: &cursor)
                }

                if cursor > nameStart, cursor < endIndex, utf8[cursor] == 0x3B { // ';'
                    let afterSemi = utf8.index(after: cursor)
                    let entity = String(string[nameStart..<cursor])
                    if let decoded = entiries[entity] {
                        result += string[lastIndex..<ampIndex]
                        result += decoded
                        lastIndex = afterSemi
                    }
                    index = afterSemi
                    continue
                }
            }

            index = utf8.index(after: ampIndex)
        }

        if lastIndex == utf8.startIndex {
            return string
        }

        result += string[lastIndex..<endIndex]
        return result
    }

    @inline(__always)
    private static func isASCIIAlphanumeric(_ byte: UInt8) -> Bool {
        (byte >= 0x30 && byte <= 0x39) // '0'...'9'
            || (byte >= 0x41 && byte <= 0x5A) // 'A'...'Z'
            || (byte >= 0x61 && byte <= 0x7A) // 'a'...'z'
    }

    @inline(__always)
    private static func decimalValue(_ byte: UInt8) -> UInt32? {
        guard byte >= 0x30 && byte <= 0x39 else { return nil }
        return UInt32(byte - 0x30)
    }

    @inline(__always)
    private static func hexValue(_ byte: UInt8) -> UInt32? {
        if byte >= 0x30 && byte <= 0x39 { return UInt32(byte - 0x30) }
        if byte >= 0x41 && byte <= 0x46 { return UInt32(byte - 0x41 + 10) }
        if byte >= 0x61 && byte <= 0x66 { return UInt32(byte - 0x61 + 10) }
        return nil
    }
}
