import SwiftUI

struct HomeModePicker: View {
    let modes: [String]
    @Binding var selection: String

    var body: some View {
        Picker("Mode", selection: $selection) {
            ForEach(modes, id: \.self) { mode in
                Text(mode).tag(mode).accessibilityIdentifier("mode_\(mode.lowercased())")
            }
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("mode_picker")
    }
}
