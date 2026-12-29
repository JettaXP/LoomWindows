import Foundation
import LoomLayoutMath
import XCTest
#if canImport(Accelerate)
import Accelerate
#endif

final class RowOffsetMathTests: XCTestCase {
    func testMeasuredRowsUseExclusivePrefixAndOmitTrailingSpacing() {
        let result = RowOffsetMath.refill(heights: [10, 20, 30], estimate: 44, spacing: 2, base: 0)
        XCTAssertEqual(result.offsets, [0, 12, 34])
        XCTAssertEqual(result.totalHeight, 64)
    }

    func testUnknownRowsUseEstimateAndSpacing() {
        let result = RowOffsetMath.refill(heights: [0, 10, 0, 20], estimate: 44, spacing: 2, base: 0)
        XCTAssertEqual(result.offsets, [0, 46, 58, 104])
        XCTAssertEqual(result.totalHeight, 124)
    }

    func testThresholdBoundaryAndSubQuarterHeights() {
        let result = RowOffsetMath.refill(heights: [0.125, 0.25, 0.5], estimate: 8, spacing: 1, base: 0)
        XCTAssertEqual(result.offsets, [0, 9.125, 10.375])
        XCTAssertEqual(result.totalHeight, 10.875)
        let boundary = RowOffsetMath.refill(heights: [CGFloat(0.25).nextDown, 0.25, CGFloat(0.25).nextUp], estimate: 8, spacing: 1, base: 0)
        XCTAssertEqual(boundary.offsets, [0, 9.25, 10.5])
        XCTAssertEqual(boundary.totalHeight, 10.75)
    }

    func testInitialRefillTreatsBothZeroSignsAsThresholded() {
        let heights: [CGFloat] = [0.0, -0.0, 5]
        let result = RowOffsetMath.refill(heights: heights, estimate: 44, spacing: 2, base: 0)
        XCTAssertEqual(result.offsets, [0, 46, 92])
        XCTAssertEqual(result.totalHeight, 97)
        XCTAssertEqual(heights[0].sign, .plus)
        XCTAssertEqual(heights[1].sign, .minus)
    }

    func testBaseIsAddedAfterPrefixSum() {
        let result = RowOffsetMath.refill(heights: [10, 20, 30], estimate: 44, spacing: 2, base: -7.5)
        XCTAssertEqual(result.offsets, [-7.5, 4.5, 26.5])
        XCTAssertEqual(result.totalHeight, 56.5)
        let base: CGFloat = 9_007_199_254_740_992
        let large = RowOffsetMath.refill(heights: [1, 1, 1], estimate: 44, spacing: 0, base: base)
        XCTAssertEqual(large.offsets, [base, base, base + 2])
    }

    func testSingleRowAndNegativeSpacing() {
        let single = RowOffsetMath.refill(heights: [10], estimate: 44, spacing: 3, base: -4)
        XCTAssertEqual(single.offsets, [-4])
        XCTAssertEqual(single.totalHeight, 6)
        let result = RowOffsetMath.refill(heights: [10, 20, 30], estimate: 44, spacing: -2, base: 5)
        XCTAssertEqual(result.offsets, [5, 13, 31])
        XCTAssertEqual(result.totalHeight, 61)
    }

    func testScalarShiftSupportsBothDirectionsAndSignedZero() {
        let offsets: [CGFloat] = [-3, 2.5, 14]
        XCTAssertEqual(offsets.map { RowOffsetMath.shifted($0, by: 15) }, [12, 17.5, 29])
        XCTAssertEqual(offsets.map { RowOffsetMath.shifted($0, by: -7) }, [-10, -4.5, 7])
        XCTAssertEqual(RowOffsetMath.shifted(-0.0, by: 0.0).sign, .plus)
        XCTAssertEqual(RowOffsetMath.shifted(-0.0, by: -0.0).sign, .minus)
    }

#if canImport(Accelerate)
    func testRefillMatchesAppleAccelerate() throws {
        guard #available(macOS 10.15, *) else { throw XCTSkip("The array-based Accelerate oracle requires macOS 10.15.") }
        let thresholdHeights: [Double] = [0, -0.0, 0.125, Double(0.25).nextDown, 0.25, Double(0.25).nextUp, 0.5, -2, 32]
        let generatedHeights: [Double] = (0..<257).map { (index: Int) -> Double in
            if index % 5 == 0 { return 0 }
            return Double((index * 17) % 113) + 0.5
        }
        let samples: [[Double]] = [
            [10],
            [10, 20, 30],
            thresholdHeights,
            generatedHeights,
        ]
        for heights in samples {
            for estimate in [7.5, 44.0] {
                for spacing in [-2.0, 0, 1.25] {
                    for base in [-100.25, 0, 12.5] {
                        let signs = vDSP.threshold(heights, to: 0.25, with: .signedConstant(1))
                        let estimates = vDSP.add(multiplication: (signs, -0.5 * estimate), 0.5 * estimate + spacing)
                        let steps = vDSP.add(estimates, heights)
                        let input = Array(([0.0] + steps).prefix(heights.count))
                        var expected = vDSP.integrate(input, using: .runningSum, stepSize: 1)
                        if base != 0 { expected = vDSP.add(base, expected) }
                        let total = expected[expected.count - 1] + steps[steps.count - 1] - spacing
                        let result = RowOffsetMath.refill(heights: heights.map { CGFloat($0) }, estimate: CGFloat(estimate), spacing: CGFloat(spacing), base: CGFloat(base))
                        XCTAssertEqual(result.offsets.count, expected.count)
                        for (actual, expected) in zip(result.offsets, expected) {
                            XCTAssertEqual(Double(actual), expected, accuracy: 1e-9)
                        }
                        XCTAssertEqual(Double(result.totalHeight), total, accuracy: 1e-9)
                    }
                }
            }
        }
    }

    func testScalarShiftMatchesAppleAccelerate() throws {
        guard #available(macOS 10.15, *) else { throw XCTSkip("The array-based Accelerate oracle requires macOS 10.15.") }
        let offsets: [Double] = [-100, -0.0, 0, 0.125, 0.25, 1, 900.5]
        for shift in [-44.0, -0.0, 0, 2.5] {
            let expected = vDSP.add(shift, offsets)
            let actual = offsets.map { RowOffsetMath.shifted(CGFloat($0), by: shift) }
            for (actual, expected) in zip(actual, expected) {
                XCTAssertEqual(Double(actual), expected)
                XCTAssertEqual(actual.sign, expected.sign)
            }
        }
    }
#endif
}
