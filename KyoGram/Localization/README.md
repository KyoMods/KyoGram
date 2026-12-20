# KyoGram localization

KyoGram settings use the language selected in **Settings → Language** in
Telegram, not the iPhone's region. Telegram's menu can offer new and
user-created language packs dynamically. The packaged language families
come from `Telegram/BUILD`: `en`, `ar`, `be`, `ca`, `de`, `es`, `fa`,
`fr`, `id`, `it`, `ko`, `ms`, `nl`, `pl`, `pt`, `ru`, `tr`, `uk` and
`uz`.

Settings pages use stable, namespaced keys with the original English and
Russian strings kept inline as fallbacks. The [settings reference](settings-reference.json)
and the [feature reference](feature-reference.json) list keys, both fallback
strings and source locations. The feature reference covers additional KyoGram
copy wired through the common resolver outside settings; it is not an
inventory of upstream Telegram or an assertion that all fork copy is already
wired. Settings and feature coverage are counted separately.
Native Telegram text, iOS permissions, brand names, exported data formats
and user-entered content are outside this catalog.

- Add translated copy to `Telegram/Telegram-iOS/<language>.lproj/KyoGram.strings`.
  Prefix the catalog key with `KyoGram.`, e.g.
  `"KyoGram.Settings.Title" = "Réglages de KyoGram";`.
- Leave an untranslated key out so users get the fallback. Preserve
  numbered tokens `{0}`, `{1}` etc.; they can be reordered. An empty value
  is not a translation. Keep every key on one line, using `\n` for line
  breaks. Do not copy English values into unfinished language packs.
- Changing a label or moving it to another file must not change its key.
  Add new keys with the same naming scheme. Search indexes the selected
  language as well as the existing English and Russian terms.

Regenerate the reference and check resources from the repository root:

```sh
python3 KyoGram/Localization/settings_catalog.py > KyoGram/Localization/settings-reference.json
python3 KyoGram/Localization/feature_catalog.py > KyoGram/Localization/feature-reference.json
python3 KyoGram/Localization/settings_catalog.py --check-tables
```

The packaged non-English/Russian tables are **partial**. The first release
localizes the main settings title and groups, and selected appearance links
in all packaged families, and all 383 settings keys in Ukrainian.
Untranslated content falls back instead of duplicating English values.
