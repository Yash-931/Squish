import XCTest
import PDFKit
@testable import SquishCore

final class PDFMergeEngineTests: XCTestCase {
    private let engine = PDFMergeEngine()

    func testMergesPagesInOrder() throws {
        let fileA = makeTestPDF(pageSizes: [CGSize(width: 200, height: 200), CGSize(width: 200, height: 200)])
        let fileB = makeTestPDF(pageSizes: [CGSize(width: 300, height: 300)])
        defer {
            try? FileManager.default.removeItem(at: fileA)
            try? FileManager.default.removeItem(at: fileB)
        }

        let merged = try engine.merge(urls: [fileA, fileB])

        XCTAssertEqual(merged.pageCount, 3)
        XCTAssertEqual(merged.page(at: 0)?.bounds(for: .mediaBox).width, 200)
        XCTAssertEqual(merged.page(at: 1)?.bounds(for: .mediaBox).width, 200)
        XCTAssertEqual(merged.page(at: 2)?.bounds(for: .mediaBox).width, 300)
    }

    func testOrderFollowsInputOrderNotFileOrder() throws {
        let fileA = makeTestPDF(pageSizes: [CGSize(width: 111, height: 111)])
        let fileB = makeTestPDF(pageSizes: [CGSize(width: 222, height: 222)])
        defer {
            try? FileManager.default.removeItem(at: fileA)
            try? FileManager.default.removeItem(at: fileB)
        }

        // B before A: output should reflect that, not alphabetical/file order.
        let merged = try engine.merge(urls: [fileB, fileA])

        XCTAssertEqual(merged.page(at: 0)?.bounds(for: .mediaBox).width, 222)
        XCTAssertEqual(merged.page(at: 1)?.bounds(for: .mediaBox).width, 111)
    }

    func testThrowsOnEmptyInput() {
        XCTAssertThrowsError(try engine.merge(urls: [])) { error in
            XCTAssertEqual(error as? PDFToolError, .noPagesToMerge)
        }
    }

    func testThrowsOnUnreadableFile() {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("does-not-exist.pdf")
        XCTAssertThrowsError(try engine.merge(urls: [missing])) { error in
            XCTAssertEqual(error as? PDFToolError, .cannotLoadDocument)
        }
    }
}
