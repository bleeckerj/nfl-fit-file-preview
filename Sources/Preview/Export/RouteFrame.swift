import Foundation

enum FrameRatio: String, CaseIterable {
    case wide = "16:9", landscape = "5:4", portrait = "4:5", story = "9:16"
    var pixels: CGSize {
        switch self {
        case .wide: return CGSize(width: 2400, height: 1350)
        case .landscape: return CGSize(width: 2400, height: 1920)
        case .portrait: return CGSize(width: 1920, height: 2400)
        case .story: return CGSize(width: 1080, height: 1920)
        }
    }
}

enum FrameField: String, CaseIterable {
    case name = "Name", date = "Date", distance = "Distance", elapsed = "Elapsed time"
    case ascent = "Ascent", descent = "Descent", graph = "Elevation graph"
}

struct RouteFrame {
    let summary: RouteSummary
    var ratio = FrameRatio.landscape
    var lockView = true
    var metric = Locale.current.measurementSystem != .us
    var fields: Set<FrameField> = [.name, .distance, .elapsed, .ascent, .graph]
    var name: String

    init(_ summary: RouteSummary) {
        self.summary = summary
        name = summary.metadata.name ?? (summary.filename as NSString).deletingPathExtension
        fields.formIntersection(available)
    }

    var available: Set<FrameField> {
        Set(FrameField.allCases.filter { $0 == .graph ? summary.metadata.elevation.hasProfile : value($0) != nil })
    }

    func altitude(_ meters: Double) -> String {
        (meters * (metric ? 1 : 1 / 0.3048)).formatted(.number.precision(.fractionLength(0))) + (metric ? " m" : " ft")
    }

    func value(_ field: FrameField) -> String? {
        switch field {
        case .name: return MetadataText.clean(name) ?? summary.metadata.name ?? (summary.filename as NSString).deletingPathExtension
        case .date: return summary.date?.formatted(date: .abbreviated, time: .omitted)
        case .distance:
            guard let meters = summary.distanceMeters else { return nil }
            let number = (meters / (metric ? 1000 : 1609.344)).formatted(.number.precision(.fractionLength(1)))
            return (summary.distanceIsEstimated ? "≈ " : "") + number + (metric ? " km" : " mi")
        case .elapsed:
            guard let elapsed = summary.elapsedSeconds, elapsed.isFinite, elapsed >= 0, elapsed < Double(Int.max) else { return nil }
            let seconds = Int(elapsed.rounded())
            return String(format: "%ld:%02ld:%02ld", seconds / 3600, seconds / 60 % 60, seconds % 60)
        case .ascent, .descent:
            let elevation = summary.metadata.elevation
            guard let number = field == .ascent ? elevation.ascent : elevation.descent else { return nil }
            return (number.origin == .estimated ? "≈ " : "") + altitude(number.value)
        case .graph: return nil
        }
    }

    var stats: [FrameField] {
        [.distance, .elapsed, .ascent, .descent].filter(fields.contains)
    }
    var hasTitle: Bool { !fields.isDisjoint(with: [.name, .date]) }
    var beside: Bool { ratio == .wide && fields.contains(.graph) && !stats.isEmpty }
    var footerHeight: CGFloat {
        guard !fields.isEmpty else { return 0 }
        let graph = fields.contains(.graph) && !beside
        let units = 36 + (hasTitle ? 56 : 0) + (stats.isEmpty ? 0 : 82) + (graph ? 112 : 0)
        return (CGFloat(units) * ratio.pixels.width / 1200).rounded()
    }

    var viewSize: CGSize {
        let size = ratio.pixels
        return CGSize(width: size.width, height: size.height - (lockView ? 0 : footerHeight))
    }
    var outputSize: CGSize {
        CGSize(width: viewSize.width, height: viewSize.height + footerHeight)
    }
    var dimensions: String { "\(Int(outputSize.width)) × \(Int(outputSize.height)) px" }
}
