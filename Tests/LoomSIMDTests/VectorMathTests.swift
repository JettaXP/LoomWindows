import XCTest
import LoomSIMD
#if canImport(simd)
import simd
#endif

final class VectorMathTests: XCTestCase {
    func testDotAndSquaredLength() {
        XCTAssertEqual(LoomSIMD.simd_dot(SIMD2<Float>(3, 4), SIMD2<Float>(-2, 5)), 14)
        XCTAssertEqual(LoomSIMD.simd_dot(SIMD3<Float>(1, -2, 3), SIMD3<Float>(4, 5, -6)), -24)
        XCTAssertEqual(LoomSIMD.simd_length_squared(SIMD2<Float>(3, 4)), 25)
        XCTAssertEqual(LoomSIMD.simd_length_squared(SIMD3<Float>(2, 3, 6)), 49)
    }

    func testLengthAndDistance() {
        XCTAssertEqual(LoomSIMD.simd_length(SIMD2<Float>(3, 4)), 5)
        XCTAssertEqual(LoomSIMD.simd_length(SIMD3<Float>(2, 3, 6)), 7)
        XCTAssertEqual(LoomSIMD.simd_length(SIMD3<Float>.zero), 0)
        let a = SIMD3<Float>(1, 2, 3), b = SIMD3<Float>(3, 5, 9)
        XCTAssertEqual(LoomSIMD.simd_distance_squared(a, b), 49)
        XCTAssertEqual(LoomSIMD.simd_distance(a, b), 7)
    }

    func testCrossProduct() {
        let x = SIMD3<Float>(1, 0, 0), y = SIMD3<Float>(0, 1, 0), z = SIMD3<Float>(0, 0, 1)
        XCTAssertEqual(LoomSIMD.simd_cross(x, y), z)
        XCTAssertEqual(LoomSIMD.simd_cross(y, x), -z)
        XCTAssertEqual(LoomSIMD.simd_cross(y, z), x)
        XCTAssertEqual(LoomSIMD.simd_cross(z, x), y)
        let a = SIMD3<Float>(2, -3, 4), b = SIMD3<Float>(-5, 6, 7)
        let cross = LoomSIMD.simd_cross(a, b)
        XCTAssertEqual(cross, SIMD3(-45, -34, -3))
        XCTAssertEqual(LoomSIMD.simd_dot(cross, a), 0)
        XCTAssertEqual(LoomSIMD.simd_dot(cross, b), 0)
        XCTAssertEqual(LoomSIMD.simd_cross(a, a), .zero)
        XCTAssertEqual(LoomSIMD.simd_cross(a, .zero), .zero)
    }

    func testNormalization() {
        let result = LoomSIMD.simd_normalize(SIMD2<Float>(3, 4))
        XCTAssertEqual(result.x, 0.6, accuracy: 1e-6)
        XCTAssertEqual(result.y, 0.8, accuracy: 1e-6)
        XCTAssertEqual(LoomSIMD.simd_length(LoomSIMD.simd_normalize(SIMD3<Float>(-2, 3, 6))), 1, accuracy: 1e-6)
        let zero = LoomSIMD.simd_normalize(SIMD2<Float>.zero)
        XCTAssertTrue(zero.x.isNaN && zero.y.isNaN)
    }

    func testAbsoluteValueClearsNegativeZero() {
        let result = LoomSIMD.simd_abs(SIMD3<Float>(-3, -Float.zero, -.infinity))
        XCTAssertEqual(result.x, 3)
        XCTAssertEqual(result.y.bitPattern, Float.zero.bitPattern)
        XCTAssertEqual(result.z, .infinity)
        XCTAssertTrue(LoomSIMD.simd_abs(SIMD2<Float>(.nan, 2)).x.isNaN)
    }

    func testSignHandlesZeroNaNAndInfinity() {
        XCTAssertEqual(LoomSIMD.simd_sign(SIMD3<Float>(-12, 0, 0.5)), SIMD3(-1, 0, 1))
        let result = LoomSIMD.simd_sign(SIMD3<Float>(-Float.zero, .nan, -.infinity))
        XCTAssertEqual(result, SIMD3(0, 0, -1))
        XCTAssertEqual(result.x.bitPattern, Float.zero.bitPattern)
        XCTAssertEqual(result.y.bitPattern, Float.zero.bitPattern)
        XCTAssertEqual(LoomSIMD.simd_sign(SIMD2<Float>(.infinity, -.nan)), SIMD2(1, 0))
    }

    func testMinimumMaximumAndClamping() {
        let a = SIMD3<Float>(-4, 3, .infinity), b = SIMD3<Float>(2, -7, 5)
        XCTAssertEqual(LoomSIMD.simd_min(a, b), SIMD3(-4, -7, 5))
        XCTAssertEqual(LoomSIMD.simd_max(a, b), SIMD3(2, 3, .infinity))
        XCTAssertEqual(LoomSIMD.simd_clamp(SIMD3<Float>(-10, 4, 20), SIMD3(0, 2, 3), SIMD3(8, 9, 10)), SIMD3(0, 4, 10))
        XCTAssertEqual(LoomSIMD.simd_clamp(SIMD2<Float>(-0.5, 1.5), SIMD2(repeating: 0), SIMD2(repeating: 1)), SIMD2(0, 1))
        XCTAssertEqual(LoomSIMD.simd_clamp(SIMD2<Float>(0.25, 0.75), SIMD2(repeating: 0), SIMD2(repeating: 1)), SIMD2(0.25, 0.75))
        XCTAssertEqual(LoomSIMD.simd_min(SIMD2<Float>(.nan, 3), SIMD2(2, .nan)), SIMD2(2, 3))
        XCTAssertEqual(LoomSIMD.simd_max(SIMD2<Float>(.nan, 3), SIMD2(2, .nan)), SIMD2(2, 3))
        XCTAssertTrue(LoomSIMD.simd_min(SIMD2<Float>(repeating: .nan), SIMD2(repeating: .nan)).x.isNaN)
    }

    #if canImport(simd)
    func testAppleSIMDOracle() {
        for index in 0..<2048 {
            let x = Float(index - 1024) * 0.125
            let a = SIMD3<Float>(x, Float(index % 37) - 18, Float(index % 13) * 0.25)
            let b = SIMD3<Float>(Float(index % 19) - 9, -x, Float(index % 29) - 14)
            let tolerance: Float = 1e-5
            let cross = LoomSIMD.simd_cross(a, b), expectedCross = simd.simd_cross(a, b)
            for lane in 0..<3 { XCTAssertEqual(cross[lane], expectedCross[lane], accuracy: max(1, abs(expectedCross[lane])) * tolerance) }
            XCTAssertEqual(LoomSIMD.simd_dot(a, b), simd.simd_dot(a, b), accuracy: max(1, abs(simd.simd_dot(a, b))) * tolerance)
            XCTAssertEqual(LoomSIMD.simd_length_squared(a), simd.simd_length_squared(a), accuracy: max(1, simd.simd_length_squared(a)) * tolerance)
            XCTAssertEqual(LoomSIMD.simd_length(a), simd.simd_length(a), accuracy: max(1, simd.simd_length(a)) * tolerance)
            XCTAssertEqual(LoomSIMD.simd_distance_squared(a, b), simd.simd_distance_squared(a, b), accuracy: max(1, simd.simd_distance_squared(a, b)) * tolerance)
            XCTAssertEqual(LoomSIMD.simd_distance(a, b), simd.simd_distance(a, b), accuracy: max(1, simd.simd_distance(a, b)) * tolerance)
            XCTAssertEqual(LoomSIMD.simd_abs(a), simd.simd_abs(a))
            XCTAssertEqual(LoomSIMD.simd_sign(a), simd.simd_sign(a))
            XCTAssertEqual(LoomSIMD.simd_min(a, b), simd.simd_min(a, b))
            XCTAssertEqual(LoomSIMD.simd_max(a, b), simd.simd_max(a, b))
            XCTAssertEqual(LoomSIMD.simd_clamp(a, SIMD3(repeating: -5), SIMD3(repeating: 5)), simd.simd_clamp(a, SIMD3(repeating: -5), SIMD3(repeating: 5)))
            if simd.simd_length_squared(a) > 0 {
                let result = LoomSIMD.simd_normalize(a), expected = simd.simd_normalize(a)
                for lane in 0..<3 { XCTAssertEqual(result[lane], expected[lane], accuracy: tolerance) }
            }
            let a2 = SIMD2(a.x, a.y), b2 = SIMD2(b.x, b.y)
            XCTAssertEqual(LoomSIMD.simd_dot(a2, b2), simd.simd_dot(a2, b2), accuracy: max(1, abs(simd.simd_dot(a2, b2))) * tolerance)
            XCTAssertEqual(LoomSIMD.simd_length_squared(a2), simd.simd_length_squared(a2), accuracy: max(1, simd.simd_length_squared(a2)) * tolerance)
            XCTAssertEqual(LoomSIMD.simd_length(a2), simd.simd_length(a2), accuracy: max(1, simd.simd_length(a2)) * tolerance)
            XCTAssertEqual(LoomSIMD.simd_clamp(a2, SIMD2(repeating: 0), SIMD2(repeating: 1)), simd.simd_clamp(a2, SIMD2(repeating: 0), SIMD2(repeating: 1)))
        }
        let special = SIMD3<Float>(-Float.zero, .nan, -.infinity)
        XCTAssertEqual(LoomSIMD.simd_sign(special), simd.simd_sign(special))
        XCTAssertEqual(LoomSIMD.simd_min(special, SIMD3(repeating: 1)), simd.simd_min(special, SIMD3(repeating: 1)))
        XCTAssertEqual(LoomSIMD.simd_max(special, SIMD3(repeating: 1)), simd.simd_max(special, SIMD3(repeating: 1)))
    }
    #endif
}
