import XCTest
import FITSwiftSDK

final class RouteMetadataTests: XCTestCase {
    func testFITCourseNameEnhancedElevationAndSummaryPrecedence() throws {
        let course = CourseMesg()
        try course.setName("Lake Loop")
        try course.setSport(.cycling)
        let a = try FITFixture.record()
        try a.setAltitude(100)
        try a.setEnhancedAltitude(-10)
        try a.setHeartRate(140)
        try a.setPower(0)
        let b = try FITFixture.record(latitude: 34.001, seconds: 30)
        try b.setAltitude(5)
        try b.setHeartRate(160)
        try b.setPower(200)
        let session = try FITFixture.session()
        try session.setTotalAscent(45)
        try session.setTotalDescent(25)
        try session.setAvgHeartRate(145)
        try session.setAvgSpeed(1)
        try session.setEnhancedAvgSpeed(4)
        try session.setTotalCalories(300)
        let result = try fit([course, a, b, session])
        XCTAssertEqual(result.metadata.name, "Lake Loop")
        XCTAssertEqual(result.metadata.elevation.minimum?.value, -10)
        XCTAssertEqual(result.metadata.elevation.ascent?.value, 45)
        XCTAssertEqual(result.metadata.elevation.ascent?.origin, .file)
        XCTAssertEqual(sensor(result, .heartRate)?.average?.value, 145)
        XCTAssertEqual(sensor(result, .speed)?.average?.value, 4)
        XCTAssertEqual(sensor(result, .power)?.average?.value, 100)
        XCTAssertEqual(sensor(result, .power)?.average?.origin, .sampleAverage)
        XCTAssertEqual(result.metadata.calories?.value, 300)
    }

    func testIndoorSensorsAndCreatorDeviceDoNotRequireGPS() throws {
        let record = try FITFixture.record(latitude: nil, longitude: nil)
        try record.setCadence(0)
        try record.setTemperature(-4)
        let peripheral = DeviceInfoMesg()
        try peripheral.setDeviceIndex(1)
        try peripheral.setProductName("Heart strap")
        let creator = DeviceInfoMesg()
        try creator.setDeviceIndex(0)
        try creator.setProductName("Recorder")
        let result = try fit([peripheral, creator, record])
        XCTAssertTrue(result.segments.isEmpty)
        XCTAssertEqual(result.metadata.device, "Recorder")
        XCTAssertEqual(sensor(result, .cadence)?.average?.value, 0)
        XCTAssertEqual(sensor(result, .temperature)?.minimum?.value, -4)
        XCTAssertFalse(result.metadata.elevation.hasProfile)
        let rows = MetadataFormatter.sections(for: result).flatMap(\.rows)
        XCTAssertTrue(rows.contains { $0.label.contains("cadence") })
        XCTAssertFalse(rows.contains { $0.label.contains("latitude") })
    }

    func testMultisessionTotalsAndSensorFallbackUseTimestamps() throws {
        let first = try FITFixture.session(timer: 100)
        try first.setTimestamp(DateTime(timestamp: FITFixture.start.timestamp + 100))
        try first.setAvgHeartRate(100)
        try first.setTotalAscent(10)
        let second = try FITFixture.session(timer: 100)
        try second.setStartTime(DateTime(timestamp: FITFixture.start.timestamp + 101))
        try second.setTimestamp(DateTime(timestamp: FITFixture.start.timestamp + 200))
        let sample = try FITFixture.record(seconds: 150)
        try sample.setHeartRate(160)
        // Summary-first ordering must not attach these samples to the wrong session.
        let result = try fit([first, second, sample])
        XCTAssertTrue(result.metadata.sensors.isEmpty)
        XCTAssertEqual(result.metadata.sessions.count, 2)
        XCTAssertEqual(result.metadata.sessions[0].sensors.first { $0.kind == .heartRate }?.average?.value, 100)
        XCTAssertEqual(result.metadata.sessions[1].sensors.first { $0.kind == .heartRate }?.average?.value, 160)
        XCTAssertNil(result.metadata.elevation.ascent, "Incomplete supplied totals cannot become a partial total")
    }

    func testLapsDoNotDoubleCountSessionTotalsAndInvalidSensorsAreAbsent() throws {
        let lap = LapMesg()
        try lap.setTotalAscent(100)
        let session = try FITFixture.session()
        try session.setTotalAscent(100)
        let record = try FITFixture.record()
        try record.setHeartRate(UInt8.max)
        try record.setPower(UInt16.max)
        let result = try fit([record, lap, session])
        XCTAssertEqual(result.metadata.elevation.ascent?.value, 100)
        XCTAssertNil(sensor(result, .heartRate))
        XCTAssertNil(sensor(result, .power))
    }

    func testGPXNamesElevationAndNamespaceSpecificSensorsFollowSelectedTrack() throws {
        let result = try gpx("""
        <metadata><name>Document</name><desc>A stored description.</desc></metadata>
        <rte><name>Planned route</name><rtept lat="1" lon="1"><ele>900</ele></rtept></rte>
        <trk><name>Selected track</name><type>Walk</type><trkseg>
        <trkpt lat="0" lon="0"><ele>-5</ele><extensions>
        <t:TrackPointExtension><t:hr>120</t:hr><t:cad>0</t:cad><t:atemp>-2</t:atemp></t:TrackPointExtension>
        </extensions></trkpt>
        <trkpt lat="0" lon="0.001"><ele>10</ele><extensions>
        <t:TrackPointExtension><t:hr>140</t:hr></t:TrackPointExtension>
        </extensions></trkpt></trkseg></trk>
        """)
        XCTAssertEqual(result.metadata.name, "Selected track")
        XCTAssertEqual(result.metadata.names, ["Selected track"])
        XCTAssertEqual(result.metadata.activityTypes, ["Walk"])
        XCTAssertEqual(result.metadata.elevation.ascent?.value, 15)
        XCTAssertEqual(result.metadata.elevation.minimum?.value, -5)
        XCTAssertEqual(sensor(result, .heartRate)?.average?.value, 130)
        XCTAssertEqual(sensor(result, .cadence)?.average?.value, 0)
        XCTAssertEqual(sensor(result, .temperature)?.average?.value, -2)
        XCTAssertEqual(result.metadata.source, "Fixture app")
    }

    func testGPXForeignAndNestedFieldsCannotInjectMetadata() throws {
        let result = try gpx("""
        <metadata><name xmlns="https://example.com">Wrong</name></metadata>
        <trk><extensions><name>Wrong</name></extensions><trkseg>
        <trkpt lat="0" lon="0"><ele xmlns="https://example.com">500</ele><extensions>
        <TrackPointExtension xmlns="https://example.com"><hr>180</hr></TrackPointExtension>
        <t:TrackPointExtension><t:wrapper><t:hr>190</t:hr></t:wrapper></t:TrackPointExtension>
        </extensions></trkpt></trkseg></trk>
        """)
        XCTAssertNil(result.metadata.name)
        XCTAssertEqual(result.metadata.elevation.elevatedPointCount, 0)
        XCTAssertTrue(result.metadata.sensors.isEmpty)
    }

    func testGPXPartialElevationNamesAndV2Extensions() throws {
        let result = try gpx("""
        <metadata><name>Document fallback</name></metadata>
        <trk><name>Empty track</name></trk>
        <trk><trkseg><trkpt lat="0" lon="0"><ele>0</ele></trkpt>
        <trkpt lat="0" lon="0.001"/>
        <trkpt lat="0" lon="0.002"><ele>10</ele><extensions>
        <v:TrackPointExtension xmlns:v="http://www.garmin.com/xmlschemas/TrackPointExtension/v2">
        <v:hr>150</v:hr><v:cad>255</v:cad><v:atemp>NaN</v:atemp></v:TrackPointExtension>
        </extensions></trkpt></trkseg></trk>
        """)
        XCTAssertEqual(result.metadata.name, "Document fallback")
        XCTAssertTrue(result.metadata.elevation.hasPartialCoverage)
        XCTAssertFalse(result.metadata.elevation.hasProfile)
        XCTAssertNil(result.metadata.elevation.ascent)
        XCTAssertEqual(sensor(result, .heartRate)?.average?.value, 150)
        XCTAssertNil(sensor(result, .cadence))
        XCTAssertNil(sensor(result, .temperature))
    }

    func testGPX10MetadataAndLongNamesRemainBounded() throws {
        let xml = """
        <g:gpx xmlns:g="http://www.topografix.com/GPX/1/0" version="1.0" creator="Old app">
        <g:name>Old name</g:name><g:rte><g:rtept lat="0" lon="0"><g:ele>-1</g:ele></g:rtept></g:rte></g:gpx>
        """
        let route = try GPXRouteDecoder.decode(data: Data(xml.utf8), filename: "old.gpx")
        XCTAssertEqual(route.metadata.name, "Old name")
        XCTAssertEqual(route.metadata.elevation.minimum?.value, -1)
        let long = try gpx("<metadata><name>" + String(repeating: "a", count: 5000) + "</name></metadata>")
        XCTAssertEqual(long.metadata.name?.count, 4096)
    }

    func testGPXCDATAAndMultipleTrackNames() throws {
        let result = try gpx("""
        <trk><name><![CDATA[First <loop>]]></name><desc><![CDATA[A & B]]></desc>
        <trkseg><trkpt lat="0" lon="0"/></trkseg></trk>
        <trk><name>Second loop</name><trkseg><trkpt lat="1" lon="1"/></trkseg></trk>
        """)
        XCTAssertEqual(result.metadata.name, "First <loop>")
        XCTAssertEqual(result.metadata.names, ["First <loop>", "Second loop"])
        XCTAssertEqual(result.metadata.descriptions, ["A & B"])
    }

    func testSensorTemperatureUsesRegionalUnits() throws {
        let record = try FITFixture.record(latitude: nil, longitude: nil)
        try record.setTemperature(0)
        let result = try fit([record])
        let usRows = MetadataFormatter.sections(for: result, locale: Locale(identifier: "en_US")).flatMap(\.rows)
        let metricRows = MetadataFormatter.sections(for: result, locale: Locale(identifier: "en_CA")).flatMap(\.rows)
        XCTAssertTrue(usRows.contains { $0.label == "Sample average sensor temperature" && $0.value.contains("32") })
        XCTAssertTrue(metricRows.contains { $0.label == "Sample average sensor temperature" && $0.value.contains("0") })
    }

    func testFormatterUsesUnitsAndKeepsCoordinatesCopyable() throws {
        let result = try gpx("""
        <trk><trkseg><trkpt lat="34" lon="-118"><ele>0</ele><time>2026-10-25T12:00:00Z</time></trkpt>
        <trkpt lat="34.001" lon="-118"><ele>20</ele><time>2026-10-25T12:01:00Z</time></trkpt></trkseg></trk>
        """)
        let us = Locale(identifier: "en_US")
        let metric = Locale(identifier: "en_CA")
        XCTAssertTrue(MetadataFormatter.length(100, elevation: true, locale: us).contains("328"))
        XCTAssertTrue(MetadataFormatter.length(100, elevation: true, locale: metric).contains("m"))
        let rows = MetadataFormatter.sections(for: result, locale: metric).flatMap(\.rows)
        XCTAssertTrue(rows.contains { $0.value == "34.000000, -118.000000" })
        XCTAssertTrue(rows.contains { $0.label == "Elapsed average speed (calculated)" })
    }

    private func sensor(_ route: RouteSummary, _ kind: SensorKind) -> SensorStatistics? {
        route.metadata.sensors.first { $0.kind == kind }
    }

    private func fit(_ messages: [Mesg]) throws -> RouteSummary {
        try FITRouteDecoder.decode(data: FITFixture.file(messages), filename: "sample.fit")
    }

    private func gpx(_ body: String) throws -> RouteSummary {
        let xml = """
        <gpx xmlns="http://www.topografix.com/GPX/1/1" xmlns:t="http://www.garmin.com/xmlschemas/TrackPointExtension/v1"
        version="1.1" creator="Fixture app">\(body)</gpx>
        """
        return try GPXRouteDecoder.decode(data: Data(xml.utf8), filename: "sample.gpx")
    }
}
