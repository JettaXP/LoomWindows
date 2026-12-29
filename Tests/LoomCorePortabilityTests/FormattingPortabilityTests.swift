import Dispatch
import Foundation
import LoomCore
import XCTest

final class FormattingPortabilityTests: XCTestCase {
    private final class FixedEnvironment: LoomEnvironment {
        let loomLocale: Locale
        let loomTimeZone: TimeZone

        init(locale: String, timeZoneSeconds: Int = 0) {
            loomLocale = Locale(identifier: locale)
            loomTimeZone = TimeZone(secondsFromGMT: timeZoneSeconds) ?? .current
        }

        func localized(_ key: String) -> String { key }
    }

    private final class ComparisonResults {
        private let lock = NSLock()
        private var mismatches = 0

        func record(_ matches: Bool) {
            guard !matches else { return }
            lock.lock()
            mismatches += 1
            lock.unlock()
        }

        var count: Int {
            lock.lock()
            defer { lock.unlock() }
            return mismatches
        }
    }

    private static func evaluate(_ builtin: Builtin, _ arguments: [Value], environment: FixedEnvironment, file: StaticString = #filePath, line: UInt = #line) -> Value {
        let document = Document(
            state: [StateSlot(name: "out", initial: .null)],
            exprs: [Expr(code: arguments.map(Instr.push) + [.call(builtin, UInt8(arguments.count))])],
            actions: [Action(ops: [.set(slot: 0, expr: 0)])],
            nodes: [Node(kind: .text)],
            handlers: [Handler(name: "run", parameters: 0, action: 0)]
        )
        let runtime = LoomRuntime(document: document, environment: environment, trust: .app)
        XCTAssertTrue(runtime.handle("run"), file: file, line: line)
        _ = runtime.flush()
        XCTAssertNil(runtime.exceeded, file: file, line: line)
        return runtime.value(of: "out") ?? .null
    }

    private static func expectedDuration(_ seconds: Double, locale: Locale) -> String? {
        #if os(Windows)
        return Duration.UnitsFormatStyle(allowedUnits: [.days, .hours, .minutes, .seconds], width: .abbreviated, maximumUnitCount: 2).locale(locale).format(.seconds(seconds))
        #else
        let formatter = DateComponentsFormatter()
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        formatter.calendar = calendar
        formatter.allowedUnits = [.day, .hour, .minute, .second]
        formatter.unitsStyle = .abbreviated
        formatter.maximumUnitCount = 2
        return formatter.string(from: seconds)
        #endif
    }

    func testNumberCurrencyAndDateKeepLocaleAndTimeZone() {
        for locale in ["en_US", "de_DE", "ru_RU", "ja_JP", "ar_SA"] {
            for offset in [0, 10_800, -18_000] {
                let environment = FixedEnvironment(locale: locale, timeZoneSeconds: offset)
                let number = NumberFormatter()
                number.locale = environment.loomLocale
                number.numberStyle = .decimal
                number.maximumFractionDigits = 1
                XCTAssertEqual(Self.evaluate(.formatNumber, [.double(1234.56), .int(1)], environment: environment).asString, number.string(from: NSNumber(value: 1234.56)))
                let currency = NumberFormatter()
                currency.locale = environment.loomLocale
                currency.numberStyle = .currency
                currency.currencyCode = "USD"
                XCTAssertEqual(Self.evaluate(.formatCurrency, [.double(19.5), .string("USD")], environment: environment).asString, currency.string(from: NSNumber(value: 19.5)))
                let date = DateFormatter()
                date.locale = environment.loomLocale
                date.timeZone = environment.loomTimeZone
                date.dateStyle = .medium
                date.timeStyle = .short
                XCTAssertEqual(Self.evaluate(.formatDate, [.int(1_700_000_000), .string("dateTime")], environment: environment), .string(date.string(from: Date(timeIntervalSince1970: 1_700_000_000))))
            }
        }
    }

    func testRelativeDatesUseExplicitReferenceLocaleAndCalendar() throws {
        let reference = Date(timeIntervalSince1970: 1_710_054_000)
        for locale in ["en_US", "de_DE", "ru_RU", "ja_JP", "ar_SA"] {
            for offset in [0, 10_800, -18_000] {
                let environment = FixedEnvironment(locale: locale, timeZoneSeconds: offset)
                for delta in [-86_400.0, -3_600, 0, 60, 86_400, 31_536_000] {
                    let date = reference.addingTimeInterval(delta)
                    let expected: String
                    #if os(Windows)
                    var calendar = Calendar(identifier: .gregorian)
                    calendar.timeZone = environment.loomTimeZone
                    expected = Date.AnchoredRelativeFormatStyle(anchor: date, presentation: .numeric, unitsStyle: .wide, locale: environment.loomLocale, calendar: calendar).format(reference)
                    #else
                    if #available(macOS 10.15, *) {
                        let formatter = RelativeDateTimeFormatter()
                        formatter.locale = environment.loomLocale
                        var calendar = Calendar(identifier: .gregorian)
                        calendar.timeZone = environment.loomTimeZone
                        formatter.calendar = calendar
                        expected = formatter.localizedString(for: date, relativeTo: reference)
                    } else {
                        expected = try XCTUnwrap(Self.expectedDuration(abs(delta), locale: environment.loomLocale))
                    }
                    #endif
                    XCTAssertEqual(Self.evaluate(.relativeDate, [.double(date.timeIntervalSince1970), .double(reference.timeIntervalSince1970)], environment: environment), .string(expected))
                }
            }
        }
        let environment = FixedEnvironment(locale: "en_US")
        if #available(macOS 10.15, *) {
            XCTAssertEqual(Self.evaluate(.relativeDate, [.int(1_700_000_000), .int(1_700_003_600)], environment: environment), .string("1 hour ago"))
            XCTAssertEqual(Self.evaluate(.relativeDate, [.int(1_700_086_400), .int(1_700_000_000)], environment: environment), .string("in 1 day"))
        }
    }

    func testDurationsKeepUnitsBoundsAndZeroHandling() throws {
        for locale in ["en_US", "de_DE", "ru_RU", "ja_JP", "ar_SA"] {
            let environment = FixedEnvironment(locale: locale)
            for seconds in [0.0, 0.5, 0.9, 45, 60, 90, 3_599, 3_661, 86_399, 90_061, 253_402_300_799] {
                let expected = try XCTUnwrap(Self.expectedDuration(seconds, locale: environment.loomLocale))
                XCTAssertFalse(expected.isEmpty)
                XCTAssertEqual(Self.evaluate(.formatDuration, [.double(seconds)], environment: environment), .string(expected))
            }
        }
        #if os(Windows)
        let environment = FixedEnvironment(locale: "en_US")
        XCTAssertEqual(Self.evaluate(.formatDuration, [.int(0)], environment: environment), .string("0 sec"))
        XCTAssertEqual(Self.evaluate(.formatDuration, [.int(90)], environment: environment), .string("1 min, 30 sec"))
        XCTAssertEqual(Self.evaluate(.formatDuration, [.int(3_661)], environment: environment), .string("1 hr, 1 min"))
        #endif
    }

    func testFileSizesKeepOriginalDecimalScaleAndSingleFraction() throws {
        if #available(macOS 10.15, *) {
            let fixtures: [(Double, Double, UnitInformationStorage)] = [
                (0, 0, .bytes), (0.5, 0.5, .bytes), (1, 1, .bytes), (512, 512, .bytes),
                (999.9, 999.9, .bytes), (1_000, 1, .kilobytes), (1_024, 1.024, .kilobytes),
                (1_500, 1.5, .kilobytes), (1_560, 1.56, .kilobytes), (999_999, 999.999, .kilobytes),
                (1_000_000, 1, .megabytes), (2_500_000, 2.5, .megabytes),
                (3_410_000_000, 3.41, .gigabytes), (1_234_000_000_000, 1.234, .terabytes),
                (5_000_000_000_000_000, 5, .petabytes),
            ]
            for locale in ["en_US", "de_DE", "ru_RU", "ja_JP", "ar_SA"] {
                let environment = FixedEnvironment(locale: locale)
                for (bytes, count, unit) in fixtures {
                    let expected: String
                    #if os(Windows)
                    let formatter = NumberFormatter()
                    formatter.locale = environment.loomLocale
                    formatter.numberStyle = .decimal
                    formatter.maximumFractionDigits = 1
                    expected = try XCTUnwrap(formatter.string(from: NSNumber(value: count))) + " " + unit.symbol
                    #else
                    let measurement = Measurement<UnitInformationStorage>(value: count, unit: unit)
                    let formatter = MeasurementFormatter()
                    formatter.locale = environment.loomLocale
                    formatter.unitOptions = .providedUnit
                    formatter.numberFormatter.maximumFractionDigits = 1
                    expected = formatter.string(from: measurement)
                    #endif
                    XCTAssertEqual(Self.evaluate(.formatFileSize, [.double(bytes)], environment: environment), .string(expected), "\(locale): \(bytes)")
                }
            }
        }
    }

    func testFileSizesKeepFullFiniteDoubleRange() throws {
        let environment = FixedEnvironment(locale: "en_US")
        for bytes in [Double(Int64.max), 1e30, Double.greatestFiniteMagnitude] {
            let text = try XCTUnwrap(Self.evaluate(.formatFileSize, [.double(bytes)], environment: environment).asString)
            XCTAssertFalse(text.isEmpty)
            XCTAssertLessThan(text.utf8.count, LoomRuntimeLimits.stringBytes)
            XCTAssertFalse(text.contains("∞"))
            XCTAssertFalse(text.lowercased().contains("inf"))
            #if os(Windows)
            XCTAssertTrue(text.hasSuffix(" PB"))
            #endif
        }
    }

    func testFormattingRejectsInvalidAndNonFiniteInputs() {
        let environment = FixedEnvironment(locale: "en_US")
        for builtin in [Builtin.formatDuration, .formatFileSize, .formatDate, .relativeDate] {
            for input in [Value.null, .string("invalid"), .list([]), .double(.nan), .double(.infinity), .double(-.infinity)] {
                XCTAssertEqual(Self.evaluate(builtin, [input, .int(0)], environment: environment), .null)
            }
        }
        for builtin in [Builtin.formatDuration, .formatFileSize] {
            XCTAssertEqual(Self.evaluate(builtin, [.int(-1)], environment: environment), .null)
        }
        XCTAssertEqual(Self.evaluate(.formatDuration, [.int(253_402_300_800)], environment: environment), .null)
        XCTAssertEqual(Self.evaluate(.relativeDate, [.int(0)], environment: environment), .null)
        XCTAssertEqual(Self.evaluate(.relativeDate, [.int(0), .double(.nan)], environment: environment), .null)
        XCTAssertEqual(Self.evaluate(.relativeDate, [.int(0), .int(253_402_300_800)], environment: environment), .null)
        XCTAssertEqual(Self.evaluate(.relativeDate, [.int(-253_402_300_800), .int(0)], environment: environment), .null)
    }

    func testConcurrentFormattingDoesNotMixLocalesOrReferences() {
        let environments = [FixedEnvironment(locale: "en_US"), FixedEnvironment(locale: "de_DE", timeZoneSeconds: 3_600), FixedEnvironment(locale: "ja_JP", timeZoneSeconds: 32_400)]
        let calls: [(Builtin, [Value])] = [
            (.formatFileSize, [.double(2_500_000)]),
            (.formatDuration, [.int(3_661)]),
            (.relativeDate, [.int(1_700_000_000), .int(1_700_003_600)]),
            (.relativeDate, [.int(1_700_086_400), .int(1_700_000_000)]),
        ]
        let expected = environments.map { environment in
            calls.map { Self.evaluate($0.0, $0.1, environment: environment) }
        }
        XCTAssertTrue(expected.flatMap { $0 }.allSatisfy { $0.asString?.isEmpty == false })
        let results = ComparisonResults()
        DispatchQueue.concurrentPerform(iterations: 12) { worker in
            for iteration in 0..<20 {
                let index = (worker + iteration) % environments.count
                for (call, expectation) in zip(calls, expected[index]) {
                    results.record(Self.evaluate(call.0, call.1, environment: environments[index]) == expectation)
                }
            }
        }
        XCTAssertEqual(results.count, 0)
    }
}
