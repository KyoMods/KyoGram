def extension_entitlements(plist_fragment, telegram_bundle_id, telegram_app_group_id, telegram_team_id, name, bundle_suffix):
    extension_bundle_id = "{}.{}".format(telegram_bundle_id, bundle_suffix)
    identity_fragment = "" if telegram_team_id == "" else """
    <key>application-identifier</key>
    <string>{telegram_team_id}.{extension_bundle_id}</string>
    <key>com.apple.developer.team-identifier</key>
    <string>{telegram_team_id}</string>
    <key>keychain-access-groups</key>
    <array>
        <string>{telegram_team_id}.{telegram_bundle_id}</string>
    </array>
""".format(
        telegram_team_id=telegram_team_id,
        extension_bundle_id=extension_bundle_id,
        telegram_bundle_id=telegram_bundle_id,
    )
    plist_fragment(
        name=name,
        extension="entitlements",
        template="""
    <key>com.apple.security.application-groups</key>
    <array>
        <string>{telegram_app_group_id}</string>
    </array>
""".format(telegram_app_group_id=telegram_app_group_id) + identity_fragment,
    )

def define_extension_entitlements(plist_fragment, telegram_bundle_id, telegram_app_group_id, telegram_team_id):
    for name, suffix in [
        ("ShareExtensionEntitlements", "Share"),
        ("NotificationContentExtensionEntitlements", "NotificationContent"),
        ("WidgetExtensionEntitlements", "Widget"),
        ("IntentsExtensionEntitlements", "SiriIntents"),
        ("BroadcastUploadExtensionEntitlements", "BroadcastUpload"),
        ("NotificationServiceExtensionEntitlements", "NotificationService"),
    ]:
        extension_entitlements(
            plist_fragment, telegram_bundle_id, telegram_app_group_id, telegram_team_id, name, suffix
        )
