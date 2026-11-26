import Foundation

enum MetricOrigin: Sendable {
    case file, estimated, sampleAverage, sampleMaximum, sampleMinimum
}

struct RouteMetric: Sendable {
    let value: Double
    var origin: MetricOrigin = .file

    init?(_ value: Double?, origin: MetricOrigin = .file, allowsNegative: Bool = false) {
        guard let value, value.isFinite, allowsNegative || value >= 0 else { return nil }
        self.value = value
        self.origin = origin
    }
}

enum SensorKind: String, CaseIterable, Sendable {
    case speed = "Speed", heartRate = "Heart rate", cadence = "Cadence"
    case power = "Power", temperature = "Sensor temperature"
}

struct SensorStatistics: Sendable {
    let kind: SensorKind
    var average: RouteMetric?
    var maximum: RouteMetric?
    var minimum: RouteMetric?
}

struct RouteSessionDetails: Sendable {
    var activity: String?
    var sensors: [SensorStatistics] = []
    var calories: RouteMetric?
}

struct RouteMetadata: Sendable {
    var activityCount: Int?
    var name: String?
    var names: [String] = []
    var descriptions: [String] = []
    var activityTypes: [String] = []
    var source: String?
    var device: String?
    var elevation = RouteElevation()
    var sensors: [SensorStatistics] = []
    var sessions: [RouteSessionDetails] = []
    var calories: RouteMetric?
}

struct SensorAccumulator {
    private struct Samples {
        var count = 0
        var sum = 0.0
        var minimum = Double.infinity
        var maximum = -Double.infinity
    }
    private var samples: [SensorKind: Samples] = [:]

    mutating func append(_ value: Double?, for kind: SensorKind) {
        guard let metric = RouteMetric(value, allowsNegative: kind == .temperature),
              kind != .heartRate || metric.value > 0 else { return }
        var values = samples[kind] ?? Samples()
        values.count += 1
        values.sum += metric.value
        values.minimum = min(values.minimum, metric.value)
        values.maximum = max(values.maximum, metric.value)
        samples[kind] = values
    }

    var statistics: [SensorStatistics] {
        SensorKind.allCases.compactMap { kind in
            guard let values = samples[kind], values.count > 0 else { return nil }
            return SensorStatistics(kind: kind,
                average: RouteMetric(values.sum / Double(values.count), origin: .sampleAverage, allowsNegative: true),
                maximum: RouteMetric(values.maximum, origin: .sampleMaximum, allowsNegative: true),
                minimum: kind == .temperature
                    ? RouteMetric(values.minimum, origin: .sampleMinimum, allowsNegative: true) : nil)
        }
    }

    static func filling(_ supplied: [SensorStatistics], with samples: [SensorStatistics]) -> [SensorStatistics] {
        SensorKind.allCases.compactMap { kind in
            let file = supplied.first { $0.kind == kind }
            let fallback = samples.first { $0.kind == kind }
            guard file != nil || fallback != nil else { return nil }
            return SensorStatistics(kind: kind, average: file?.average ?? fallback?.average,
                                    maximum: file?.maximum ?? fallback?.maximum,
                                    minimum: file?.minimum ?? fallback?.minimum)
        }
    }
}

enum MetadataText {
    static func clean(_ value: String?) -> String? {
        guard let value else { return nil }
        let text = value.replacingOccurrences(of: "—", with: " — ")
            .split(whereSeparator: { $0.isWhitespace || $0.isNewline }).joined(separator: " ")
        return text.isEmpty ? nil : String(text.prefix(4096))
    }

    static func humanize(_ value: String) -> String {
        value.replacingOccurrences(of: "([a-z0-9])([A-Z])", with: "$1 $2", options: .regularExpression)
            .replacingOccurrences(of: "_", with: " ").capitalized
    }

    static func unique(_ values: [String]) -> [String] {
        var seen = Set<String>()
        return values.filter { seen.insert($0).inserted }
    }
}
