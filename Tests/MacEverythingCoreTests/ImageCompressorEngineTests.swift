import XCTest
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
@testable import MacEverythingCore

final class ImageCompressorEngineTests: XCTestCase {
    private let engine = ImageCompressorEngine()

    func testCompressesFromSourceURL() throws {
        let image = Self.makeTestImage(width: 400, height: 300)
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("jpg")
        defer { try? FileManager.default.removeItem(at: fileURL) }

        guard let destination = CGImageDestinationCreateWithURL(
            fileURL as CFURL, UTType.jpeg.identifier as CFString, 1, nil
        ) else {
            XCTFail("could not create test fixture file")
            return
        }
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))

        let result = try engine.compress(sourceURL: fileURL, targetBytes: 10_000)

        XCTAssertLessThanOrEqual(result.data.count, 10_000)
        XCTAssertTrue(result.metTarget)
    }

    func testCompressesUnderGenerousTarget() throws {
        let image = Self.makeTestImage(width: 400, height: 300)
        let result = try engine.compress(cgImage: image, targetBytes: 200_000)

        XCTAssertLessThanOrEqual(result.data.count, 200_000)
        XCTAssertTrue(result.metTarget)
        XCTAssertEqual(result.scale, 1.0)
    }

    func testCompressesUnderTightTarget() throws {
        let image = Self.makeTestImage(width: 400, height: 300)
        let result = try engine.compress(cgImage: image, targetBytes: 10_000)

        XCTAssertLessThanOrEqual(result.data.count, 10_000)
        XCTAssertTrue(result.metTarget)
        XCTAssertLessThan(result.quality, 1.0, "a tight target should force real compression")
    }

    func testFallsBackGracefullyWhenTargetIsUnreachable() throws {
        let image = Self.makeTestImage(width: 400, height: 300)

        // No JPEG encoding of this image can plausibly fit in 50 bytes.
        // The engine should return its best effort rather than throw.
        let result = try engine.compress(cgImage: image, targetBytes: 50)

        XCTAssertFalse(result.data.isEmpty)
        XCTAssertFalse(result.metTarget)
    }

    func testLooserTargetNeverProducesASmallerFileThanATighterOne() throws {
        let image = Self.makeTestImage(width: 400, height: 300)
        let loose = try engine.compress(cgImage: image, targetBytes: 200_000)
        let tight = try engine.compress(cgImage: image, targetBytes: 10_000)

        XCTAssertGreaterThanOrEqual(loose.data.count, tight.data.count)
    }

    // MARK: - Test fixture

    /// A deterministic, high-entropy checkerboard — hard for JPEG to
    /// compress for free, so tests actually exercise the quality/scale
    /// search instead of trivially fitting any target at quality 1.0.
    private static func makeTestImage(width: Int, height: Int) -> CGImage {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!

        var seed: UInt64 = 1
        func nextComponent() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat((seed >> 33) & 0xFFFF) / CGFloat(0xFFFF)
        }

        let cellSize = 4
        var y = 0
        while y < height {
            var x = 0
            while x < width {
                context.setFillColor(CGColor(
                    red: nextComponent(), green: nextComponent(), blue: nextComponent(), alpha: 1
                ))
                context.fill(CGRect(x: x, y: y, width: cellSize, height: cellSize))
                x += cellSize
            }
            y += cellSize
        }

        return context.makeImage()!
    }
}
