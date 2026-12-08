import XCTest
@testable import Halo

final class CalculatorTests: XCTestCase {
    func testBasicArithmeticAndPrecedence() {
        XCTAssertEqual(ExpressionEvaluator.evaluate("23*4.5"), 103.5)
        XCTAssertEqual(ExpressionEvaluator.evaluate("2+3*4"), 14)
        XCTAssertEqual(ExpressionEvaluator.evaluate("(1200/3)^2"), 160000)
    }

    func testUnaryMinusAndPower() {
        XCTAssertEqual(ExpressionEvaluator.evaluate("-2^2"), -4)
        XCTAssertEqual(ExpressionEvaluator.evaluate("2^-1"), 0.5)
    }

    func testPercent() throws {
        XCTAssertEqual(ExpressionEvaluator.evaluate("50%+1"), 1.5)
        XCTAssertEqual(try XCTUnwrap(ExpressionEvaluator.evaluate("200*15%")), 30, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(ExpressionEvaluator.evaluate("200+10%")), 220, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(ExpressionEvaluator.evaluate("200-10%")), 180, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(ExpressionEvaluator.evaluate("200+10%*2")), 200.2, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(ExpressionEvaluator.evaluate("(200+10%)*2")), 440, accuracy: 1e-9)
    }

    func testRejectsNonMath() {
        XCTAssertNil(ExpressionEvaluator.evaluate("42"))
        XCTAssertNil(ExpressionEvaluator.evaluate("safari"))
        XCTAssertNil(ExpressionEvaluator.evaluate("2+"))
        XCTAssertNil(ExpressionEvaluator.evaluate("1/0"))
        XCTAssertNil(ExpressionEvaluator.evaluate("(2+3"))
        XCTAssertNil(ExpressionEvaluator.evaluate("12 34+1"))
        XCTAssertNil(ExpressionEvaluator.evaluate("1,5+1"))
        XCTAssertNil(ExpressionEvaluator.evaluate(String(repeating: "(", count: 100_000) + "1"))
        XCTAssertEqual(ExpressionEvaluator.evaluate("1,000+5"), 1005)
    }

    func testFormatting() {
        XCTAssertEqual(ExpressionEvaluator.format(103.5), "103.5")
        XCTAssertEqual(ExpressionEvaluator.format(160000), "160000")
        XCTAssertEqual(ExpressionEvaluator.format(1.0 / 3.0), "0.3333333333")
        XCTAssertEqual(ExpressionEvaluator.format(-0.0), "0")
        XCTAssertNotEqual(ExpressionEvaluator.format(1e-12), "0")
        XCTAssertEqual(ExpressionEvaluator.format(1_152_921_504_606_846_976), "1152921504606846976")
    }

    func testUnitConversions() throws {
        let miles = try XCTUnwrap(UnitConverter.convert("5 km in mi"))
        XCTAssertEqual(miles.value, 3.10686, accuracy: 0.0001)
        XCTAssertEqual(miles.toName, "mi")
        XCTAssertEqual(try XCTUnwrap(UnitConverter.convert("72 f to c")).value, 22.2222, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(UnitConverter.convert("2 gb in mb")).value, 2000, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(UnitConverter.convert("0 c to k")).value, 273.15, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(UnitConverter.convert("5km in mi")).value, 3.10686, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(UnitConverter.convert("12 in to cm")).value, 30.48, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(UnitConverter.convert("1 ft in in")).value, 12, accuracy: 0.0001)
    }

    func testRejectsMismatchedOrUnknownUnits() {
        XCTAssertNil(UnitConverter.convert("5 km in kg"))
        XCTAssertNil(UnitConverter.convert("5 foo in bar"))
        XCTAssertNil(UnitConverter.convert("km in mi"))
    }

    func testAnswerPrefersConversionAndHandlesPlainText() {
        XCTAssertEqual(CalculatorProvider.answer(for: "2 gb in mb")?.result, "2000 MB")
        XCTAssertEqual(CalculatorProvider.answer(for: "23*4.5")?.result, "103.5")
        XCTAssertNil(CalculatorProvider.answer(for: "safari"))
    }
}
