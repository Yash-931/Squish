import SwiftUI
import SquishCore

struct VideoCompressorTool: Tool {
    let id = "video-compressor"
    let name = "Video Compressor"
    let systemImage = "film"

    func makeView() -> AnyView {
        AnyView(VideoCompressorView())
    }
}
