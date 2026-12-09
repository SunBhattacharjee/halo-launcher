import XCTest
@testable import Halo

final class CurrencyTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private var rates: ExchangeRates {
        ExchangeRates(base: "USD", rates: ["USD": 1, "INR": 84, "EUR": 0.8, "GBP": 0.75, "JPY": 150, "XAF": 600], fetchedAt: now, source: "Test")
    }

    private func parse(_ text: String) -> CurrencyRequest? {
        CurrencyParser.parse(text, isKnown: { self.rates.knows($0) })
    }

    func testParsesSunsExamples() {
        XCTAssertEqual(parse("12usd to inr"), CurrencyRequest(amount: 12, from: "USD", to: "INR"))
        XCTAssertEqual(parse("12$ to inr"), CurrencyRequest(amount: 12, from: "USD", to: "INR"))
        XCTAssertEqual(parse("12inr to euro"), CurrencyRequest(amount: 12, from: "INR", to: "EUR"))
        XCTAssertEqual(parse("100 euro to inr"), CurrencyRequest(amount: 100, from: "EUR", to: "INR"))
    }

    func testParsesSymbolsSeparatorsAndCase() {
        XCTAssertEqual(parse("$12 in INR"), CurrencyRequest(amount: 12, from: "USD", to: "INR"))
        XCTAssertEqual(parse("€5 to ₹"), CurrencyRequest(amount: 5, from: "EUR", to: "INR"))
        XCTAssertEqual(parse("1,250.50 USD into GBP"), CurrencyRequest(amount: 1250.5, from: "USD", to: "GBP"))
        XCTAssertEqual(parse("rs.500 to usd"), CurrencyRequest(amount: 500, from: "INR", to: "USD"))
        XCTAssertEqual(parse(".5 usd to inr"), CurrencyRequest(amount: 0.5, from: "USD", to: "INR"))
        XCTAssertEqual(parse("usd to inr"), CurrencyRequest(amount: 1, from: "USD", to: "INR"))
        XCTAssertEqual(parse("10 xaf to usd"), CurrencyRequest(amount: 10, from: "XAF", to: "USD"))
    }

    func testParsesBareAmountsForBaseConversion() {
        XCTAssertEqual(parse("12usd"), CurrencyRequest(amount: 12, from: "USD", to: nil))
        XCTAssertEqual(parse("12 dollars"), CurrencyRequest(amount: 12, from: "USD", to: nil))
        XCTAssertEqual(parse("€30"), CurrencyRequest(amount: 30, from: "EUR", to: nil))
    }

    func testRejectsNonCurrency() {
        XCTAssertNil(parse("12"))
        XCTAssertNil(parse("usd"))
        XCTAssertNil(parse("safari"))
        XCTAssertNil(parse("12 km to mi"))
        XCTAssertNil(parse("3 pounds"))
        XCTAssertNil(parse("10 xaf"))
        XCTAssertNil(parse("12 usd to inr please"))
        XCTAssertNil(parse("12 usd to abc"))
        XCTAssertNil(parse("1.2.3 usd to inr"))
        XCTAssertNil(parse("$12 eur to inr"))
    }

    func testConversionMath() throws {
        XCTAssertEqual(try XCTUnwrap(rates.convert(12, from: "USD", to: "INR")), 1008, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(rates.convert(100, from: "EUR", to: "INR")), 10500, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(rates.convert(84, from: "INR", to: "EUR")), 0.8, accuracy: 1e-9)
        XCTAssertNil(rates.convert(1, from: "USD", to: "ZZZ"))
    }

    func testProviderUsesBaseCurrencyForBareAmounts() {
        XCTAssertEqual(CurrencyProvider.request(for: "12usd", rates: rates, base: "INR"), CurrencyRequest(amount: 12, from: "USD", to: "INR"))
        XCTAssertNil(CurrencyProvider.request(for: "12inr", rates: rates, base: "INR"))
        XCTAssertEqual(CurrencyProvider.request(for: "12 inr to inr", rates: rates, base: "INR"), CurrencyRequest(amount: 12, from: "INR", to: "INR"))
        XCTAssertNil(CurrencyProvider.request(for: "2 cups to ml", rates: rates, base: "INR"))
        XCTAssertNil(CurrencyProvider.request(for: "2+2", rates: rates, base: "INR"))
    }

    func testAnswerFormatting() throws {
        let request = CurrencyRequest(amount: 12, from: "USD", to: "INR")
        let answer = try XCTUnwrap(CurrencyProvider.answer(for: request, rates: rates, now: now.addingTimeInterval(7200)))
        XCTAssertEqual(answer.title, "1,008.00 INR")
        XCTAssertEqual(answer.copyText, "1008.00")
        XCTAssertEqual(answer.subtitle, "12.00 USD · 1 USD = 84 INR · rates updated 2h ago")
    }

    func testAmountFormatting() {
        XCTAssertEqual(CurrencyFormat.amount(1234567.891), "1,234,567.89")
        XCTAssertEqual(CurrencyFormat.amount(0), "0.00")
        XCTAssertEqual(CurrencyFormat.amount(0.0123456), "0.01235")
        XCTAssertEqual(CurrencyFormat.rate(83.531234), "83.5312")
        XCTAssertEqual(CurrencyFormat.rate(0.0119047), "0.0119")
    }

    func testDecodesOpenExchangeRateAPI() throws {
        let json = #"{"result":"success","base_code":"USD","rates":{"USD":1,"INR":84.1,"EUR":0.92,"bad":-1}}"#
        let decoded = try XCTUnwrap(ExchangeRateDecoder.openExchangeRateAPI(Data(json.utf8), now: now))
        XCTAssertEqual(decoded.base, "USD")
        XCTAssertEqual(decoded.rates["INR"], 84.1)
        XCTAssertNil(decoded.rates["BAD"])
        XCTAssertEqual(decoded.fetchedAt, now)
        XCTAssertNil(ExchangeRateDecoder.openExchangeRateAPI(Data(#"{"result":"error","base_code":"USD","rates":{}}"#.utf8)))
    }

    func testDecodesFrankfurterAndAddsBase() throws {
        let json = #"{"amount":1.0,"base":"USD","date":"2026-12-07","rates":{"INR":84.2,"EUR":0.93}}"#
        let decoded = try XCTUnwrap(ExchangeRateDecoder.frankfurter(Data(json.utf8), now: now))
        XCTAssertEqual(decoded.rates["USD"], 1)
        XCTAssertEqual(decoded.rates["EUR"], 0.93)
        XCTAssertNil(ExchangeRateDecoder.frankfurter(Data("nope".utf8)))
    }

    func testStaleness() {
        XCTAssertFalse(rates.isStale(now: now.addingTimeInterval(3600), maxAge: 12 * 3600))
        XCTAssertTrue(rates.isStale(now: now.addingTimeInterval(13 * 3600), maxAge: 12 * 3600))
        XCTAssertTrue(rates.isStale(now: now.addingTimeInterval(-3600), maxAge: 12 * 3600))
    }

    func testBaseCurrencyResolution() {
        XCTAssertEqual(CurrencyCatalog.resolveBase(preference: "eur", locale: Locale(identifier: "en_IN")), "EUR")
        XCTAssertEqual(CurrencyCatalog.resolveBase(preference: "", locale: Locale(identifier: "en_IN")), "INR")
        XCTAssertEqual(CurrencyCatalog.resolveBase(preference: "", locale: Locale(identifier: "en_US")), "USD")
        XCTAssertEqual(Preferences.sanitizedCurrency(" gbp "), "GBP")
        XCTAssertEqual(Preferences.sanitizedCurrency("rupees"), "")
    }

    func testRatesRoundTripThroughJSON() throws {
        let data = try JSONEncoder().encode(rates)
        XCTAssertEqual(try JSONDecoder().decode(ExchangeRates.self, from: data), rates)
    }
}
