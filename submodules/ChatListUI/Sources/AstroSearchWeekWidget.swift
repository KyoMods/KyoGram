import Foundation
import UIKit
import AstroSettings
import TelegramPresentationData

/// A passive view of the device clock/calendar. It does not read calendars or contacts.
final class AstroSearchWeekWidget: UIView {
    private final class DayView: UIView {
        let weekday = UILabel()
        let number = UILabel()
        private var regularName = ""
        private var narrowName = ""

        func setWeekday(regular: String, narrow: String) {
            guard self.regularName != regular || self.narrowName != narrow else { return }
            self.regularName = regular
            self.narrowName = narrow
            self.setNeedsLayout()
        }

        override init(frame: CGRect) {
            super.init(frame: frame)
            self.isAccessibilityElement = true
            for label in [self.weekday, self.number] {
                label.isAccessibilityElement = false
                label.textAlignment = .center
                label.adjustsFontSizeToFitWidth = true
                label.minimumScaleFactor = 0.75
                self.addSubview(label)
            }
        }

        required init?(coder: NSCoder) { return nil }

        override func layoutSubviews() {
            super.layoutSubviews()
            let regularWidth = (self.regularName as NSString).size(withAttributes: [.font: self.weekday.font as UIFont]).width
            self.weekday.text = regularWidth + 4 <= self.bounds.width ? self.regularName : self.narrowName
            let weekdayHeight = ceil(self.weekday.font.lineHeight)
            let numberHeight = ceil(self.number.font.lineHeight)
            let y = floor((self.bounds.height - weekdayHeight - numberHeight) / 2)
            self.weekday.frame = CGRect(x: 0, y: y, width: self.bounds.width, height: weekdayHeight)
            self.number.frame = CGRect(x: 0, y: y + weekdayHeight, width: self.bounds.width, height: numberHeight)
            self.layer.cornerRadius = min(self.bounds.width, self.bounds.height) / 2
        }
    }

    var preferredHeightDidChange: (() -> Void)?
    private let clockLabel = UILabel()
    private let dateLabel = UILabel()
    private let days = (0..<7).map { _ in DayView(frame: .zero) }
    private var timer: Timer?
    private var theme: PresentationTheme?
    private var locale: Locale?

    override init(frame: CGRect) {
        super.init(frame: frame)
        self.isUserInteractionEnabled = false
        self.layer.cornerRadius = 24
        if #available(iOS 13.0, *) { self.layer.cornerCurve = .continuous }
        self.clockLabel.adjustsFontSizeToFitWidth = true
        self.clockLabel.minimumScaleFactor = 0.8
        self.dateLabel.adjustsFontSizeToFitWidth = true
        self.dateLabel.minimumScaleFactor = 0.85
        self.addSubview(self.clockLabel)
        self.addSubview(self.dateLabel)
        for day in self.days { self.addSubview(day) }
        self.accessibilityElements = [self.clockLabel, self.dateLabel] + self.days.map { $0 as UIView }
        self.updateFonts()
        for name in [UIApplication.significantTimeChangeNotification, UIApplication.didBecomeActiveNotification, NSLocale.currentLocaleDidChangeNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(self.updateClock), name: name, object: nil)
        }
    }

    required init?(coder: NSCoder) { return nil }

    deinit {
        self.timer?.invalidate()
        NotificationCenter.default.removeObserver(self)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        self.timer?.invalidate()
        self.timer = nil
        if self.window != nil { self.updateClock() }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.preferredContentSizeCategory != self.traitCollection.preferredContentSizeCategory {
            self.updateFonts()
            self.setNeedsLayout()
            self.preferredHeightDidChange?()
        }
        self.layer.borderWidth = 1 / max(1, self.traitCollection.displayScale)
    }

    private static func fonts(for traits: UITraitCollection) -> (clock: UIFont, date: UIFont, weekday: UIFont, number: UIFont) {
        func scaled(_ style: UIFont.TextStyle, _ font: UIFont) -> UIFont {
            return UIFontMetrics(forTextStyle: style).scaledFont(for: font, compatibleWith: traits)
        }
        return (
            scaled(.title3, .monospacedDigitSystemFont(ofSize: 21, weight: .semibold)),
            scaled(.subheadline, .systemFont(ofSize: 14, weight: .regular)),
            scaled(.caption2, .systemFont(ofSize: 11, weight: .medium)),
            scaled(.caption1, .monospacedDigitSystemFont(ofSize: 14, weight: .semibold))
        )
    }

    /// Before attaching a widget, use the same header strings and width as its real
    /// layout. Only measure strings if the keyboard leaves room for one header row
    /// but not two. When the widget is already visible the caller uses its own height.
    static func fits(width: CGFloat, topInset: CGFloat, resultsEnd: CGFloat, filterTop: CGFloat?, traits: UITraitCollection, languageCode: String, now: Date = Date()) -> Bool {
        guard width > 0 else { return false }
        let fonts = self.fonts(for: traits)
        func fitsHeader(clockWidth: CGFloat, dateWidth: CGFloat, stacked: Bool) -> Bool {
            let layout = AstroSearchWeekCardLayout(width: width, clockHeight: ceil(fonts.clock.lineHeight), dateHeight: ceil(fonts.date.lineHeight), clockWidth: clockWidth, dateWidth: dateWidth, weekdayHeight: ceil(fonts.weekday.lineHeight), numberHeight: ceil(fonts.number.lineHeight), accessibilitySize: stacked, rightToLeft: false)
            return AstroSearchWeekCardLayout.canShow(cardHeight: layout.height, topInset: topInset, resultsEnd: resultsEnd, filterTop: filterTop)
        }
        if fitsHeader(clockWidth: 0, dateWidth: 0, stacked: true) { return true }
        guard !traits.preferredContentSizeCategory.isAccessibilityCategory,
              fitsHeader(clockWidth: 0, dateWidth: 0, stacked: false) else { return false }
        let header = self.header(now: now, calendar: .autoupdatingCurrent, locale: Locale(identifier: languageCode))
        return fitsHeader(clockWidth: self.textWidth(header.clock, font: fonts.clock), dateWidth: self.textWidth(header.date, font: fonts.date), stacked: false)
    }

    private static func textWidth(_ text: String?, font: UIFont) -> CGFloat {
        return ceil(((text ?? "") as NSString).size(withAttributes: [.font: font]).width) + 1
    }

    private func updateFonts() {
        let fonts = Self.fonts(for: self.traitCollection)
        self.clockLabel.font = fonts.clock
        self.dateLabel.font = fonts.date
        for day in self.days {
            day.weekday.font = fonts.weekday
            day.number.font = fonts.number
            day.setNeedsLayout()
        }
    }

    func update(theme: PresentationTheme, languageCode: String, now: Date = Date()) {
        let locale = Locale(identifier: languageCode)
        guard self.theme !== theme || self.locale != locale else { return }
        self.theme = theme
        self.locale = locale
        self.semanticContentAttribute = NSParagraphStyle.defaultWritingDirection(forLanguage: languageCode) == .rightToLeft ? .forceRightToLeft : .forceLeftToRight
        self.backgroundColor = theme.list.itemBlocksBackgroundColor
        self.layer.borderColor = theme.list.itemBlocksSeparatorColor.withAlphaComponent(0.35).cgColor
        self.layer.borderWidth = 1 / max(1, self.traitCollection.displayScale)
        self.clockLabel.textColor = theme.list.itemPrimaryTextColor
        self.dateLabel.textColor = theme.list.itemSecondaryTextColor
        self.render(now: now)
    }

    private func layoutMetrics(width: CGFloat) -> AstroSearchWeekCardLayout {
        return AstroSearchWeekCardLayout(width: width, clockHeight: ceil(self.clockLabel.font.lineHeight), dateHeight: ceil(self.dateLabel.font.lineHeight), clockWidth: Self.textWidth(self.clockLabel.text, font: self.clockLabel.font), dateWidth: Self.textWidth(self.dateLabel.text, font: self.dateLabel.font), weekdayHeight: ceil(self.days[0].weekday.font.lineHeight), numberHeight: ceil(self.days[0].number.font.lineHeight), accessibilitySize: self.traitCollection.preferredContentSizeCategory.isAccessibilityCategory, rightToLeft: self.effectiveUserInterfaceLayoutDirection == .rightToLeft)
    }

    func preferredHeight(for width: CGFloat) -> CGFloat {
        return self.layoutMetrics(width: width).height
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let layout = self.layoutMetrics(width: self.bounds.width)
        let rtl = self.effectiveUserInterfaceLayoutDirection == .rightToLeft
        self.clockLabel.textAlignment = rtl ? .right : .left
        self.dateLabel.textAlignment = layout.date.minY >= layout.clock.maxY ? self.clockLabel.textAlignment : (rtl ? .left : .right)
        self.clockLabel.frame = layout.clock
        self.dateLabel.frame = layout.date
        for (day, frame) in zip(self.days, layout.days) { day.frame = frame }
    }

    @objc private func updateClock() {
        guard self.window != nil else { return }
        let now = Date()
        self.render(now: now)
        self.timer?.invalidate()
        let delay = 60 - now.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 60)
        let timer = Timer(fire: now.addingTimeInterval(delay), interval: 0, repeats: false) { [weak self] _ in self?.updateClock() }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private static func header(now: Date, calendar: Calendar, locale: Locale) -> (clock: String, date: String, formatter: DateFormatter) {
        let date = DateFormatter()
        date.locale = locale
        date.calendar = calendar
        date.timeZone = calendar.timeZone
        date.setLocalizedDateFormatFromTemplate("EEEEdMMM")
        // The clock respects the device's 12/24-hour preference; calendar text follows the in-app language.
        let time = DateFormatter()
        time.calendar = calendar
        time.timeZone = calendar.timeZone
        time.timeStyle = .short
        return (time.string(from: now), date.string(from: now), date)
    }

    private func render(now: Date) {
        guard let theme = self.theme, let locale = self.locale else { return }
        let calendar = Calendar.autoupdatingCurrent
        let dates = AstroSearchWeek.days(containing: now, calendar: calendar)
        let header = Self.header(now: now, calendar: calendar, locale: locale)
        let date = header.formatter
        let oldHeight = self.bounds.width > 0 ? self.preferredHeight(for: self.bounds.width) : nil
        self.clockLabel.text = header.clock
        self.dateLabel.text = header.date
        let number = DateFormatter()
        number.locale = locale
        number.calendar = calendar
        number.timeZone = calendar.timeZone
        number.setLocalizedDateFormatFromTemplate("d")
        let regularSymbols = (date.shortStandaloneWeekdaySymbols as [String]?) ?? calendar.shortStandaloneWeekdaySymbols
        let narrowSymbols = (date.veryShortStandaloneWeekdaySymbols as [String]?) ?? calendar.veryShortStandaloneWeekdaySymbols
        for (index, day) in self.days.enumerated() {
            guard dates.count == self.days.count else { day.isHidden = true; continue }
            let entry = dates[index]
            let weekday = calendar.component(.weekday, from: entry.date) - 1
            day.isHidden = false
            let narrow = narrowSymbols.indices.contains(weekday) ? narrowSymbols[weekday] : ""
            day.setWeekday(regular: regularSymbols.indices.contains(weekday) ? regularSymbols[weekday] : narrow, narrow: narrow)
            day.number.text = number.string(from: entry.date)
            day.accessibilityLabel = date.string(from: entry.date)
            day.accessibilityTraits = entry.isToday ? [.selected, .staticText] : [.staticText]
            // Use the theme's pre-paired foreground/fill rather than pink-on-pink in a custom dark theme.
            day.backgroundColor = entry.isToday ? theme.list.itemCheckColors.fillColor : .clear
            day.weekday.textColor = entry.isToday ? theme.list.itemCheckColors.foregroundColor : theme.list.itemSecondaryTextColor
            day.number.textColor = entry.isToday ? theme.list.itemCheckColors.foregroundColor : theme.list.itemPrimaryTextColor
        }
        self.setNeedsLayout()
        if let oldHeight, self.preferredHeight(for: self.bounds.width) != oldHeight {
            self.preferredHeightDidChange?()
        }
    }
}
