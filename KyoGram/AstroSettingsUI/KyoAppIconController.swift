import UIKit
import AccountContext
import AppBundle
import AstroSettings
import Display
import ItemListUI
import PresentationDataUtils
import SwiftSignalKit
import TelegramPresentationData

private enum KyoAppIconRow: ItemListNodeEntry {
    case icon(Int, KyoAppIcon, checked: Bool, enabled: Bool)
    case error

    var stableId: Int {
        switch self {
        case let .icon(index, _, _, _): return index
        case .error: return KyoAppIcon.allCases.count
        }
    }

    var section: ItemListSectionId { 0 }
    static func < (lhs: Self, rhs: Self) -> Bool { lhs.stableId < rhs.stableId }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        switch self {
        case let .icon(_, icon, checked, enabled):
            let select = arguments as! (KyoAppIcon) -> Void
            return ItemListCheckboxItem(presentationData: presentationData, systemStyle: astroSettingsSystemStyle(), icon: kyoAppIconThumbnail(icon), iconSize: CGSize(width: 32, height: 32), title: presentationData.strings.kyoAppIconTitle(icon.variantName), style: .right, checked: checked, enabled: enabled, zeroSeparatorInsets: false, sectionId: section, action: { select(icon) })
        case .error:
            let language = AstroSettingsLanguage(strings: presentationData.strings)
            return ItemListTextItem(presentationData: presentationData, text: .plain(language.text("AppIcon.ChangeFailed", "iOS couldn’t change the app icon. Try again.", "iOS не удалось изменить иконку приложения. Попробуйте ещё раз.")), sectionId: section)
        }
    }
}

private let kyoAppIconThumbnails = NSCache<NSString, UIImage>()

private func kyoAppIconThumbnail(_ icon: KyoAppIcon) -> UIImage? {
    let name = icon.rawValue as NSString
    if let cached = kyoAppIconThumbnails.object(forKey: name) { return cached }
    guard let image = UIImage(named: icon.rawValue, in: getAppBundle(), compatibleWith: nil) else { return nil }
    let size = CGSize(width: 32, height: 32)
    let rect = CGRect(origin: .zero, size: size)
    let rendered = UIGraphicsImageRenderer(size: size).image { _ in
        UIBezierPath(roundedRect: rect, cornerRadius: 7).addClip()
        image.draw(in: rect)
    }.withRenderingMode(.alwaysOriginal)
    kyoAppIconThumbnails.setObject(rendered, forKey: name)
    return rendered
}

func kyoAppIconController(context: AccountContext) -> ViewController {
    let bindings = context.sharedContext.applicationBindings
    let icons = KyoAppIcon.offered(registeredNames: bindings.getAvailableAlternateIcons().map(\.name))
    var selection = KyoAppIconSelection(alternateName: bindings.getAlternateIconName())
    let selectionSignal = ValuePromise(selection, ignoreRepeated: true)
    let select: (KyoAppIcon) -> Void = { icon in
        guard icons.contains(icon), selection.begin(icon) else { return }
        let requestID = selection.requestID
        selectionSignal.set(selection)
        bindings.requestSetAlternateIconName(icon.alternateName) { success in
            DispatchQueue.main.async {
                let needsReadback = selection.finish(requestID: requestID, success: success, alternateName: bindings.getAlternateIconName())
                selectionSignal.set(selection)
                guard needsReadback else { return }
                // Retry the getter only, never the action (a second request can
                // present a second system dialog). Ignore timers from old requests.
                for (delay, final) in [(0.25, false), (1.5, true)] {
                    DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                        guard selection.requestID == requestID else { return }
                        selection.reconcile(requestID: requestID, alternateName: bindings.getAlternateIconName(), final: final)
                        selectionSignal.set(selection)
                    }
                }
            }
        }
    }
    let state = combineLatest(context.sharedContext.presentationData, selectionSignal.get())
    |> map { presentation, value -> (ItemListControllerState, (ItemListNodeState, (KyoAppIcon) -> Void)) in
        let data = ItemListPresentationData(presentation)
        var rows = icons.enumerated().map { KyoAppIconRow.icon($0.offset, $0.element, checked: value.selected == $0.element, enabled: value.pending == nil) }
        if value.failed { rows.append(.error) }
        return (
            ItemListControllerState(presentationData: data, title: .text(presentation.strings.Appearance_AppIcon), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentation.strings.Common_Back)),
            (ItemListNodeState(presentationData: data, entries: rows, style: .blocks), select)
        )
    }
    let controller = ItemListController(context: context, state: state)
    let observeActive = MetaDisposable()
    let refresh = {
        selection.refresh(alternateName: bindings.getAlternateIconName())
        selectionSignal.set(selection)
    }
    controller.didAppear = { _ in
        refresh()
        observeActive.set((bindings.applicationIsActive |> distinctUntilChanged |> deliverOnMainQueue).start(next: { active in
            if active { refresh() }
        }))
    }
    controller.willDisappear = { _ in observeActive.set(nil) }
    return controller
}
