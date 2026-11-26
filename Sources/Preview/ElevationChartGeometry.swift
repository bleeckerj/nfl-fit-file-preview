import Foundation

enum ElevationChartGeometry {
    /// Retains endpoints and extrema in each display column, in their original order.
    static func reduced(_ points: [ElevationPoint], distance: Double, columns: Int) -> [ElevationPoint] {
        reduced(points[...], extent: distance, columns: columns, position: \.distanceMeters, value: \.elevationMeters)
    }

    static func reduced<Point>(_ points: ArraySlice<Point>, extent: Double, columns: Int,
                               position: KeyPath<Point, Double>, value: KeyPath<Point, Double>) -> [Point] {
        guard points.count > max(4, columns * 4), extent > 0, columns > 0 else { return Array(points) }
        var result: [Point] = []
        var bucket: [Point] = []
        var column = -1
        func appendBucket() {
            guard !bucket.isEmpty else { return }
            let minimum = bucket.indices.min { bucket[$0][keyPath: value] < bucket[$1][keyPath: value] }!
            let maximum = bucket.indices.max { bucket[$0][keyPath: value] < bucket[$1][keyPath: value] }!
            for index in Set([0, minimum, maximum, bucket.count - 1]).sorted() { result.append(bucket[index]) }
        }
        for point in points {
            let next = min(columns - 1, Int(point[keyPath: position] / extent * Double(columns)))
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
