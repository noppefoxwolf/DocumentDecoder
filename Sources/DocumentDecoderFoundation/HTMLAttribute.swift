public import Foundation
#if canImport(UIKit)
public import UIKit
#endif

#if canImport(AppKit)
public import AppKit
#endif

public enum HTMLAttribute: CodableAttributedStringKey {
    public typealias Value = HTMLAttributeValue
    public static var name: String { "HTMLAttribute" }
}

public struct HTMLAttributeValue: Hashable, Codable, Sendable {
    public let attributes: [String: String]
}

#if canImport(ObjectiveC)
extension NSAttributedString.Key {
    static var html: NSAttributedString.Key { NSAttributedString.Key(HTMLAttribute.name) }
}

extension HTMLAttribute: ObjectiveCConvertibleAttributedStringKey {
    public static func objectiveCValue(for value: HTMLAttributeValue) throws -> HTMLAttributeObject {
        HTMLAttributeObject(
            attributes: value.attributes
        )
    }

    public static func value(for object: HTMLAttributeObject) throws -> HTMLAttributeValue {
        HTMLAttributeValue(
            attributes: object.attributes
        )
    }
}

public final class HTMLAttributeObject: NSObject {
    public let attributes: [String: String]

    init(attributes: [String: String]) {
        self.attributes = attributes
    }
}
#endif

extension AttributeScopes {
    public struct HTMLAttributes: AttributeScope {
        public let html: HTMLAttribute
        public let invisible: InvisibleAttribute
        public let ellipsis: EllipsisAttribute

        public let foundation: FoundationAttributes

        #if canImport(UIKit)
        public let uiKit: UIKitAttributes
        #endif

        #if canImport(AppKit)
        public let appKit: AppKitAttributes
        #endif
    }

    public var html: HTMLAttributes.Type { HTMLAttributes.self }
}

extension AttributeDynamicLookup {
    public subscript<T: AttributedStringKey>(
        dynamicMember keyPath: KeyPath<AttributeScopes.HTMLAttributes, T>
    ) -> T {
        return self[T.self]
    }
}
