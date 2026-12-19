# AstroGram appearance presets (147)

Open **Settings → AstroGram Settings → Appearance Presets**. Use **Export
Appearance Preset…** to choose a destination in Files. Use **Import Appearance
Preset…** to open a matching .txt, see the exact values, then choose
**Apply This Preset** and confirm. Choosing a file or closing the preview never
changes settings. This does not read or write Telegram theme files.

The version 1 allowlist includes Shorter Folder Names, Compact Chats, One-Line
Message Previews (device-wide, including the other accounts on this device),
and the existing six Chat Effects plus Inline Message Buttons (for the
current account only). This does not export a theme's colors or wallpapers,
profile data, peer or account identifiers, IDs of selected folders, messages,
tokens, privacy settings or other app preferences. Upstream rendering,
accessibility and device capability checks still apply. Reopen an existing
chat to refresh settings that are read when its controls are created.

The format is a bounded UTF-8 text file headed “AstroGram Appearance Preset 1”.
Each named setting occurs exactly once and has only a boolean value (or
“stock”, “system” or “tinted” for inline buttons). Unknown, duplicate,
missing or malformed fields and unsupported versions are rejected as a
whole. Files is the only access path; AstroGram does not upload, sync or fetch
presets. Selecting a cloud Files location delegates reads or writes there to
that provider.
