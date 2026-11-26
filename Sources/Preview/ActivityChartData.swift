import Foundation

struct ActivityChartData {
    struct Point {
        let sampleIndex: Int
        let position: Double
        let value: Double
    }

    struct Series {
        var points: [Point] = []
        var segments: [Range<Int>] = []
        var minimum = Double.infinity
        var maximum = -Double.infinity

        func insertionIndex(at position: Double) -> Int {
            var lower = 0
            var upper = points.count
            while lower < upper {
                let middle = lower + (upper - lower) / 2
                if points[middle].position < position { lower = middle + 1 } else { upper = middle }
            }
            return lower
        }

        func nearest(to position: Double) -> Int? {
            let index = insertionIndex(at: position)
            guard !points.isEmpty else { return nil }
            if index == 0 { return 0 }
            if index == points.count { return index - 1 }
            return position - points[index - 1].position < points[index].position - position ? index - 1 : index
        }
    }

    let samples: [ProfileSample]
    let positions: [Double?]
    let usesDistance: Bool
    let extent: Double
    let availableMetrics: [ProfileMetric]

    init(samples: [ProfileSample] = [], usesDistance: Bool = false) {
        self.samples = samples
        self.usesDistance = usesDistance
        let firstDate = samples.lazy.compactMap(\.date).first
        var available = Set<ProfileMetric>()
        var previous = 0.0
        positions = samples.map { sample in
            let position = usesDistance ? sample.distance : firstDate.flatMap { first in
                sample.date?.timeIntervalSince(first)
            }
            guard let position, position >= previous else { return nil }
            previous = position
            for metric in ProfileMetric.allCases where sample.value(for: metric) != nil { available.insert(metric) }
            return position
        }
        extent = previous
        availableMetrics = ProfileMetric.allCases.filter { available.contains($0) }
    }

    func series(_ metric: ProfileMetric) -> Series {
        var result = Series()
        var start = 0
        func breakSegment() {
            if start < result.points.count { result.segments.append(start..<result.points.count) }
            start = result.points.count
        }
        for (index, sample) in samples.enumerated() {
            if sample.beginsSegment || (usesDistance && sample.beginsRouteSegment) { breakSegment() }
            guard let position = positions[index], let value = sample.value(for: metric) else {
                breakSegment()
                continue
            }
            result.points.append(Point(sampleIndex: index, position: position, value: value))
            result.minimum = min(result.minimum, value)
            result.maximum = max(result.maximum, value)
        }
        breakSegment()
        return result
    }
}
