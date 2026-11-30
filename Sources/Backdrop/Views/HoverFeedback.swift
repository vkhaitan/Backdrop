import SwiftUI
import AppKit

/// Adds pointing-hand cursor, accent-color tinting, and subtle scale feedback on hover (macOS 12+ compatible).
struct HoverFeedbackModifier: ViewModifier {
    var scale: CGFloat = 1.04
    var showBackground: Bool = true
    var cornerRadius: CGFloat = 6

    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, showBackground ? 5 : 0)
            .padding(.vertical, showBackground ? 3 : 0)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(
                        showBackground && isHovered
                            ? Color.accentColor.opacity(0.18)
                            : Color.clear
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(
                        isHovered ? Color.accentColor.opacity(0.55) : Color.clear,
                        lineWidth: 1
                    )
            )
            .cornerRadius(cornerRadius)
            .brightness(isHovered ? 0.06 : 0.0)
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
    func hoverInteractive(scale: CGFloat = 1.04, showBackground: Bool = true, cornerRadius: CGFloat = 6) -> some View {
        modifier(HoverFeedbackModifier(scale: scale, showBackground: showBackground, cornerRadius: cornerRadius))
    }
}
