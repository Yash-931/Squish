import XCTest
@testable import SquishCore

final class PDFPageRangeParserTests: XCTestCase {
    private let parser = PDFPageRangeParser()

    func testParsesMixedRangesAndSinglePages() throws {
        let ranges = try parser.parse("1-3, 5, 7-9", pageCount: 10)
        XCTAssertEqual(ranges, [1...3, 5...5, 7...9])
    }

    func testTrimsWhitespace() throws {
        let ranges = try parser.parse("  1 - 3 ,  5  ", pageCount: 10)
        XCTAssertEqual(ranges, [1...3, 5...5])
    }

    func testThrowsOnEmptyInput() {
        XCTAssertThrowsError(try parser.parse("", pageCount: 10)) { error in
            XCTAssertEqual(error as? PDFPageRangeParseError, .empty)
        }
    }

    func testThrowsOnNonNumericToken() {
        XCTAssertThrowsError(try parser.parse("abc", pageCount: 10)) { error in
            XCTAssertEqual(error as? PDFPageRangeParseError, .invalidToken("abc"))
        }
    }

    func testThrowsOnReversedRange() {
        XCTAssertThrowsError(try parser.parse("5-2", pageCount: 10)) { error in
            XCTAssertEqual(error as? PDFPageRangeParseError, .invalidToken("5-2"))
        }
    }

    func testThrowsOnZeroOrBelow() {
        XCTAssertThrowsError(try parser.parse("0-3", pageCount: 10)) { error in
            XCTAssertEqual(error as? PDFPageRangeParseError, .outOfBounds("0-3"))
        }
    }

    func testThrowsWhenBeyondPageCount() {
        XCTAssertThrowsError(try parser.parse("3-999", pageCount: 10)) { error in
            XCTAssertEqual(error as? PDFPageRangeParseError, .outOfBounds("3-999"))
        }
    }
}
