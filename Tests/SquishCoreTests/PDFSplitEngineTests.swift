import XCTest
import PDFKit
@testable import SquishCore

final class PDFSplitEngineTests: XCTestCase {
    private let engine = PDFSplitEngine()

    private func makeThreePagePDF() -> URL {
        makeTestPDF(pageSizes: [
            CGSize(width: 100, height: 100),
            CGSize(width: 200, height: 200),
            CGSize(width: 300, height: 300),
        ])
    }

    func testSplitsByCustomRanges() throws {
        let url = makeThreePagePDF()
        defer { try? FileManager.default.removeItem(at: url) }

        let results = try engine.split(url: url, ranges: [1...2, 3...3])

        XCTAssertEqual(results.count, 2)
        XCTAssertEqual(results[0].pageRange, 1...2)
        XCTAssertEqual(results[0].document.pageCount, 2)
        XCTAssertEqual(results[1].pageRange, 3...3)
        XCTAssertEqual(results[1].document.pageCount, 1)
        // The single-page output should be the third (300x300) source page.
        XCTAssertEqual(results[1].document.page(at: 0)?.bounds(for: .mediaBox).width, 300)
    }

    func testSplitEveryPageProducesOnePagePerOutput() throws {
        let url = makeThreePagePDF()
        defer { try? FileManager.default.removeItem(at: url) }

        let results = try engine.splitEveryPage(url: url)

        XCTAssertEqual(results.count, 3)
        for result in results {
            XCTAssertEqual(result.document.pageCount, 1)
        }
        XCTAssertEqual(results[0].document.page(at: 0)?.bounds(for: .mediaBox).width, 100)
        XCTAssertEqual(results[2].document.page(at: 0)?.bounds(for: .mediaBox).width, 300)
    }

    func testThrowsOnOutOfBoundsRange() {
        let url = makeThreePagePDF()
        defer { try? FileManager.default.removeItem(at: url) }

        XCTAssertThrowsError(try engine.split(url: url, ranges: [1...10])) { error in
            XCTAssertEqual(error as? PDFToolError, .invalidPageRange)
        }
    }

    func testThrowsOnUnreadableFile() {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("does-not-exist.pdf")
        XCTAssertThrowsError(try engine.split(url: missing, ranges: [1...1])) { error in
            XCTAssertEqual(error as? PDFToolError, .cannotLoadDocument)
        }
    }
}
