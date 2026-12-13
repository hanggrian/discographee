import AppKit
import SwiftUI
import XCTest

@MainActor
final class NumberFieldTests: XCTestCase {
    private final class TextModel: ObservableObject {
        @Published var text = ""
    }

    private struct Probe: View {
        @ObservedObject var model: TextModel

        var body: some View {
            NumberField(title: "Number", text: $model.text)
        }
    }

    private func host(_ model: TextModel) -> TestSupport.HostedView {
        TestSupport.HostedView(Probe(model: model), size: NSSize(width: 160, height: 40))
    }

    func testFilterKeepsOnlyDigits() {
        XCTAssertEqual(NumberField.filter("12a3"), "123")
        XCTAssertEqual(NumberField.filter("1.5"), "15")
        XCTAssertEqual(NumberField.filter("-7"), "7")
        XCTAssertEqual(NumberField.filter("007"), "007")
        XCTAssertEqual(NumberField.filter("abc"), "")
        XCTAssertEqual(NumberField.filter(""), "")
        XCTAssertEqual(NumberField.filter("١٢"), "")
    }

    func testRejectsPastedNonDigits() {
        let model = TextModel()
        let host = host(model)

        model.text = "4x2"
        TestSupport.settle()

        XCTAssertEqual(model.text, "42")
        XCTAssertNotNil(host.view)
    }

    func testRejectsTextOnlyValue() {
        let model = TextModel()
        let host = host(model)

        model.text = "abc"
        TestSupport.settle()

        XCTAssertEqual(model.text, "")
        XCTAssertNotNil(host.view)
    }

    func testKeepsValidNumber() {
        let model = TextModel()
        let host = host(model)

        model.text = "12"
        TestSupport.settle()

        XCTAssertEqual(model.text, "12")
        XCTAssertNotNil(host.view)
    }

    func testRendersField() {
        let model = TextModel()
        model.text = "7"
        let host = host(model)

        XCTAssertGreaterThan(host.fittingSize.width, 0)
        XCTAssertGreaterThan(TestSupport.drawnPixels(host.render(), threshold: 0.35), 5)
    }
}
