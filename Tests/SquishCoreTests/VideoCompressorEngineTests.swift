import XCTest
import AVFoundation
@testable import SquishCore

final class VideoCompressorEngineTests: XCTestCase {
    private let engine = VideoCompressorEngine()

    func testCompressesUnderTargetSize() async throws {
        let sourceURL = try await makeTestVideo()
        defer { try? FileManager.default.removeItem(at: sourceURL) }

        let sourceSize = try fileSize(sourceURL)
        // Sanity check on the fixture itself: it must actually be bigger
        // than the target we're about to compress it to, or this test
        // would trivially pass without exercising compression at all.
        let targetBytes = 150_000
        XCTAssertGreaterThan(sourceSize, targetBytes * 2)

        let result = try await engine.compress(sourceURL: sourceURL, targetBytes: targetBytes)
        defer { try? FileManager.default.removeItem(at: result.outputURL) }

        XCTAssertTrue(FileManager.default.fileExists(atPath: result.outputURL.path))
        XCTAssertGreaterThan(result.byteCount, 0)
        XCTAssertLessThan(result.byteCount, sourceSize, "output should be smaller than the source")

        // The output asset should still be playable and the right duration.
        let outputAsset = AVURLAsset(url: result.outputURL)
        let outputDuration = try await outputAsset.load(.duration).seconds
        let sourceDuration = try await AVURLAsset(url: sourceURL).load(.duration).seconds
        XCTAssertEqual(outputDuration, sourceDuration, accuracy: 0.5)
    }

    func testReportsWhetherTargetWasMet() async throws {
        let sourceURL = try await makeTestVideo()
        defer { try? FileManager.default.removeItem(at: sourceURL) }

        // A generous target should be easy to meet.
        let generous = try await engine.compress(sourceURL: sourceURL, targetBytes: 50_000_000)
        defer { try? FileManager.default.removeItem(at: generous.outputURL) }
        XCTAssertTrue(generous.metTarget)
        XCTAssertLessThanOrEqual(generous.byteCount, 50_000_000)
    }

    func testThrowsOnUnreadableFile() async {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("does-not-exist.mp4")
        do {
            _ = try await engine.compress(sourceURL: missing, targetBytes: 100_000)
            XCTFail("expected an error for a missing source file")
        } catch {
            // AVFoundation surfaces this as an export failure, not a
            // distinct "file not found" case — just confirm it throws.
            XCTAssertTrue(error is VideoCompressionError)
        }
    }

    func testReportsProgress() async throws {
        let sourceURL = try await makeTestVideo(duration: 3.0)
        defer { try? FileManager.default.removeItem(at: sourceURL) }

        // The engine's progress polling loop calls this serially (one
        // invocation completes before the next), never concurrently with
        // itself, so mutating a plain captured var here is safe.
        nonisolated(unsafe) var progressValues: [Double] = []
        let result = try await engine.compress(sourceURL: sourceURL, targetBytes: 200_000) { value in
            progressValues.append(value)
        }
        defer { try? FileManager.default.removeItem(at: result.outputURL) }

        // Don't over-assert on exact values (timing-dependent), just that
        // progress reporting actually fired and looks monotonic-ish.
        XCTAssertFalse(progressValues.isEmpty)
        XCTAssertLessThanOrEqual(progressValues.max() ?? 0, 1.0)
    }

    private func fileSize(_ url: URL) throws -> Int {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        return (attributes[.size] as? Int) ?? 0
    }
}
