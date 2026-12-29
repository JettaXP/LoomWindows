import Foundation
import LoomCore
import XCTest
@testable import LoomCompiler

final class CompilerPortabilityTests: XCTestCase {
    private var sourceRoot: URL {
        if let path = ProcessInfo.processInfo.environment["LOOM_PORTABILITY_SOURCE_ROOT"] {
            return URL(fileURLWithPath: path, isDirectory: true)
        }
        return URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    func testBundledDocumentationMatchesPinnedMarkdownPages() throws {
        let folder = sourceRoot.appendingPathComponent("Sources/LoomCompiler/Docs")
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "md" }
        let names = files.map { $0.deletingPathExtension().lastPathComponent }
        XCTAssertFalse(names.isEmpty)
        XCTAssertEqual(LoomDocs.pages.count, Set(LoomDocs.pages).count)
        XCTAssertEqual(LoomDocs.pages.sorted(), names.sorted())
        XCTAssertEqual(Array(LoomDocs.topics.prefix(5)), ["start", "state", "language", "layout", "lists"])
        for file in files {
            let name = file.deletingPathExtension().lastPathComponent
            let expected = try String(contentsOf: file, encoding: .utf8)
            let actual = try XCTUnwrap(LoomDocs.page(name), name)
            XCTAssertFalse(actual.isEmpty, name)
            XCTAssertEqual(Array(actual.utf8), Array(expected.utf8), name)
            XCTAssertEqual(LoomDocs.text(name), actual, name)
        }
        XCTAssertNotNil(LoomDocs.text("reference"))
        XCTAssertNotNil(LoomDocs.text("libraries"))
        XCTAssertNil(LoomDocs.page("../Package"))
    }

    func testCompletionCacheRemainsSingleEntryAndReleasesLastSession() {
        LoomCompletionIndex.purge()
        let data = LoomCompletionData()
        _ = LoomCompletionIndex.shared(for: data)
        XCTAssertNil(LoomCompletionIndex.cachedIndex)

        var firstSession: LoomCompletionSession? = LoomCompletionSession()
        var secondSession: LoomCompletionSession? = LoomCompletionSession()
        let first = LoomCompletionIndex.shared(for: data)
        XCTAssertTrue(first === LoomCompletionIndex.shared(for: data))
        var changed = data
        changed.colorTokens = ["portabilityToken"]
        let replacement = LoomCompletionIndex.shared(for: changed)
        XCTAssertFalse(first === replacement)
        XCTAssertTrue(replacement === LoomCompletionIndex.cachedIndex)
        LoomCompletionIndex.purge()
        XCTAssertNil(LoomCompletionIndex.cachedIndex)
        _ = LoomCompletionIndex.shared(for: data)
        XCTAssertNotNil(LoomCompletionIndex.cachedIndex)

        withExtendedLifetime(firstSession) {}
        firstSession = nil
        XCTAssertNotNil(LoomCompletionIndex.cachedIndex)
        withExtendedLifetime(secondSession) {}
        secondSession = nil
        XCTAssertNil(LoomCompletionIndex.cachedIndex)
        _ = LoomCompletionIndex.shared(for: data)
        XCTAssertNil(LoomCompletionIndex.cachedIndex)
    }

    private final class Measurer: TextMeasurer {
        func measureText(_ element: Element, maxWidth: CGFloat) -> CGSize {
            let width = CGFloat(element.style.text.count) * 7
            let available = max(1, maxWidth)
            return CGSize(width: min(width, available), height: 16 * max(1, (width / available).rounded(.up)))
        }

        func imageSize(_ element: Element) -> CGSize { CGSize(width: 16, height: 16) }
        func firstBaseline(_ element: Element) -> CGFloat? { 12 }
    }

    private func message(_ id: Int, _ text: String) -> Value {
        .record([
            "id": .int(id), "sender": .string("Sam"), "out": .bool(false),
            "text": .string(text), "day": .string("Today"), "quote": .string(""), "reactions": .list([])
        ])
    }

    private func element(_ id: String, in root: Element) throws -> Element {
        var found: Element?
        root.forEachDescendant { if $0.style.id == id { found = $0 } }
        return try XCTUnwrap(found, id)
    }

    func testOriginalChatRecipeCompilesRoundTripsAndLaysOutStateUpdates() throws {
        let file = sourceRoot.appendingPathComponent("Sources/LoomCompiler/Docs/recipes/chat.recipe.loom")
        let source = try String(contentsOf: file, encoding: .utf8)
        var warnings: [String] = []
        let compiled = try LoomCompiler.compile(source, trust: .app, warnings: { warnings.append($0.message) })
        XCTAssertEqual(warnings, [])
        let document = try Document(data: compiled.encoded())
        XCTAssertEqual(document.nodes.count, compiled.nodes.count)
        let runtime = LoomRuntime(document: document, initialState: ["messages": .list([message(1, "First"), message(2, "Second")])], lazy: false, trust: .app)
        let engine = LayoutEngine(measurer: Measurer())
        let size = CGSize(width: 400, height: 640)
        _ = runtime.flush()
        engine.layout(runtime.root, in: size)
        XCTAssertEqual(runtime.root.frame.size, size)
        XCTAssertTrue(try element("send", in: runtime.root).style.disabled)
        for id in ["thread", "composer", "m-1", "m-2"] {
            let frame = try element(id, in: runtime.root).frame
            XCTAssertTrue(frame.origin.x.isFinite && frame.origin.y.isFinite, id)
            XCTAssertGreaterThan(frame.width, 0, id)
            XCTAssertGreaterThan(frame.height, 0, id)
        }

        runtime.set("draft", .string("Ready"))
        _ = runtime.flush()
        engine.layout(runtime.root, in: size)
        XCTAssertFalse(try element("send", in: runtime.root).style.disabled)
        XCTAssertTrue(runtime.handle("received", [message(3, "Third")]))
        let update = runtime.flush()
        XCTAssertTrue(update.needsLayout)
        engine.layout(runtime.root, in: size)
        XCTAssertEqual(runtime.value(of: "messages")?.asList?.count, 3)
        let received = try element("m-3", in: runtime.root)
        XCTAssertGreaterThan(received.frame.height, 0)
        XCTAssertTrue(received.frame.origin.y.isFinite)
        XCTAssertGreaterThan(engine.measureCount, 0)
    }
}
