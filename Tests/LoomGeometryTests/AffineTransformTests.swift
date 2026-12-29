import Foundation
import LoomGeometry
import XCTest
#if canImport(CoreGraphics)
import CoreGraphics
#endif

final class AffineTransformTests: XCTestCase {
    func testDefaultInitializerIsZeroNotIdentity() {
        let transform = LoomGeometry.CGAffineTransform()
        XCTAssertEqual(coefficients(transform), [0, 0, 0, 0, 0, 0])
        XCTAssertNotEqual(transform, .identity)
    }

    func testIdentityCoefficients() {
        XCTAssertEqual(coefficients(.identity), [1, 0, 0, 1, 0, 0])
    }

    func testInitializerPreservesCoefficientOrderAndSignedZero() {
        let transform = LoomGeometry.CGAffineTransform(a: -2, b: -0.0, c: 3, d: -4, tx: 5.5, ty: -6.25)
        XCTAssertEqual(coefficients(transform), [-2, 0, 3, -4, 5.5, -6.25])
        XCTAssertEqual(transform.b.sign, .minus)
    }

    func testCoefficientWritesAndCopiesAreIndependent() {
        let original = LoomGeometry.CGAffineTransform.identity
        var changed = original
        changed.a = 2
        changed.b = 3
        changed.c = 4
        changed.d = 5
        changed.tx = 6
        changed.ty = 7
        XCTAssertEqual(coefficients(changed), [2, 3, 4, 5, 6, 7])
        XCTAssertEqual(coefficients(original), [1, 0, 0, 1, 0, 0])
    }

#if canImport(CoreGraphics)
    func testMatchesAppleAffineTransform() {
        let samples: [[CGFloat]] = [
            [0, 0, 0, 0, 0, 0],
            [1, 0, 0, 1, 0, 0],
            [-2, -0.0, 3, -4, 5.5, -6.25],
            [0.5, -3.25, 8, 1.5, -1000, 2000],
        ]
        for values in samples {
            let portable = LoomGeometry.CGAffineTransform(a: values[0], b: values[1], c: values[2], d: values[3], tx: values[4], ty: values[5])
            let native = CoreGraphics.CGAffineTransform(a: values[0], b: values[1], c: values[2], d: values[3], tx: values[4], ty: values[5])
            let expected = [native.a, native.b, native.c, native.d, native.tx, native.ty]
            XCTAssertEqual(coefficients(portable), expected)
            for (actual, expected) in zip(coefficients(portable), expected) {
                XCTAssertEqual(actual.sign, expected.sign)
            }
        }
        let nativeZero = CoreGraphics.CGAffineTransform()
        let nativeIdentity = CoreGraphics.CGAffineTransform.identity
        XCTAssertEqual(coefficients(LoomGeometry.CGAffineTransform()), [nativeZero.a, nativeZero.b, nativeZero.c, nativeZero.d, nativeZero.tx, nativeZero.ty])
        XCTAssertEqual(coefficients(.identity), [nativeIdentity.a, nativeIdentity.b, nativeIdentity.c, nativeIdentity.d, nativeIdentity.tx, nativeIdentity.ty])
    }
#endif

    private func coefficients(_ transform: LoomGeometry.CGAffineTransform) -> [CGFloat] {
        [transform.a, transform.b, transform.c, transform.d, transform.tx, transform.ty]
    }
}
