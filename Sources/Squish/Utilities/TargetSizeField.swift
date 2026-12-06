import SwiftUI

/// Shared "Target size: [500] [KB▾]" control, used by any tool that
/// compresses toward a target file size.
struct TargetSizeField: View {
    enum Unit: String, CaseIterable, Identifiable {
        case kb = "KB"
        case mb = "MB"

        var id: String { rawValue }

        var bytesPerUnit: Int {
            switch self {
            case .kb: return 1024
            case .mb: return 1024 * 1024
            }
        }

        static func targetBytes(valueText: String, unit: Unit) -> Int? {
            guard let value = Double(valueText), value > 0 else { return nil }
            return Int(value * Double(unit.bytesPerUnit))
        }
    }

    @Binding var valueText: String
    @Binding var unit: Unit

    var body: some View {
        HStack {
            Text("Target size:")
            TextField("500", text: $valueText)
                .frame(width: 80)
                .textFieldStyle(.roundedBorder)
            Picker("Unit", selection: $unit) {
                ForEach(Unit.allCases) { unit in
                    Text(unit.rawValue).tag(unit)
                }
            }
            .labelsHidden()
            .frame(width: 80)
        }
    }
}
