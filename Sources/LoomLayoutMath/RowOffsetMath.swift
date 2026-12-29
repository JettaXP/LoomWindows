import Foundation

public enum RowOffsetMath {
    public static func refill(heights: [CGFloat], estimate: CGFloat, spacing: CGFloat, base: CGFloat) -> (offsets: [CGFloat], totalHeight: CGFloat) {
        precondition(!heights.isEmpty)
        let scale = -0.5 * Double(estimate)
        let bias = 0.5 * Double(estimate) + Double(spacing)
        var offsets = [CGFloat](repeating: 0, count: heights.count)
        var prefix = 0.0
        var step = 0.0
        for index in heights.indices {
            offsets[index] = CGFloat(prefix)
            let height = Double(heights[index])
            let direction = height >= 0.25 ? 1.0 : -1.0
            step = direction * scale + bias
            step += height
            prefix += step
        }
        if base != 0 {
            for index in offsets.indices {
                offsets[index] = shifted(offsets[index], by: Double(base))
            }
        }
        return (offsets, offsets[offsets.count - 1] + CGFloat(step) - spacing)
    }

    public static func shifted(_ offset: CGFloat, by shift: Double) -> CGFloat {
        CGFloat(Double(offset) + shift)
    }
}
