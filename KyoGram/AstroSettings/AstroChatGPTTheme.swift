extension AstroDetailedTheme {
    /// A transcript-style conversation: the incoming side flows into the page,
    /// while each outgoing turn retains its own rounded, neutral surface.
    /// Matching link and body ink opts into Telegram’s native link underlines.
    static func chatGPT(dark: Bool) -> Self {
        let corners = AstroAppearanceBubbleCorners(main: 18, auxiliary: 18, merge: false)
        if dark {
            return Self(
                accent: 0xECECEA,
                wallpaper: 0x212121,
                incomingFill: 0x212121,
                incomingText: 0xF3F3F1,
                incomingSecondary: 0xB9B9B5,
                incomingLink: 0xF3F3F1,
                outgoingFill: 0x333333,
                outgoingText: 0xF3F3F1,
                outgoingSecondary: 0xBFBFBB,
                outgoingLink: 0xF3F3F1,
                panelFill: 0x212121,
                inputFill: 0x303030,
                inputText: 0xF3F3F1,
                inputPlaceholder: 0xB4B4B0,
                inputStroke: 0x81817E,
                corners: corners
            )
        } else {
            return Self(
                accent: 0x242422,
                wallpaper: 0xFAFAF9,
                incomingFill: 0xFAFAF9,
                incomingText: 0x232321,
                incomingSecondary: 0x60605D,
                incomingLink: 0x232321,
                outgoingFill: 0xEAEAE8,
                outgoingText: 0x232321,
                outgoingSecondary: 0x555552,
                outgoingLink: 0x232321,
                panelFill: 0xFAFAF9,
                inputFill: 0xFFFFFF,
                inputText: 0x232321,
                inputPlaceholder: 0x62625E,
                inputStroke: 0x90908D,
                corners: corners
            )
        }
    }
}
