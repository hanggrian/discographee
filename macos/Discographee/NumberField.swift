import SwiftUI

/// Text field that only keeps digits, the SwiftUI port of GTK's
/// `NumberEntryRow`. Used for the number, total and disc fields.
struct NumberField: View {
    let title: String
    @Binding var text: String

    var body: some View {
        TextField(title, text: $text)
            .onChange(of: text) { _, newValue in
                let filtered = Self.filter(newValue)
                if filtered != newValue {
                    text = filtered
                }
            }
    }

    static func filter(_ text: String) -> String {
        text.filter { ("0"..."9").contains($0) }
    }
}
