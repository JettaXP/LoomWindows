import Dispatch
import Foundation
import LoomCore
import XCTest

final class RuntimePortabilityTests: XCTestCase {
    private func document(_ builtin: Builtin, _ arguments: [Value]) -> Document {
        Document(
            state: [StateSlot(name: "out", initial: .string("pending"))],
            exprs: [
                Expr(code: arguments.map(Instr.push) + [.call(builtin, UInt8(arguments.count))]),
                Expr(code: [.slot(0)]),
            ],
            actions: [Action(ops: [.set(slot: 0, expr: 0)])],
            nodes: [Node(kind: .text, props: [Prop(.text, .expr(1))])],
            handlers: [Handler(name: "run", parameters: 0, action: 0)]
        )
    }

    private func evaluate(_ builtin: Builtin, _ arguments: [Value], file: StaticString = #filePath, line: UInt = #line) -> Value {
        let runtime = LoomRuntime(document: document(builtin, arguments), trust: .app)
        XCTAssertTrue(runtime.handle("run"), file: file, line: line)
        _ = runtime.flush()
        XCTAssertNil(runtime.exceeded, file: file, line: line)
        return runtime.value(of: "out") ?? .null
    }

    func testSHA256KnownUTF8Values() {
        let fixtures = [
            ("", "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"),
            ("abc", "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"),
            ("A\0🙂", "b575740ae521128c09e5e1a9526ed23b00e779b706b92ddbc20072f62d75a332"),
            ("Привет, Windows", "c0611d2f5d1601d6f38fa8d645ffbedb2947c5538eab5de8b02dd819108220f6"),
        ]
        for (input, expected) in fixtures {
            XCTAssertEqual(evaluate(.sha256, [.string(input)]), .string(expected))
        }
    }

    func testUUIDUsesOriginalDigestVersionAndVariant() {
        XCTAssertEqual(evaluate(.uuid, [.string("abc")]), .string("ba7816bf-8f01-8fea-8141-40de5dae2223"))
        XCTAssertEqual(evaluate(.uuid, [.string("")]), .string("e3b0c442-98fc-8c14-9afb-f4c8996fb924"))
        XCTAssertEqual(evaluate(.uuid, [.string("inbox:42")]), evaluate(.uuid, [.string("inbox:42")]))
    }

    func testDigestRejectsInvalidAndOversizedInput() {
        let oversized = Value.string(String(repeating: "a", count: LoomRuntimeLimits.stringBytes + 1))
        for builtin in [Builtin.sha256, .uuid] {
            for input in [Value.null, .int(123), .list([]), oversized] {
                XCTAssertEqual(evaluate(builtin, [input]), .null)
            }
        }
    }

    func testHandlerFlushUpdatesOriginalElementTree() {
        let runtime = LoomRuntime(document: document(.sha256, [.string("abc")]), trust: .app)
        XCTAssertEqual(runtime.root.style.text, "pending")
        XCTAssertTrue(runtime.handle("run"))
        _ = runtime.flush()
        XCTAssertEqual(runtime.root.style.text, "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        runtime.set("out", .string("host update"))
        _ = runtime.flush()
        XCTAssertEqual(runtime.root.style.text, "host update")
        XCTAssertNil(runtime.exceeded)
    }

    func testProfilerUsesMonotonicElapsedTime() {
        let doc = document(.sha256, [.string("abc")])
        let profiler = LoomProfiler()
        let runtime = LoomRuntime(document: doc, trust: .app, profiler: profiler)
        for _ in 0..<16 { XCTAssertTrue(runtime.handle("run")) }
        let report = profiler.report(doc)
        XCTAssertGreaterThanOrEqual(report.evaluations, 16)
        XCTAssertTrue(report.evaluationMs.isFinite)
        XCTAssertGreaterThanOrEqual(report.evaluationMs, 0)
        XCTAssertLessThan(report.evaluationMs, 60_000)
        XCTAssertTrue(profiler.faults.isEmpty)
        XCTAssertNil(runtime.exceeded)
    }

    func testTraceClockOriginIsStableAndUsesUptimeSeconds() {
        let before = Double(DispatchTime.now().uptimeNanoseconds) / 1_000_000_000
        let origin = LoomTraceClock.origin
        let after = Double(DispatchTime.now().uptimeNanoseconds) / 1_000_000_000
        XCTAssertTrue(origin.isFinite)
        XCTAssertGreaterThanOrEqual(origin, 0)
        XCTAssertGreaterThanOrEqual(after, before)
        XCTAssertLessThanOrEqual(origin, after + 1)
        XCTAssertEqual(origin, LoomTraceClock.origin)
    }

    func testPhysicsFieldsExecuteOriginalSIMDAndCrossProduct() throws {
        let fields = LoomPhysicsField.parse(.list([
            .record(["case": .string("vortex"), "vector": .list([.int(0), .int(0), .int(1)]), "strength": .int(6), "mask": .int(2)]),
            .record(["case": .string("wind"), "vector": .list([.int(1), .int(2), .int(3)]), "strength": .int(2), "radius": .int(4)]),
        ]), dimensions: 3)
        XCTAssertEqual(fields.count, 2)
        let vortex = try XCTUnwrap(fields.first)
        XCTAssertEqual(vortex.acceleration(at: SIMD3(2, 0, 0), velocity: .zero, gravity: .zero, category: 2), SIMD3(0, 6, 0))
        XCTAssertEqual(vortex.acceleration(at: SIMD3(2, 0, 0), velocity: .zero, gravity: .zero, category: 4), .zero)
        XCTAssertEqual(vortex.acceleration(at: .zero, velocity: .zero, gravity: .zero, category: 2), .zero)
        let wind = try XCTUnwrap(fields.last)
        XCTAssertEqual(wind.acceleration(at: .zero, velocity: .zero, gravity: .zero, category: 1), SIMD3(2, 4, 6))
        XCTAssertEqual(wind.acceleration(at: SIMD3(5, 0, 0), velocity: .zero, gravity: .zero, category: 1), .zero)
    }

    func testUntrustedContentGateFailsClosedWithoutWindowsSandbox() {
        XCTAssertTrue(LoomPlatform.allows(.app))
        #if os(Windows)
        XCTAssertFalse(LoomPlatform.supportsUntrustedContent)
        XCTAssertFalse(LoomPlatform.allows(.untrusted))
        XCTAssertFalse(LoomPlatform.allows(.user))
        #else
        if #available(macOS 10.15, *) {
            XCTAssertTrue(LoomPlatform.supportsUntrustedContent)
            XCTAssertTrue(LoomPlatform.allows(.untrusted))
        } else {
            XCTAssertFalse(LoomPlatform.supportsUntrustedContent)
        }
        #endif
    }
}
