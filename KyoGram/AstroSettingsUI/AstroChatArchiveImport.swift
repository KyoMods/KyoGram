import Foundation
import AccountContext
import AstroChatArchive
import Display
import ItemListUI
import LegacyMediaPickerUI
import PresentationDataUtils
import SwiftSignalKit

private struct AstroArchivePreviewEntry: ItemListNodeEntry {
    let stableId: Int
    let text: String

    var section: ItemListSectionId { return self.stableId == 0 ? 0 : 1 }

    static func < (lhs: Self, rhs: Self) -> Bool { return lhs.stableId < rhs.stableId }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        return ItemListTextItem(presentationData: presentationData, text: .plain(self.text), sectionId: self.section)
    }
}

private func astroLocalArchivePreview(context: AccountContext, text: String) -> ViewController {
    var entries: [AstroArchivePreviewEntry] = []
    var remaining = text[...]
    while !remaining.isEmpty {
        let part = remaining.prefix(2048)
        entries.append(AstroArchivePreviewEntry(stableId: entries.count + 1, text: String(part)))
        remaining = remaining.dropFirst(part.count)
    }
    let finalEntries = entries
    let state = context.sharedContext.presentationData
    |> map { presentationData -> (ItemListControllerState, (ItemListNodeState, Bool)) in
        let data = ItemListPresentationData(presentationData)
        let language = AstroSettingsLanguage(strings: presentationData.strings)
        let notice = AstroArchivePreviewEntry(stableId: 0, text: language.text("ArchiveImport.LocalPreviewNoArchiveMessagesAre", "Local preview. No archive messages are added to Telegram, and nothing is sent.", "Это локальный просмотр. Сообщения из архива не добавляются в Telegram и никуда не отправляются."))
        let controller = ItemListControllerState(presentationData: data, title: .text(language.text("ArchiveImport.LocalArchivePreview", "Local Archive Preview", "Просмотр локального архива")), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back))
        return (controller, (ItemListNodeState(presentationData: data, entries: [notice] + finalEntries, style: .blocks), true))
    }
    return ItemListController(context: context, state: state)
}

func astroPickLocalArchive(context: AccountContext, parent: ViewController) {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    let language = AstroSettingsLanguage(strings: presentationData.strings)
    let picker = legacyICloudFilePicker(theme: presentationData.theme, documentTypes: ["public.plain-text", "public.zip-archive"], completion: { [weak parent] urls in
        guard urls.count == 1, let url = urls.first, url.isFileURL, let parent else { return }
        DispatchQueue.global(qos: .userInitiated).async { [weak parent] in
            let result = Result {
                let securityScoped = url.startAccessingSecurityScopedResource()
                defer {
                    if securityScoped { url.stopAccessingSecurityScopedResource() }
                }
                let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
                guard values.isRegularFile == true, values.isSymbolicLink == false, let size = values.fileSize,
                      size > 0, size <= AstroChatArchive.maxFileBytes else {
                    throw AstroChatArchive.Failure.size
                }
                let handle = try FileHandle(forReadingFrom: url)
                defer { try? handle.close() }
                // Bound bytes read independently of the provider's metadata.
                var data = Data()
                while data.count <= AstroChatArchive.maxFileBytes {
                    let available = AstroChatArchive.maxFileBytes + 1 - data.count
                    guard let chunk = try handle.read(upToCount: min(16 * 1024, available)), !chunk.isEmpty else { break }
                    data.append(chunk)
                }
                guard data.count <= AstroChatArchive.maxFileBytes else {
                    throw AstroChatArchive.Failure.size
                }
                switch url.pathExtension.lowercased() {
                case "txt":
                    return try AstroChatArchive.importTXT(data)
                case "zip":
                    return try AstroChatArchive.importOwnZIP(data)
                default:
                    throw AstroChatArchive.Failure.unsupportedArchive
                }
            }
            Queue.mainQueue().after(0.35, { [weak parent] in
                guard let parent, parent.view.window != nil else { return }
                switch result {
                case let .success(text):
                    parent.push(astroLocalArchivePreview(context: context, text: text))
                case .failure:
                    parent.present(textAlertController(context: context, title: language.text("ArchiveImport.CannotOpenThisArchive", "Cannot Open This Archive", "Не удалось открыть архив"), text: language.text("ArchiveImport.ChooseAKyogramMessageZipOr", "Choose a KyoGram message ZIP or a UTF-8 .txt file up to 64 KB. Other archive formats are not supported.", "Выберите ZIP-архив сообщений KyoGram или текстовый файл .txt в кодировке UTF-8 размером до 64 КБ. Другие форматы не поддерживаются."), actions: [
                        TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_OK, action: {})
                    ]), in: .window(.root))
                }
            })
        }
    })
    parent.present(picker, in: .window(.root))
}
