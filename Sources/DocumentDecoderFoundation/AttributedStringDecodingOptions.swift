public import Foundation
public import DocumentDecoder

public enum ElementDecodingAction: Sendable {
    case render
    case invisible
    case omit
    case replace(AttributedString)
}

public struct AttributedStringDecodingOptions: Sendable {
    public var elementAction: @Sendable (HTMLNode) -> ElementDecodingAction

    public init(
        elementAction: @escaping @Sendable (HTMLNode) -> ElementDecodingAction = Self.defaultElementAction(for:)
    ) {
        self.elementAction = elementAction
    }

    public static let `default` = Self()

    public func overriding(
        _ overrideAction: @escaping @Sendable (HTMLNode) -> ElementDecodingAction?
    ) -> Self {
        let base = self.elementAction
        var copy = self
        copy.elementAction = { node in
            overrideAction(node) ?? base(node)
        }
        return copy
    }

    public static func defaultElementAction(for node: HTMLNode) -> ElementDecodingAction {
        if node.hasClass(matching: { $0.lowercased() == "invisible" || $0.lowercased() == "reference-link-inline" }) ||
           (node.name?.lowercased() == "p" && node.hasClass(matching: { $0.lowercased() == "quote-inline" })) {
            return .invisible
        }
        return .render
    }
}
