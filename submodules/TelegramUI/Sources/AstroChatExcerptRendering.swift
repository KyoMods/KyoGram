import Foundation
import UIKit
import AstroSettings
import Postbox
import TelegramCore
import TelegramPresentationData

enum AstroOwnTextExportFormat: String, CaseIterable {
    case zip
    case png
    case html
    case json

    func title(strings: PresentationStrings) -> String {
        let tr: (String, String, String) -> String = { strings.kyoText($0, $1, $2) }
        switch self {
        case .zip: return tr("Chat.Export.Format.Zip", "ZIP Archive", "ZIP-архив")
        case .png: return tr("Chat.Export.Format.Png", "PNG Image", "Изображение PNG")
        case .html: return tr("Chat.Export.Format.Html", "HTML File", "Файл HTML")
        case .json: return tr("Chat.Export.Format.Json", "JSON File", "Файл JSON")
        }
    }
}

func astroMakeOwnTextExcerpt(_ messages: [Message]) -> AstroChatExcerpt? {
    return AstroChatExcerpt(rows: messages.map {
        AstroChatExcerpt.Row(id: $0.id.id, timestamp: $0.timestamp, isOutgoing: true, text: $0.text)
    })
}

/// Uses the app's disposable temp box. No artifact is retained in chat history or used as an attachment.
final class AstroExcerptTemporaryFile {
    private let file: EngineTempBoxFile
    var url: URL { URL(fileURLWithPath: self.file.path) }

    init(data: Data, format: AstroOwnTextExportFormat) throws {
        self.file = EngineTempBox.shared.tempFile(fileName: "ChatExcerpt.\(format.rawValue)")
        // The last strong reference is in the native save picker until it completes.
        do {
            try data.write(to: URL(fileURLWithPath: self.file.path), options: [.atomic, .completeFileProtection])
        } catch {
            EngineTempBox.shared.dispose(self.file)
            throw error
        }
    }

    deinit {
        EngineTempBox.shared.dispose(self.file)
    }
}

/// Renders passive text, not a screenshot or a WebView. Oversize excerpts fail without truncation.
func astroRenderTextExcerptPNG(_ excerpt: AstroChatExcerpt, strings: PresentationStrings) -> Data? {
    let width: CGFloat = 600
    let inset: CGFloat = 24
    let rowPadding: CGFloat = 16
    let titleAttributes: [NSAttributedString.Key: Any] = [
        .font: UIFont.systemFont(ofSize: 24, weight: .semibold),
        .foregroundColor: UIColor(white: 0.13, alpha: 1)
    ]
    let metaAttributes: [NSAttributedString.Key: Any] = [
        .font: UIFont.systemFont(ofSize: 14, weight: .medium),
        .foregroundColor: UIColor(white: 0.31, alpha: 1)
    ]
    let paragraph = NSMutableParagraphStyle()
    paragraph.lineBreakMode = .byCharWrapping
    let bodyAttributes: [NSAttributedString.Key: Any] = [
        .font: UIFont.systemFont(ofSize: 19),
        .paragraphStyle: paragraph,
        .foregroundColor: UIColor(white: 0.10, alpha: 1)
    ]
    let dateFormatter = ISO8601DateFormatter()
    let contentWidth = width - 2 * inset - 2 * rowPadding
    let drawingOptions: NSStringDrawingOptions = [.usesLineFragmentOrigin, .usesFontLeading]
    let textHeights = excerpt.rows.map { row -> CGFloat in
        let text = row.text as NSString
        return ceil(text.boundingRect(with: CGSize(width: contentWidth, height: .greatestFiniteMagnitude), options: drawingOptions, attributes: bodyAttributes, context: nil).height)
    }
    let top: CGFloat = 68
    let extraRowHeight: CGFloat = 60
    let height = top + textHeights.reduce(CGFloat.zero) { $0 + $1 + extraRowHeight }
    guard height.isFinite, height <= 3_800 else { return nil }

    let format = UIGraphicsImageRendererFormat()
    format.opaque = true
    format.scale = 1
    let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)
    return renderer.pngData { render in
        UIColor(white: 0.97, alpha: 1).setFill()
        render.fill(CGRect(x: 0, y: 0, width: width, height: height))
        (strings.kyoText("Chat.Export.ExcerptTitle", "Chat excerpt", "Фрагмент переписки") as NSString).draw(at: CGPoint(x: inset, y: inset), withAttributes: titleAttributes)
        var y: CGFloat = top
        for (row, textHeight) in zip(excerpt.rows, textHeights) {
            UIColor(red: 0.89, green: 0.94, blue: 1, alpha: 1).setFill()
            UIBezierPath(roundedRect: CGRect(x: inset, y: y, width: width - 2 * inset, height: textHeight + extraRowHeight - 12), cornerRadius: 12).fill()
            let date = dateFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(row.timestamp)))
            (date as NSString).draw(at: CGPoint(x: inset + rowPadding, y: y + 10), withAttributes: metaAttributes)
            (row.text as NSString).draw(with: CGRect(x: inset + rowPadding, y: y + 32, width: contentWidth, height: textHeight), options: drawingOptions, attributes: bodyAttributes, context: nil)
            y += textHeight + extraRowHeight
        }
    }
}
