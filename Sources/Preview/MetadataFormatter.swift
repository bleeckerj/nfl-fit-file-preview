import Foundation

struct MetadataSection {
    let title: String
    let rows: [(label: String, value: String)]
}

enum MetadataFormatter {
    static func length(_ meters: Double, elevation: Bool = false, locale: Locale = .current) -> String {
        let unit: UnitLength = locale.measurementSystem == .us
            ? (elevation ? .feet : .miles) : (elevation ? .meters : .kilometers)
        return measurement(meters, from: UnitLength.meters, to: unit, digits: elevation ? 0 : 1, locale: locale)
    }

    static func ascentText(_ metric: RouteMetric, symbol: String, locale: Locale = .current) -> String {
        "\(metric.origin == .estimated ? "Estimated " : "")\(symbol) \(length(metric.value, elevation: true, locale: locale))"
    }

    static func sections(for summary: RouteSummary, locale: Locale = .current) -> [MetadataSection] {
        let metadata = summary.metadata
        var sections: [MetadataSection] = []
        var route: [(String, String)] = []
        if !metadata.names.isEmpty { route.append(("Stored names", metadata.names.joined(separator: "; "))) }
        if !metadata.activityTypes.isEmpty { route.append(("Activity", metadata.activityTypes.joined(separator: "; "))) }
        if let count = metadata.activityCount, count > 1 { route.append(("Activities in file", String(count))) }
        if !summary.placemarks.isEmpty { route.append(("Placemarks", String(summary.placemarks.count))) }
        if let start = summary.start { route.append(("Start (latitude, longitude)", coordinate(start))) }
        if let end = summary.end { route.append(("Finish (latitude, longitude)", coordinate(end))) }
        let elevation = metadata.elevation
        if let minimum = elevation.minimum {
            route.append((minimum.origin == .file ? "Minimum elevation" : "Sample minimum elevation",
                          length(minimum.value, elevation: true, locale: locale)))
        }
        if let maximum = elevation.maximum {
            route.append((maximum.origin == .file ? "Maximum elevation" : "Sample maximum elevation",
                          length(maximum.value, elevation: true, locale: locale)))
        }
        if elevation.hasPartialCoverage {
            route.append(("Elevation coverage", "\(elevation.elevatedPointCount) of \(elevation.pointCount) GPS points; profile has gaps"))
        }
        if elevation.ascent?.origin == .estimated || elevation.descent?.origin == .estimated {
            route.append(("Elevation estimate", "Calculated within segments using a 3 m vertical deadband"))
        }
        if !route.isEmpty { sections.append(MetadataSection(title: "Route", rows: route)) }
        var sensorValues = metadata.sensors
        if summary.calculatedAverageSpeed != nil, let index = sensorValues.firstIndex(where: { $0.kind == .speed }) {
            sensorValues[index].average = nil
        }
        var sensors = sensorRows(sensorValues, locale: locale)
        if let average = summary.calculatedAverageSpeed {
            sensors.insert((summary.durationIsElapsed ? "Elapsed average speed (calculated)" : "Average speed (calculated)",
                            speed(average.value, locale: locale)), at: 0)
        }
        if let calories = metadata.calories { sensors.append(("Energy", "\(number(calories.value, locale: locale)) kcal")) }
        if !sensors.isEmpty { sections.append(MetadataSection(title: "Sensors and activity", rows: sensors)) }
        for (index, session) in metadata.sessions.enumerated() {
            var rows = sensorRows(session.sensors, locale: locale)
            if let calories = session.calories { rows.append(("Energy", "\(number(calories.value, locale: locale)) kcal")) }
            let title = "Session \(index + 1)" + (session.activity.map { " · \($0)" } ?? "")
            if !rows.isEmpty || session.activity != nil { sections.append(MetadataSection(title: title, rows: rows)) }
        }
        var source: [(String, String)] = []
        if let value = metadata.source { source.append(("Source", value)) }
        if let value = metadata.device { source.append(("Recording device", value)) }
        for description in metadata.descriptions { source.append(("Description", description)) }
        if !source.isEmpty { sections.append(MetadataSection(title: "File information", rows: source)) }
        return sections
    }

    static func coordinate(_ coordinate: RouteCoordinate) -> String {
        String(format: "%.6f, %.6f", locale: Locale(identifier: "en_US_POSIX"), coordinate.latitude, coordinate.longitude)
    }

    private static func sensorRows(_ values: [SensorStatistics], locale: Locale) -> [(label: String, value: String)] {
        values.flatMap { stats in
            [("Average", stats.average), ("Maximum", stats.maximum), ("Minimum", stats.minimum)].compactMap { label, metric in
                guard let metric else { return nil }
                let prefix: String
                switch metric.origin {
                case .sampleAverage: prefix = "Sample average"
                case .sampleMaximum: prefix = "Sample maximum"
                case .sampleMinimum: prefix = "Sample minimum"
                case .estimated: prefix = "Calculated " + label.lowercased()
                case .file: prefix = label
                }
                let value: String
                switch stats.kind {
                case .speed: value = speed(metric.value, locale: locale)
                case .heartRate: value = number(metric.value, locale: locale) + " bpm"
                case .cadence: value = number(metric.value, locale: locale) + " rpm"
                case .power: value = number(metric.value, locale: locale) + " W"
                case .temperature:
                    value = measurement(metric.value, from: UnitTemperature.celsius,
                        to: locale.measurementSystem == .us ? .fahrenheit : .celsius, digits: 1, locale: locale)
                }
                return (prefix + " " + stats.kind.rawValue.lowercased(), value)
            }
        }
    }

    private static func speed(_ value: Double, locale: Locale) -> String {
        measurement(value, from: UnitSpeed.metersPerSecond,
                    to: locale.measurementSystem == .us ? .milesPerHour : .kilometersPerHour, digits: 1, locale: locale)
    }

    private static func number(_ value: Double, locale: Locale) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.maximumFractionDigits = 0
        return formatter.string(from: NSNumber(value: value)) ?? ""
    }

    private static func measurement<U: Dimension>(_ value: Double, from: U, to: U, digits: Int, locale: Locale) -> String {
        let formatter = MeasurementFormatter()
        formatter.locale = locale
        formatter.unitOptions = .providedUnit
        formatter.unitStyle = .short
        formatter.numberFormatter.maximumFractionDigits = digits
        return formatter.string(from: Measurement(value: value, unit: from).converted(to: to))
    }
}
