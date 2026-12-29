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

    func testSVGConstructorsAndExactIdentity() {
        let translation = LoomGeometry.CGAffineTransform(translationX: 7, y: -11)
        let scale = LoomGeometry.CGAffineTransform(scaleX: -2, y: 0.5)
        XCTAssertEqual(coefficients(translation), [1, 0, 0, 1, 7, -11])
        XCTAssertEqual(coefficients(scale), [-2, 0, 0, 0.5, 0, 0])
        XCTAssertFalse(translation.isIdentity)
        XCTAssertFalse(scale.isIdentity)
        XCTAssertFalse(LoomGeometry.CGAffineTransform().isIdentity)
        XCTAssertTrue(LoomGeometry.CGAffineTransform.identity.isIdentity)
        XCTAssertTrue(LoomGeometry.CGAffineTransform(a: 1, b: -0.0, c: -0.0, d: 1, tx: -0.0, ty: -0.0).isIdentity)
        for index in 0..<6 {
            var values = coefficients(.identity)
            values[index] += index == 0 || index == 3 ? CGFloat.ulpOfOne : CGFloat.leastNonzeroMagnitude
            let changed = LoomGeometry.CGAffineTransform(a: values[0], b: values[1], c: values[2], d: values[3], tx: values[4], ty: values[5])
            XCTAssertFalse(changed.isIdentity)
        }
        XCTAssertFalse(LoomGeometry.CGAffineTransform(translationX: .nan, y: 0).isIdentity)
        XCTAssertFalse(LoomGeometry.CGAffineTransform(scaleX: .infinity, y: 1).isIdentity)
    }

    func testRotationUsesRadiansAndPreservesZeroSigns() {
        let samples: [(CGFloat, [CGFloat])] = [
            (0, [1, 0, 0, 1, 0, 0]),
            (.pi / 2, [0, 1, -1, 0, 0, 0]),
            (-.pi / 2, [0, -1, 1, 0, 0, 0]),
            (.pi, [-1, 0, 0, -1, 0, 0]),
        ]
        for (angle, expected) in samples {
            for (actual, expected) in zip(coefficients(LoomGeometry.CGAffineTransform(rotationAngle: angle)), expected) {
                XCTAssertEqual(actual, expected, accuracy: 1e-12)
            }
        }
        let zero = LoomGeometry.CGAffineTransform(rotationAngle: 0)
        let negativeZero = LoomGeometry.CGAffineTransform(rotationAngle: -0.0)
        XCTAssertTrue(zero.isIdentity)
        XCTAssertTrue(negativeZero.isIdentity)
        XCTAssertEqual(zero.b.sign, .plus)
        XCTAssertEqual(zero.c.sign, .minus)
        XCTAssertEqual(negativeZero.b.sign, .minus)
        XCTAssertEqual(negativeZero.c.sign, .plus)
    }

    func testConcatenationComposesAllSixCoefficients() {
        let left = LoomGeometry.CGAffineTransform(a: 2, b: 3, c: 5, d: 7, tx: 11, ty: 13)
        let right = LoomGeometry.CGAffineTransform(a: 17, b: 19, c: 23, d: 29, tx: 31, ty: 37)
        XCTAssertEqual(coefficients(left.concatenating(right)), [103, 125, 246, 298, 517, 623])
        XCTAssertEqual(coefficients(right.concatenating(left)), [129, 184, 191, 272, 258, 365])
        XCTAssertEqual(left.concatenating(.identity), left)
        XCTAssertEqual(LoomGeometry.CGAffineTransform.identity.concatenating(left), left)
        XCTAssertEqual(coefficients(LoomGeometry.CGAffineTransform().concatenating(right)), [0, 0, 0, 0, 31, 37])
        XCTAssertEqual(coefficients(left.concatenating(LoomGeometry.CGAffineTransform())), [0, 0, 0, 0, 0, 0])
    }

    func testSVGTransformOrderAndPivotRotation() {
        let translation = LoomGeometry.CGAffineTransform(translationX: 10, y: 20)
        let scale = LoomGeometry.CGAffineTransform(scaleX: 2, y: 3)
        XCTAssertEqual(coefficients(scale.concatenating(translation)), [2, 0, 0, 3, 10, 20])
        XCTAssertEqual(coefficients(translation.concatenating(scale)), [2, 0, 0, 3, 20, 60])
        let pivot = LoomGeometry.CGAffineTransform(translationX: -5, y: -7)
            .concatenating(LoomGeometry.CGAffineTransform(rotationAngle: .pi / 2))
            .concatenating(LoomGeometry.CGAffineTransform(translationX: 5, y: 7))
        for (actual, expected) in zip(coefficients(pivot), [CGFloat(0), 1, -1, 0, 12, 2]) {
            XCTAssertEqual(actual, expected, accuracy: 1e-12)
        }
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

    func testSVGOperationsMatchApple() {
        func check(_ portable: LoomGeometry.CGAffineTransform, _ native: CoreGraphics.CGAffineTransform) {
            for (actual, expected) in zip(coefficients(portable), [native.a, native.b, native.c, native.d, native.tx, native.ty]) {
                XCTAssertEqual(actual, expected, accuracy: 1e-12 * max(1, abs(expected)))
            }
        }
        var samples: [(LoomGeometry.CGAffineTransform, CoreGraphics.CGAffineTransform)] = [
            (LoomGeometry.CGAffineTransform(), CoreGraphics.CGAffineTransform()),
            (.identity, .identity),
            (LoomGeometry.CGAffineTransform(a: 2, b: 3, c: 5, d: 7, tx: 11, ty: 13), CoreGraphics.CGAffineTransform(a: 2, b: 3, c: 5, d: 7, tx: 11, ty: 13)),
            (LoomGeometry.CGAffineTransform(translationX: -7, y: 11), CoreGraphics.CGAffineTransform(translationX: -7, y: 11)),
            (LoomGeometry.CGAffineTransform(scaleX: -2, y: 0.5), CoreGraphics.CGAffineTransform(scaleX: -2, y: 0.5)),
        ]
        for angle in [CGFloat(0), -0.0, .pi / 2, -.pi / 2, .pi, 0.125, -2.75] {
            samples.append((LoomGeometry.CGAffineTransform(rotationAngle: angle), CoreGraphics.CGAffineTransform(rotationAngle: angle)))
        }
        for (portable, native) in samples {
            XCTAssertEqual(portable.isIdentity, native.isIdentity)
            check(portable, native)
            for (otherPortable, otherNative) in samples {
                check(portable.concatenating(otherPortable), native.concatenating(otherNative))
            }
        }
    }
#endif

    private func coefficients(_ transform: LoomGeometry.CGAffineTransform) -> [CGFloat] {
        [transform.a, transform.b, transform.c, transform.d, transform.tx, transform.ty]
    }
}
