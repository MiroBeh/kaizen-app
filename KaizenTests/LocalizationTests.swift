import Foundation
import Testing

@testable import Kaizen

@Suite("Localization")
struct LocalizationTests {

    private static let english = Locale(identifier: "en")
    private static let german = Locale(identifier: "de")

    private func day(_ month: Int, _ day: Int, hour: Int = 18, minute: Int = 30) -> Date {
        Fixture.calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    @Test("The HUD date keeps its day-month-year shape and takes its month name from the language")
    func hudDateMonthNames() {
        let calendar = Fixture.calendar
        #expect(day(9, 24).hudDate(locale: Self.english, calendar: calendar) == "24 SEP 2026")
        #expect(day(9, 24).hudDate(locale: Self.german, calendar: calendar) == "24 SEP 2026")
        #expect(day(10, 24).hudDate(locale: Self.english, calendar: calendar) == "24 OCT 2026")
        #expect(day(10, 24).hudDate(locale: Self.german, calendar: calendar) == "24 OKT 2026")
        // German abbreviates with a period (`Okt.`) and spells March `März`;
        // neither reads right in an all-caps HUD row.
        #expect(day(3, 3).hudDate(locale: Self.german, calendar: calendar) == "3 MÄR 2026")
        for month in 1...12 {
            #expect(!day(month, 1).hudDate(locale: Self.german, calendar: calendar).contains("."))
        }
    }

    @Test("Today and yesterday are words, and translate")
    func dayLabels() {
        let now = day(10, 24)
        let calendar = Fixture.calendar
        #expect(day(10, 24, hour: 7).hudDayLabel(relativeTo: now, calendar: calendar, locale: Self.english) == "TODAY")
        #expect(day(10, 24, hour: 7).hudDayLabel(relativeTo: now, calendar: calendar, locale: Self.german) == "HEUTE")
        #expect(day(10, 23).hudDayLabel(relativeTo: now, calendar: calendar, locale: Self.english) == "YESTERDAY")
        #expect(day(10, 23).hudDayLabel(relativeTo: now, calendar: calendar, locale: Self.german) == "GESTERN")
        #expect(day(10, 20).hudDayLabel(relativeTo: now, calendar: calendar, locale: Self.german) == "20 OKT 2026")
    }

    @Test("The time of day stays 24-hour whatever the language")
    func timeIsTwentyFourHour() {
        let evening = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 24, hour: 18, minute: 30))!
        #expect(evening.hudTime == "18:30")
    }

    /// Reads what ships, not the catalog source: a key only counts once the
    /// build has compiled it. The catalog gives every key an explicit English
    /// value, which is what puts it in the English table this walks.
    @Test("Every English string has a German one", arguments: ["app", "widget"])
    func germanIsComplete(target: String) throws {
        let app = Bundle.main.bundleURL
        let bundle = target == "app" ? app : app.appending(path: "PlugIns/KaizenWidget.appex")

        let english = Self.table(bundle, "en", "strings")
        let german = Self.table(bundle, "de", "strings")
        #expect(!english.isEmpty, "no English table in \(bundle.lastPathComponent)")
        for key in english.keys.sorted() {
            #expect((german[key] as? String)?.isEmpty == false, "no German for \"\(key)\"")
        }

        let germanPlurals = Self.table(bundle, "de", "stringsdict")
        for (key, entry) in Self.table(bundle, "en", "stringsdict") {
            let missing = Self.pluralForms(entry).subtracting(Self.pluralForms(germanPlurals[key] ?? [:]))
            #expect(missing.isEmpty, "German \"\(key)\" lacks plural forms \(missing.sorted())")
        }
    }

    private static func table(_ bundle: URL, _ language: String, _ kind: String) -> [String: Any] {
        let url = bundle.appending(path: "\(language).lproj/Localizable.\(kind)")
        return NSDictionary(contentsOf: url) as? [String: Any] ?? [:]
    }

    /// `one`, `other`: the forms under the entry's plural rule.
    private static func pluralForms(_ entry: Any) -> Set<String> {
        let rules = (entry as? [String: Any])?.values.compactMap { $0 as? [String: Any] } ?? []
        return Set(rules.flatMap(\.keys).filter { !$0.hasPrefix("NSString") })
    }

    @Test("Numbers keep the HUD's point and comma in every language")
    func numbersArePinned() {
        #expect(2450.hudGrouped == "2,450")
        #expect(77.5.hudSetWeight == "77.5")
        #expect(SetWeightInput("82,4") == .kilograms(82.4))
    }
}
