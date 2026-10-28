import Foundation

enum ElevationChartGeometry {
    /// Retains endpoints and extrema in each display column, in their original order.
    static func reduced(_ points: [ElevationPoint], distance: Double, columns: Int) -> [ElevationPoint] {
        guard points.count > max(4, columns * 4), distance > 0, columns > 0 else { return points }
        var result: [ElevationPoint] = []
        var bucket: [ElevationPoint] = []
        var column = -1
        func appendBucket() {
            guard !bucket.isEmpty else { return }
            let minimum = bucket.indices.min { bucket[$0].elevationMeters < bucket[$1].elevationMeters }!
            let maximum = bucket.indices.max { bucket[$0].elevationMeters < bucket[$1].elevationMeters }!
            for index in Set([0, minimum, maximum, bucket.count - 1]).sorted() { result.append(bucket[index]) }
        }
        for point in points {
            let next = min(columns - 1, Int(point.distanceMeters / distance * Double(columns)))
            if next != column {
                appendBucket()
                bucket.removeAll(keepingCapacity: true)
                column = next
            }
            bucket.append(point)
        }
        appendBucket()
        return result
    }
}
