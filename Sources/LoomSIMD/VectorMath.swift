@inlinable public func simd_dot<V: SIMD>(_ a: V, _ b: V) -> Float where V.Scalar == Float {
    (a * b).sum()
}

@inlinable public func simd_cross(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> SIMD3<Float> {
    SIMD3(a.y * b.z - a.z * b.y,
          a.z * b.x - a.x * b.z,
          a.x * b.y - a.y * b.x)
}

@inlinable public func simd_length_squared<V: SIMD>(_ value: V) -> Float where V.Scalar == Float {
    simd_dot(value, value)
}

@inlinable public func simd_length<V: SIMD>(_ value: V) -> Float where V.Scalar == Float {
    simd_length_squared(value).squareRoot()
}

@inlinable public func simd_distance_squared<V: SIMD>(_ a: V, _ b: V) -> Float where V.Scalar == Float {
    simd_length_squared(a - b)
}

@inlinable public func simd_distance<V: SIMD>(_ a: V, _ b: V) -> Float where V.Scalar == Float {
    simd_length(a - b)
}

@inlinable public func simd_normalize<V: SIMD>(_ value: V) -> V where V.Scalar == Float {
    value / simd_length(value)
}

@inlinable public func simd_abs<V: SIMD>(_ value: V) -> V where V.Scalar == Float {
    var result = V.zero
    for index in value.indices { result[index] = Swift.abs(value[index]) }
    return result
}

@inlinable public func simd_sign<V: SIMD>(_ value: V) -> V where V.Scalar == Float {
    V.zero.replacing(with: -1, where: value .< 0).replacing(with: 1, where: value .> 0)
}

@inlinable public func simd_min<V: SIMD>(_ a: V, _ b: V) -> V where V.Scalar == Float {
    pointwiseMin(a, b)
}

@inlinable public func simd_max<V: SIMD>(_ a: V, _ b: V) -> V where V.Scalar == Float {
    pointwiseMax(a, b)
}

@inlinable public func simd_clamp<V: SIMD>(_ value: V, _ lower: V, _ upper: V) -> V where V.Scalar == Float {
    simd_min(simd_max(value, lower), upper)
}
