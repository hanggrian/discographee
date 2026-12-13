import AppKit
import SwiftUI
import XCTest

@MainActor
final class SearchFieldTests: XCTestCase {
    private final class TextModel: ObservableObject {
        @Published var text = ""
    }

    private struct Probe: View {
        @ObservedObject var model: TextModel

        var body: some View {
            SearchField(text: $model.text)
        }
    }

    func testBuildsLargeSearchField() {
        let host =
            TestSupport.HostedView(
                Probe(model: TextModel()),
                size: NSSize(width: 240, height: 40),
            )
        let field = host.find(NSSearchField.self)

        XCTAssertNotNil(field)
        XCTAssertEqual(field?.placeholderString, "Search")
    }

    func testTypingUpdatesBinding() throws {
        let model = TextModel()
        let host = TestSupport.HostedView(Probe(model: model), size: NSSize(width: 240, height: 40))
        let field = try XCTUnwrap(host.find(NSSearchField.self))

        field.stringValue = "snow"
        (field.delegate as? NSSearchFieldDelegate)?.controlTextDidChange?(
            Notification(name: NSControl.textDidChangeNotification, object: field),
        )

        XCTAssertEqual(model.text, "snow")
    }

    func testBindingUpdatesField() {
        let model = TextModel()
        let host = TestSupport.HostedView(Probe(model: model), size: NSSize(width: 240, height: 40))
        let field = try? XCTUnwrap(host.find(NSSearchField.self))

        model.text = "oakwood"
        TestSupport.settle()

        XCTAssertEqual(field?.stringValue, "oakwood")
    }
}
