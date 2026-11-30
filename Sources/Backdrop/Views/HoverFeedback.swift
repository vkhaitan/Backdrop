import SwiftUI
import AppKit

/// Adds pointing-hand cursor and clean native/Qt-style hover tinting without outer borders (macOS 12+ compatible).
struct HoverFeedbackModifier: ViewModifier {
    var scale: CGFloat = 1.02
    var showBackground: Bool = false
    var cornerRadius: CGFloat = 6

    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, showBackground ? 5 : 0)
            .padding(.vertical, showBackground ? 3 : 0)
            .background(
                showBackground && isHovered
                    ? Color.accentColor.opacity(0.14)
                    : Color.clear
            )
            .cornerRadius(showBackground ? cornerRadius : 0)
            .brightness(isHovered ? 0.08 : 0.0)
            .scaleEffect(isHovered ? scale : 1.0)
            .animation(.easeOut(duration: 0.12), value: isHovered)
            .onHover { hovering in
                isHovered = hovering
                if hovering {
                    NSCursor.pointingHand.push()
                } else {
                    NSCursor.pop()
                }
            }
    }
}

extension View {
    func hoverInteractive(scale: CGFloat = 1.02, showBackground: Bool = false, cornerRadius: CGFloat = 6) -> some View {
        modifier(HoverFeedbackModifier(scale: scale, showBackground: showBackground, cornerRadius: cornerRadius))
    }
}
