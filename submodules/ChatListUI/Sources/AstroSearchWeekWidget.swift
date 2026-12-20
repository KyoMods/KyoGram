import Foundation
import UIKit
import AstroSettings
import TelegramPresentationData

/// A passive view of the device clock/calendar. It does not read calendars or contacts.
final class AstroSearchWeekWidget: UIView {
    static let height: CGFloat = 76
    private let topLabel = UILabel()
    private let dayLabels = (0..<7).map { _ in UILabel() }
    private var timer: Timer?
    private var theme: PresentationTheme? = nil
    private var locale: Locale?

    override init(frame: CGRect) {
        super.init(frame: frame)
        self.isUserInteractionEnabled = false
        self.layer.cornerRadius = 12

        self.topLabel.font = .preferredFont(forTextStyle: .headline)
        self.topLabel.adjustsFontSizeToFitWidth = true
        self.topLabel.adjustsFontForContentSizeCategory = true
        self.topLabel.minimumScaleFactor = 0.65
        self.topLabel.numberOfLines = 1
        self.topLabel.textAlignment = .center
        self.addSubview(self.topLabel)

        for label in self.dayLabels {
            label.font = .preferredFont(forTextStyle: .caption1)
            label.adjustsFontSizeToFitWidth = true
            label.adjustsFontForContentSizeCategory = true
            label.minimumScaleFactor = 0.6
            label.textAlignment = .center
            label.layer.cornerRadius = 6
            label.clipsToBounds = true
            self.addSubview(label)
        }

        self.timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        self.timer?.tolerance = 4
    }

    required init?(coder: NSCoder) { return nil }

    deinit {
        self.timer?.invalidate()
    }

    func update(theme: PresentationTheme, languageCode: String) {
        let locale = Locale(identifier: languageCode)
        guard self.theme !== theme || self.locale != locale else { return }
        self.theme = theme
        self.locale = locale
        self.refresh()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        self.topLabel.frame = CGRect(x: 8, y: 7, width: max(0, self.bounds.width - 16), height: 26)
        let width = max(0, self.bounds.width - 16) / 7
        for (index, label) in self.dayLabels.enumerated() {
            let position = self.effectiveUserInterfaceLayoutDirection == .rightToLeft ? self.dayLabels.count - 1 - index : index
            label.frame = CGRect(x: 8 + CGFloat(position) * width, y: 38, width: width, height: 29)
        }
    }

    private func refresh() {
        guard let theme = self.theme, let locale = self.locale else { return }
        let now = Date()
        let calendar = Calendar.autoupdatingCurrent
        let dates = AstroSearchWeek.days(containing: now, calendar: calendar)
        let date = DateFormatter()
        date.locale = locale
        date.calendar = calendar
        date.timeZone = calendar.timeZone
        date.setLocalizedDateFormatFromTemplate("EEEEdMMM")
        let time = DateFormatter()
        time.calendar = calendar
        time.timeZone = calendar.timeZone
        time.timeStyle = .short
        self.backgroundColor = theme.list.itemBlocksBackgroundColor
        self.topLabel.textColor = theme.list.itemPrimaryTextColor
        self.topLabel.text = "\(time.string(from: now))  ·  \(date.string(from: now))"
        if dates.count == 7 {
            let number = DateFormatter()
            number.locale = locale
            number.calendar = calendar
            number.timeZone = calendar.timeZone
            number.setLocalizedDateFormatFromTemplate("d")
            let symbols = (date.veryShortStandaloneWeekdaySymbols as [String]?) ?? calendar.veryShortStandaloneWeekdaySymbols
            for (day, label) in zip(dates, self.dayLabels) {
                let weekday = calendar.component(.weekday, from: day.date)
                let short = symbols.indices.contains(weekday - 1) ? symbols[weekday - 1] : ""
                label.text = "\(short) \(number.string(from: day.date))"
                label.accessibilityLabel = date.string(from: day.date)
                label.accessibilityTraits = day.isToday ? [.selected, .staticText] : [.staticText]
                label.textColor = day.isToday ? theme.list.itemAccentColor : theme.list.itemSecondaryTextColor
                label.backgroundColor = day.isToday ? theme.list.itemAccentColor.withAlphaComponent(0.14) : .clear
                label.isHidden = false
            }
        } else {
            for label in self.dayLabels {
                label.isHidden = true
            }
        }
    }
}
