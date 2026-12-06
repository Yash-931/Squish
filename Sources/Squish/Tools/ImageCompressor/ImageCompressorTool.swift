import SwiftUI
import SquishCore

struct ImageCompressorTool: Tool {
    let id = "image-compressor"
    let name = "Image Compressor"
    let systemImage = "photo"

    func makeView() -> AnyView {
        AnyView(ImageCompressorView())
    }
}
