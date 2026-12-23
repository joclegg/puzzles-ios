import SwiftUI

struct HelpersNote: View {
    var body: some View {
        Text("Helpers like hints, highlights and mistake checks start on. Turn off any you don't want below.")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("helpers_note")
    }
}
