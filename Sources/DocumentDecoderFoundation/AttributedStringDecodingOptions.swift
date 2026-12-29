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
    public var isEllipsis: @Sendable (HTMLNode) -> Bool
    public var decorate: @Sendable (HTMLNode, inout AttributeContainer) -> Void

    public init(
        elementAction: @escaping @Sendable (HTMLNode) -> ElementDecodingAction = { _ in .render },
        isEllipsis: @escaping @Sendable (HTMLNode) -> Bool = { _ in false },
        decorate: @escaping @Sendable (HTMLNode, inout AttributeContainer) -> Void = { _, _ in }
    ) {
        self.elementAction = elementAction
        self.isEllipsis = isEllipsis
        self.decorate = decorate
    }

    public static let standard = Self()

    public static let activityPub = Self(
        elementAction: { node in
            if node.hasClass(matching: { $0.lowercased() == "invisible" || $0.lowercased() == "reference-link-inline" }) ||
               (node.name?.lowercased() == "p" && node.hasClass(matching: { $0.lowercased() == "quote-inline" })) {
                return .invisible
            }
            return .render
        },
        isEllipsis: { node in
            node.hasClass(matching: { $0.lowercased().contains("ellipsis") })
        }
    )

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

    public func decorating(
        _ additionalDecorate: @escaping @Sendable (HTMLNode, inout AttributeContainer) -> Void
    ) -> Self {
        let base = self.decorate
        var copy = self
        copy.decorate = { node, attributes in
            base(node, &attributes)
            additionalDecorate(node, &attributes)
        }
        return copy
    }
}
