import SwiftUI
import AppKit

/// Adds pointing-hand cursor and subtle scale/opacity/highlight feedback on hover (macOS 12+ compatible).
struct HoverFeedbackModifier: ViewModifier {
    var scale: CGFloat = 1.04
    var showBackground: Bool = false
    var cornerRadius: CGFloat = 6

    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, showBackground ? 5 : 0)
            .padding(.vertical, showBackground ? 3 : 0)
            .background(
                showBackground && isHovered
                    ? Color.primary.opacity(0.08)
                    : Color.clear
            )
            .cornerRadius(cornerRadius)
            .scaleEffect(isHovered ? scale : 1.0)
            .opacity(isHovered ? 1.0 : 0.92)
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
    func hoverInteractive(scale: CGFloat = 1.04, showBackground: Bool = false, cornerRadius: CGFloat = 6) -> some View {
        modifier(HoverFeedbackModifier(scale: scale, showBackground: showBackground, cornerRadius: cornerRadius))
    }
}
