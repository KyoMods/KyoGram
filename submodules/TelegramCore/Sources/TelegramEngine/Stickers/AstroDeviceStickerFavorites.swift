import Foundation
import Postbox
import SwiftSignalKit

/// An account's own Postbox stores only installed pack/file identifiers, not a copied sticker.
public struct AstroDeviceStickerFavorite: Codable, Equatable {
    public static let collectionId: Int32 = 1_041_410
    public static let groupId = "astroDeviceStickerFavorites"
    public static let title = "Stickers on This Device"
    public static let limit = 128

    public let packId: Int64
    public let fileId: Int64

    public init(packId: Int64, fileId: Int64) {
        self.packId = packId
        self.fileId = fileId
    }

    public var isValid: Bool { self.packId != 0 && self.fileId != 0 }

    public static func displayOrder(references: [Self], availableInPack: [Int64: Set<Int64>]) -> [Self] {
        var seen = Set<Int64>()
        var result: [Self] = []
        for reference in references where reference.isValid && availableInPack[reference.packId]?.contains(reference.fileId) == true && seen.insert(reference.fileId).inserted {
            result.append(reference)
            if result.count == Self.limit { break }
        }
        return result
    }
}

public enum AstroDeviceStickerFavoriteResult {
    case saved
    case limitReached
    case unavailable
}

public func astroDeviceStickerFavoriteState(postbox: Postbox, fileId: MediaId, installedPack: ItemCollectionId?) -> Signal<(saved: Bool, canAdd: Bool), NoError> {
    guard fileId.namespace == Namespaces.Media.CloudFile else { return .single((false, false)) }
    return postbox.transaction { transaction in
        let key = RecentMediaItemId(fileId).rawValue
        let saved = transaction.getOrderedItemListItem(collectionId: AstroDeviceStickerFavorite.collectionId, itemId: key) != nil
        let canAdd: Bool
        if let installedPack, installedPack.namespace == Namespaces.ItemCollection.CloudStickerPacks {
            canAdd = transaction.getItemCollectionInfo(collectionId: installedPack) != nil
        } else {
            canAdd = false
        }
        return (saved: saved, canAdd: canAdd)
    }
}

public func astroSetDeviceStickerFavorite(postbox: Postbox, fileId: MediaId, installedPack: ItemCollectionId?, saved: Bool) -> Signal<AstroDeviceStickerFavoriteResult, NoError> {
    guard fileId.namespace == Namespaces.Media.CloudFile else { return .single(.unavailable) }
    return postbox.transaction { transaction in
        let key = RecentMediaItemId(fileId).rawValue
        let collection = AstroDeviceStickerFavorite.collectionId
        if !saved {
            transaction.removeOrderedItemListItem(collectionId: collection, itemId: key)
            return .saved
        }
        guard let installedPack, installedPack.namespace == Namespaces.ItemCollection.CloudStickerPacks,
              transaction.getItemCollectionInfo(collectionId: installedPack) != nil,
              let resolved = transaction.getItemCollectionItems(collectionId: installedPack).compactMap({ $0 as? StickerPackItem }).first(where: { $0.file.fileId == fileId }),
              resolved.file.isSticker, !resolved.file.isCustomEmoji, !resolved.file.isPremiumSticker else {
            return .unavailable
        }
        let reference = AstroDeviceStickerFavorite(packId: installedPack.id, fileId: fileId.id)
        guard reference.isValid, let contents = CodableEntry(reference) else { return .unavailable }
        let existing = transaction.getOrderedListItems(collectionId: collection)
        // A missing file or one that became ineligible inside an installed
        // pack must not silently consume a device-only slot.
        let references = existing.compactMap { $0.contents.get(AstroDeviceStickerFavorite.self) }.filter(\.isValid)
        var availableInPack: [Int64: Set<Int64>] = [:]
        for pack in Set(references.map(\.packId)) {
            let packId = ItemCollectionId(namespace: Namespaces.ItemCollection.CloudStickerPacks, id: pack)
            guard transaction.getItemCollectionInfo(collectionId: packId) != nil else { continue }
            availableInPack[pack] = Set(transaction.getItemCollectionItems(collectionId: packId).compactMap { item -> Int64? in
                guard let sticker = (item as? StickerPackItem)?.file, sticker.isSticker,
                      !sticker.isCustomEmoji, !sticker.isPremiumSticker,
                      sticker.fileId.namespace == Namespaces.Media.CloudFile else { return nil }
                return sticker.fileId.id
            })
        }
        let eligibleIds = Set(AstroDeviceStickerFavorite.displayOrder(references: references, availableInPack: availableInPack).map(\.fileId))
        var seen = Set<Int64>()
        let retained = existing.filter { entry in
            guard let reference = entry.contents.get(AstroDeviceStickerFavorite.self), reference.isValid,
                  availableInPack[reference.packId]?.contains(reference.fileId) == true,
                  eligibleIds.contains(reference.fileId) else { return false }
            return seen.insert(reference.fileId).inserted
        }
        let isDuplicate = retained.contains { $0.id == key }
        guard retained.count < AstroDeviceStickerFavorite.limit || isDuplicate else { return .limitReached }
        if retained.count != existing.count {
            transaction.replaceOrderedItemListItems(collectionId: collection, items: retained)
        }
        transaction.addOrMoveToFirstPositionOrderedItemListItem(collectionId: collection, item: OrderedItemListEntry(id: key, contents: contents), removeTailIfCountExceeds: AstroDeviceStickerFavorite.limit)
        return .saved
    }
}
