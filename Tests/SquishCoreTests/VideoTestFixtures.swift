import AVFoundation
import CoreVideo
import Darwin
import Foundation

/// Creates a temporary H.264 .mp4 of random-noise frames, so re-exporting
/// it at a much smaller target size is guaranteed to require real
/// compression. Solid-color or slowly-varying frames compress to near
/// nothing via ordinary inter-frame prediction regardless of requested
/// bitrate, which would make a "does this actually shrink?" test
/// meaningless — noise has no redundancy for the encoder to exploit.
func makeTestVideo(
    duration: Double = 2.0,
    size: CGSize = CGSize(width: 320, height: 240),
    frameRate: Int32 = 10,
    bitRate: Int = 8_000_000
) async throws -> URL {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString)
        .appendingPathExtension("mp4")

    let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)

    let videoSettings: [String: Any] = [
        AVVideoCodecKey: AVVideoCodecType.h264,
        AVVideoWidthKey: Int(size.width),
        AVVideoHeightKey: Int(size.height),
        AVVideoCompressionPropertiesKey: [
            AVVideoAverageBitRateKey: bitRate,
        ],
    ]
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
    input.expectsMediaDataInRealTime = false

    let pixelBufferAttributes: [String: Any] = [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: Int(size.width),
        kCVPixelBufferHeightKey as String: Int(size.height),
    ]
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(
        assetWriterInput: input,
        sourcePixelBufferAttributes: pixelBufferAttributes
    )

    writer.add(input)
    writer.startWriting()
    writer.startSession(atSourceTime: .zero)

    let totalFrames = Int(duration * Double(frameRate))

    // requestMediaDataWhenReady's handler runs serially on the queue we
    // give it, never concurrently with itself — safe to mutate captured
    // state here despite AVAssetWriterInput/Adaptor not being Sendable.
    nonisolated(unsafe) let unsafeInput = input
    nonisolated(unsafe) let unsafeAdaptor = adaptor

    try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
        nonisolated(unsafe) var frameIndex = 0
        nonisolated(unsafe) var didResume = false
        unsafeInput.requestMediaDataWhenReady(on: DispatchQueue(label: "test-video-writer")) {
            while unsafeInput.isReadyForMoreMediaData {
                if frameIndex >= totalFrames {
                    unsafeInput.markAsFinished()
                    if !didResume {
                        didResume = true
                        continuation.resume()
                    }
                    return
                }

                guard let pool = unsafeAdaptor.pixelBufferPool else {
                    if !didResume {
                        didResume = true
                        continuation.resume(throwing: VideoFixtureError.noPixelBufferPool)
                    }
                    return
                }

                var pixelBufferOut: CVPixelBuffer?
                CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pixelBufferOut)
                guard let pixelBuffer = pixelBufferOut else { continue }

                CVPixelBufferLockBaseAddress(pixelBuffer, [])
                if let base = CVPixelBufferGetBaseAddress(pixelBuffer) {
                    let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
                    let height = CVPixelBufferGetHeight(pixelBuffer)
                    arc4random_buf(base, bytesPerRow * height)
                }
                CVPixelBufferUnlockBaseAddress(pixelBuffer, [])

                let time = CMTime(value: Int64(frameIndex), timescale: frameRate)
                unsafeAdaptor.append(pixelBuffer, withPresentationTime: time)
                frameIndex += 1
            }
        }
    }

    await withCheckedContinuation { continuation in
        writer.finishWriting {
            continuation.resume()
        }
    }

    return url
}

enum VideoFixtureError: Error {
    case noPixelBufferPool
}
