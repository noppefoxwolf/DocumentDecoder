public import Foundation

public enum InvisibleAttribute: CodableAttributedStringKey {
    public typealias Value = String
    public static var name: String { "InvisibleAttribute" }
}

#if canImport(ObjectiveC)
extension NSAttributedString.Key {
    static var invisible: NSAttributedString.Key { NSAttributedString.Key(InvisibleAttribute.name) }
}

extension InvisibleAttribute: ObjectiveCConvertibleAttributedStringKey {
    public static func objectiveCValue(for value: String) throws -> InvisibleAttributeObject {
        InvisibleAttributeObject(originalString: value)
    }

    public static func value(for object: InvisibleAttributeObject) throws -> String {
        object.originalString
    }
}

public final class InvisibleAttributeObject: NSObject {
    public let originalString: String

    init(originalString: String) {
        self.originalString = originalString
    }
}
#endif
