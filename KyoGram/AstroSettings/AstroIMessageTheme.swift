// Local RGB tokens; switching this style does not change the message's transport.
extension AstroDetailedTheme {
    static func iMessage(dark: Bool) -> Self {
        // Preserve the tail and tighten only the joined edge of a sent/received run.
        let corners = AstroAppearanceBubbleCorners(main: 19, auxiliary: 6, merge: true)
        if dark {
            return Self(
                accent: 0x68ACFF, wallpaper: 0x0C0D10,
                incomingFill: 0x282A31, incomingText: 0xFFFFFF,
                incomingSecondary: 0xB7C0CF, incomingLink: 0x4C95ED,
                outgoingFill: 0x145CC4, outgoingText: 0xFFFFFF,
                outgoingSecondary: 0xEBF2FF, outgoingLink: 0xFFFFFF,
                panelFill: 0x0C0D10, inputFill: 0x1A1D23,
                inputText: 0xF3F4F7, inputPlaceholder: 0xA0AAB9,
                inputStroke: 0x656E7B, corners: corners
            )
        } else {
            // A slightly deeper sending blue keeps both the lettering and time legible.
            return Self(
                accent: 0x0759B6, wallpaper: 0xFCFCFF,
                incomingFill: 0xE7E8ED, incomingText: 0x171A20,
                incomingSecondary: 0x4C5665, incomingLink: 0x0064C8,
                outgoingFill: 0x1063CD, outgoingText: 0xFFFFFF,
                outgoingSecondary: 0xEDF4FF, outgoingLink: 0xFFFFFF,
                panelFill: 0xFCFCFF, inputFill: 0xFFFFFF,
                inputText: 0x171A20, inputPlaceholder: 0x515968,
                inputStroke: 0x808895, corners: corners
            )
        }
    }
}
