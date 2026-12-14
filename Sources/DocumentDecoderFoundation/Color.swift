#if canImport(UIKit)
public import UIKit
public typealias Color = UIColor
#elseif canImport(AppKit)
public import AppKit
public typealias Color = NSColor
extension Color {
    static var tintColor: Color {
        Color.controlAccentColor
    }
}
#endif
