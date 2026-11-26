import Foundation
import FITSwiftSDK

/// FIT-specific field mapping; shared calculation and presentation stay outside the SDK boundary.
struct FITMetadataAccumulator {
    private struct Sample {
        let timestamp: UInt32?
        let values: [Double?]
    }
    private struct Session {
        let start: UInt32?
        let end: UInt32?
        var details: RouteSessionDetails
        let ascent: Double?
        let descent: Double?
        let minimum: Double?
        let maximum: Double?
    }
    private var metadata = RouteMetadata()
    private var sessions: [Session] = []
    private var samples: [Sample] = []
    private var fileManufacturer: Manufacturer?
    private var fileProduct: UInt16?
    private var fileSerial: UInt32?
    private var creatorDevices: [DeviceInfoMesg] = []

    mutating func readRecord(_ record: RecordMesg) -> (power: Double?, heartRate: Double?) {
        let power = record.getPower().map(Double.init)
        let heartRate = record.getHeartRate().map(Double.init)
        samples.append(Sample(timestamp: timestamp(record.getTimestamp()), values: [
            record.getEnhancedSpeed() ?? record.getSpeed(), heartRate, record.getCadence().map(Double.init),
            power, record.getTemperature().map(Double.init)
        ]))
        return (power, heartRate)
    }

    mutating func read(_ mesg: Mesg) {
        switch mesg.mesgNum {
        case MesgNum.session.rawValue:
            let value = SessionMesg(mesg: mesg)
            let activity = Self.activity(value.getSport(), value.getSubSport())
            let supplied: [SensorStatistics] = [
                stats(.speed, value.getEnhancedAvgSpeed() ?? value.getAvgSpeed(),
                      value.getEnhancedMaxSpeed() ?? value.getMaxSpeed()),
                stats(.heartRate, value.getAvgHeartRate().map(Double.init), value.getMaxHeartRate().map(Double.init)),
                stats(.cadence, value.getAvgCadence().map(Double.init), value.getMaxCadence().map(Double.init)),
                stats(.power, value.getAvgPower().map(Double.init), value.getMaxPower().map(Double.init)),
                stats(.temperature, value.getAvgTemperature().map(Double.init),
                      value.getMaxTemperature().map(Double.init), value.getMinTemperature().map(Double.init))
            ].filter { $0.average != nil || $0.maximum != nil || $0.minimum != nil }
            sessions.append(Session(start: timestamp(value.getStartTime()), end: timestamp(value.getTimestamp()),
                details: RouteSessionDetails(activity: activity, sensors: supplied,
                                             calories: RouteMetric(value.getTotalCalories().map(Double.init))),
                ascent: value.getTotalAscent().map(Double.init), descent: value.getTotalDescent().map(Double.init),
                minimum: value.getEnhancedMinAltitude() ?? value.getMinAltitude(),
                maximum: value.getEnhancedMaxAltitude() ?? value.getMaxAltitude()))
        case MesgNum.course.rawValue:
            let course = CourseMesg(mesg: mesg)
            if let name = MetadataText.clean(course.getName()) { metadata.names.append(name) }
            if let activity = Self.activity(course.getSport(), course.getSubSport()) {
                metadata.activityTypes.append(activity)
            }
        case MesgNum.fileId.rawValue:
            let file = FileIdMesg(mesg: mesg)
            fileManufacturer = file.getManufacturer()
            fileProduct = file.getProduct()
            fileSerial = file.getSerialNumber()
            metadata.device = MetadataText.clean(file.getProductName())
        case MesgNum.deviceInfo.rawValue:
            creatorDevices.append(DeviceInfoMesg(mesg: mesg))
        default: break
        }
    }

    func finish(elevation: RouteElevation) throws -> RouteMetadata {
        var result = metadata
        result.name = result.names.first
        result.names = MetadataText.unique(result.names)
        result.activityTypes = MetadataText.unique(result.activityTypes + sessions.compactMap { $0.details.activity })
        result.elevation = elevation
        if let value = completeTotal(sessions.map(\.ascent)) { result.elevation.ascent = RouteMetric(value) }
        if let value = completeTotal(sessions.map(\.descent)) { result.elevation.descent = RouteMetric(value) }
        if !sessions.isEmpty, sessions.allSatisfy({ $0.minimum?.isFinite == true }) {
            result.elevation.minimum = RouteMetric(sessions.compactMap(\.minimum).min(), allowsNegative: true)
        }
        if !sessions.isEmpty, sessions.allSatisfy({ $0.maximum?.isFinite == true }) {
            result.elevation.maximum = RouteMetric(sessions.compactMap(\.maximum).max(), allowsNegative: true)
        }
        result.calories = RouteMetric(completeTotal(sessions.map { $0.details.calories?.value }))
        var allSamples = SensorAccumulator()
        var sessionSamples = Array(repeating: SensorAccumulator(), count: sessions.count)
        for sample in samples {
            try Task.checkCancellation()
            for (kind, value) in zip(SensorKind.allCases, sample.values) { allSamples.append(value, for: kind) }
            // Timestamp attribution also works when summaries precede samples in the file.
            if let time = sample.timestamp, let index = sessions.indices.first(where: {
                guard let start = sessions[$0].start, let end = sessions[$0].end else { return false }
                return time >= start && time <= end
            }) {
                for (kind, value) in zip(SensorKind.allCases, sample.values) {
                    sessionSamples[index].append(value, for: kind)
                }
            }
        }
        if sessions.count <= 1 {
            result.sensors = SensorAccumulator.filling(sessions.first?.details.sensors ?? [], with: allSamples.statistics)
        } else {
            result.sessions = sessions.enumerated().map { index, session in
                var details = session.details
                details.sensors = SensorAccumulator.filling(details.sensors, with: sessionSamples[index].statistics)
                return details
            }
        }
        let device = creatorDevices.first { $0.getDeviceIndex() == DeviceIndexValues.creator }
            ?? creatorDevices.first {
                guard let manufacturer = fileManufacturer, let product = fileProduct, let serial = fileSerial else {
                    return false
                }
                return $0.getManufacturer() == manufacturer && $0.getProduct() == product && $0.getSerialNumber() == serial
            }
        result.device = result.device ?? MetadataText.clean(device?.getProductName())
        if let maker = fileManufacturer ?? device?.getManufacturer(), maker != .invalid {
            result.source = MetadataText.humanize(String(describing: maker))
        }
        if result.device == nil, let product = fileProduct ?? device?.getProduct() {
            result.device = "Product \(product)"
        }
        return result
    }

    private func stats(_ kind: SensorKind, _ average: Double?, _ maximum: Double?, _ minimum: Double? = nil) -> SensorStatistics {
        SensorStatistics(kind: kind,
            average: RouteMetric(kind == .heartRate && average == 0 ? nil : average, allowsNegative: kind == .temperature),
            maximum: RouteMetric(kind == .heartRate && maximum == 0 ? nil : maximum, allowsNegative: kind == .temperature),
            minimum: RouteMetric(minimum, allowsNegative: kind == .temperature))
    }

    private func timestamp(_ value: DateTime?) -> UInt32? {
        guard let value, value.timestamp != DateTime.invalid else { return nil }
        return value.timestamp
    }

    private func completeTotal(_ values: [Double?]) -> Double? {
        guard !values.isEmpty, values.allSatisfy({ RouteMetric($0) != nil }) else { return nil }
        return values.compactMap { $0 }.reduce(0, +)
    }

    private static func activity(_ sport: Sport?, _ subSport: SubSport?) -> String? {
        guard let sport, sport != .invalid else { return nil }
        var text = MetadataText.humanize(String(describing: sport))
        if let subSport, subSport != .invalid, subSport != .generic {
            text += " · " + MetadataText.humanize(String(describing: subSport))
        }
        return text
    }
}
