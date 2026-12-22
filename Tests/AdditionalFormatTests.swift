import CoreGraphics
import XCTest

final class AdditionalFormatTests: XCTestCase {
    func testThumbnailFillsRetinaBitmapWithOrWithoutScaledCoordinates() throws {
        let fit = try FITFixture.file([
            FITFixture.record(latitude: 34, longitude: -118),
            FITFixture.record(latitude: 34.05, longitude: -118.03, seconds: 1),
            FITFixture.record(latitude: 34.1, longitude: -118, seconds: 2)
        ])
        let route = try FITRouteDecoder.decode(data: fit, filename: "ride.fit", includesProfile: false)
        let outline = try XCTUnwrap(RouteThumbnailOutline(segments: route.segments))
        for size in [16, 28, 32, 128, 342] {
            for scale: CGFloat in [1, 2] {
                let context = try XCTUnwrap(CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                    bytesPerRow: size * 4, space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                context.scaleBy(x: scale, y: scale)
                XCTAssertTrue(outline.draw(in: context))
                let bytes = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
                let pixels = stride(from: 0, to: size * size * 4, by: 4)
                XCTAssertTrue(pixels.allSatisfy { bytes[$0 + 3] == 255 && bytes[$0] < 142 },
                              "The full \(size) px canvas must be opaque, including the corners at \(scale)×.")
                let routePixels = pixels.filter { bytes[$0 + 1] > 120 }
                let rows = routePixels.map { $0 / context.bytesPerRow }
                let columns = routePixels.map { ($0 % context.bytesPerRow) / 4 }
                for axis in [rows, columns] {
                    let leading = try XCTUnwrap(axis.min())
                    let trailing = size - 1 - (try XCTUnwrap(axis.max()))
                    XCTAssertEqual(leading, trailing, accuracy: 1)
                }
                XCTAssertLessThan(try XCTUnwrap(rows.min()), size / 5)
                XCTAssertGreaterThanOrEqual(try XCTUnwrap(rows.max()), size * 4 / 5)
            }
        }
    }

    func testThumbnailSeparatesNearbyOutboundAndReturnLegs() throws {
        // The two legs are about three points apart in a 128-point thumbnail.
        let route = try GPXRouteDecoder.decode(data: Data("""
            <gpx><trk><trkseg><trkpt lat="0" lon="0"/><trkpt lat="0" lon="0.1"/>
            <trkpt lat="0.003" lon="0.1"/><trkpt lat="0.003" lon="0"/></trkseg></trk></gpx>
            """.utf8), filename: "return.gpx", includesProfile: false)
        let outline = try XCTUnwrap(RouteThumbnailOutline(segments: route.segments))
        for scale in [1, 2] {
            let size = 128 * scale
            let context = try XCTUnwrap(CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                bytesPerRow: size * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
            XCTAssertTrue(outline.draw(in: context))
            let pixels = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
            let middle = size / 2
            let green = (0..<size).map { pixels[$0 * context.bytesPerRow + middle * 4 + 1] }
            XCTAssertLessThan(green[middle], 60, "The gap should show the navy background.")
            XCTAssertTrue(green[..<middle].contains { $0 > 150 })
            XCTAssertTrue(green[middle...].contains { $0 > 150 })
        }
    }

    func testThumbnailDrawsRoutePixelsWithoutAProvider() throws {
        let summary = try GPXRouteDecoder.decode(data: Data("""
            <gpx><trk><trkseg><trkpt lat="34" lon="-118"/><trkpt lat="34.01" lon="-118.02"/>
            <trkpt lat="34.02" lon="-118"/></trkseg></trk></gpx>
            """.utf8), filename: "route.gpx", includesProfile: false)
        let outline = try XCTUnwrap(RouteThumbnailOutline(segments: summary.segments))
        let size = 128
        let context = try XCTUnwrap(CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
            bytesPerRow: size * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        XCTAssertTrue(outline.draw(in: context))
        let data = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        let cyanPixels = stride(from: 0, to: context.bytesPerRow * size, by: 4).count {
            data[$0] < 142 && data[$0 + 1] > 175 && data[$0 + 2] > 192
        }
        XCTAssertGreaterThan(cyanPixels, 25)
        XCTAssertTrue(summary.profile.isEmpty)
    }

    func testGPXPowerFollowsRecognizedFieldPrecedence() throws {
        let xml = """
        <gpx xmlns="http://www.topografix.com/GPX/1/1" xmlns:g="http://www.garmin.com/xmlschemas/TrackPointExtension/v1">
          <trk><trkseg><trkpt lat="34" lon="-118"><extensions>
            <g:TrackPointExtension><g:power>135</g:power><g:hr>151</g:hr></g:TrackPointExtension>
            <power>0</power>
          </extensions></trkpt>
          <trkpt lat="34.1" lon="-118"><extensions><power xmlns="urn:foreign">500</power></extensions></trkpt>
          </trkseg></trk>
        </gpx>
        """
        let result = try GPXRouteDecoder.decode(data: Data(xml.utf8), filename: "power.gpx")
        XCTAssertEqual(result.profile.map(\.power), [0, nil])
        XCTAssertEqual(result.profile.map(\.heartRate), [151, nil])
    }

    func testTCXPaddedDeclarationInPreviewAndThumbnail() throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8" standalone="no" ?>
        <TrainingCenterDatabase xmlns="http://www.garmin.com/xmlschemas/TrainingCenterDatabase/v2">
          <Activities><Activity Sport="Biking"><Lap><Track>
            <Trackpoint><Time>2026-01-01T12:00:00Z</Time>
              <Position><LatitudeDegrees>34</LatitudeDegrees><LongitudeDegrees>-118</LongitudeDegrees></Position>
              <AltitudeMeters>120</AltitudeMeters>
            </Trackpoint>
            <Trackpoint><Time>2026-01-01T12:00:05Z</Time>
              <Position><LatitudeDegrees>34.01</LatitudeDegrees><LongitudeDegrees>-118</LongitudeDegrees></Position>
              <AltitudeMeters>125</AltitudeMeters>
            </Trackpoint>
          </Track></Lap></Activity></Activities>
        </TrainingCenterDatabase>
        """
        for prefix in ["", "          ", "\r\n\t ", "\u{FEFF}  "] {
            let data = Data((prefix + xml).utf8)
            let preview = try TCXRouteDecoder.decode(data: data, filename: "ride.tcx")
            XCTAssertEqual(preview.pointCount, 2)
            XCTAssertEqual(preview.profile.count, 2)
            XCTAssertEqual(preview.durationSeconds, 5)
            let thumbnail = try TCXRouteDecoder.decode(data: data, filename: "ride.tcx", includesProfile: false)
            XCTAssertEqual(thumbnail.segments, preview.segments)
            XCTAssertTrue(thumbnail.profile.isEmpty)
        }
        for invalid in ["          " + xml.dropLast(1), "junk " + xml] {
            XCTAssertThrowsError(try TCXRouteDecoder.decode(data: Data(invalid.utf8), filename: "bad.tcx")) { error in
                guard case RouteXMLFileError.malformed("TCX") = error else { return XCTFail("\(error)") }
            }
        }
    }

    func testTCXCourseWithSeparateTracksAndCues() throws {
        let xml = """
        <TrainingCenterDatabase xmlns="http://www.garmin.com/xmlschemas/TrainingCenterDatabase/v2" xmlns:x="urn:other">
          <Courses>
            <Course><Name>Empty</Name><Lap><BeginPosition><LatitudeDegrees>4</LatitudeDegrees>
              <LongitudeDegrees>5</LongitudeDegrees></BeginPosition></Lap></Course>
            <Course><Name>  Pass &amp; Ridge </Name><x:Name>Foreign</x:Name>
              <Track>
                <Trackpoint><Position><LatitudeDegrees>34</LatitudeDegrees><LongitudeDegrees>-118</LongitudeDegrees></Position>
                  <AltitudeMeters>120</AltitudeMeters></Trackpoint>
                <Trackpoint><Position><LatitudeDegrees>34.01</LatitudeDegrees><LongitudeDegrees>-118</LongitudeDegrees></Position>
                  <AltitudeMeters>150</AltitudeMeters></Trackpoint>
              </Track>
              <Track>
                <Trackpoint><Position><LatitudeDegrees>35</LatitudeDegrees><LongitudeDegrees>-119</LongitudeDegrees></Position></Trackpoint>
                <Trackpoint><Position><LatitudeDegrees>35.01</LatitudeDegrees><LongitudeDegrees>-119</LongitudeDegrees></Position></Trackpoint>
              </Track>
              <CoursePoint><Name>Left</Name><Position><LatitudeDegrees>34.01</LatitudeDegrees>
                <LongitudeDegrees>-118</LongitudeDegrees></Position></CoursePoint>
              <CoursePoint><Name>Missing position</Name></CoursePoint>
            </Course>
            <Course><Name>Later</Name></Course>
          </Courses>
        </TrainingCenterDatabase>
        """
        let data = Data(xml.utf8)
        let route = try TCXRouteDecoder.decode(data: data, filename: "plan.TCX")
        XCTAssertEqual(route.metadata.name, "Pass & Ridge")
        XCTAssertNil(route.metadata.activityCount)
        XCTAssertNil(route.date)
        XCTAssertNil(route.durationSeconds)
        XCTAssertEqual(route.segments.map(\.count), [2, 2])
        XCTAssertEqual(try XCTUnwrap(route.distanceMeters), 2224, accuracy: 5)
        XCTAssertEqual(route.profile.map(\.elevation), [120, 150, nil, nil])
        XCTAssertEqual(route.profile.map(\.beginsSegment), [true, false, true, false])
        XCTAssertEqual(route.placemarks.map(\.name), ["Left"])
        XCTAssertEqual(route.placemarks.first?.coordinate, route.segments.first?.last)
        let icon = try TCXRouteDecoder.decode(data: data, filename: "plan.TCX", includesProfile: false)
        XCTAssertEqual(icon.segments, route.segments)
        XCTAssertNotNil(RouteThumbnailOutline(segments: icon.segments))
        XCTAssertTrue(icon.profile.isEmpty)
        XCTAssertTrue(icon.placemarks.isEmpty)
    }

    func testTCXPrefersActivityAndFallsBackToFirstDrawableCourse() throws {
        let track = """
        <Track>
          <Trackpoint><Position><LatitudeDegrees>34</LatitudeDegrees><LongitudeDegrees>-118</LongitudeDegrees></Position></Trackpoint>
          <Trackpoint><Position><LatitudeDegrees>35</LatitudeDegrees><LongitudeDegrees>-119</LongitudeDegrees></Position></Trackpoint>
        </Track>
        """
        let courses = "<Courses><Course><Name>First</Name>\(track)</Course><Course><Name>Next</Name>\(track)</Course></Courses>"
        func decode(_ body: String) throws -> RouteSummary {
            let xml = """
            <TrainingCenterDatabase xmlns="http://www.garmin.com/xmlschemas/TrainingCenterDatabase/v2">
              \(body)
            </TrainingCenterDatabase>
            """
            return try TCXRouteDecoder.decode(data: Data(xml.utf8), filename: "mixed.tcx")
        }
        let activity = "<Activities><Activity Sport=\"Running\"><Lap>\(track)</Lap></Activity></Activities>"
        for body in [activity + courses, courses + activity] {
            let result = try decode(body)
            XCTAssertEqual(result.metadata.activityTypes, ["Running"])
            XCTAssertNil(result.metadata.name)
            XCTAssertEqual(result.pointCount, 2)
        }
        XCTAssertEqual(try decode("<Activities><Activity/></Activities>" + courses).metadata.name, "First")
        XCTAssertThrowsError(try decode("<Courses><Course><Name>Empty</Name></Course></Courses>"))
    }

    func testTCXSelectsFirstValidActivityAndKeepsLapBreaks() throws {
        let xml = """
        <TrainingCenterDatabase xmlns="http://www.garmin.com/xmlschemas/TrainingCenterDatabase/v2"
             xmlns:ae="http://www.garmin.com/xmlschemas/ActivityExtension/v2">
          <Activities>
            <Activity Sport="Running"/>
            <Activity Sport="Biking">
              <Lap><Track><Trackpoint><Time>2026-01-01T12:00:00Z</Time>
                <Position><LatitudeDegrees>34</LatitudeDegrees><LongitudeDegrees>-118</LongitudeDegrees></Position>
                <AltitudeMeters>120</AltitudeMeters><HeartRateBpm><Value>142</Value></HeartRateBpm>
                <Cadence>86</Cadence><Extensions><ae:TPX><ae:Watts>0</ae:Watts></ae:TPX></Extensions>
              </Trackpoint></Track></Lap>
              <Lap><Track><Trackpoint><Time>2026-01-01T12:01:00.25Z</Time>
                <Position><LatitudeDegrees>35</LatitudeDegrees><LongitudeDegrees>-119</LongitudeDegrees></Position>
                <HeartRateBpm><Value>152</Value></HeartRateBpm>
              </Trackpoint></Track></Lap>
            </Activity>
            <Activity Sport="Other"/>
          </Activities>
        </TrainingCenterDatabase>
        """
        let result = try TCXRouteDecoder.decode(data: Data(xml.utf8), filename: "ride.TCX")
        XCTAssertEqual(result.segments.map(\.count), [1, 1])
        XCTAssertEqual(result.metadata.activityCount, 3)
        XCTAssertEqual(result.metadata.activityTypes, ["Biking"])
        XCTAssertEqual(result.profile.map(\.power), [0, nil])
        XCTAssertEqual(result.profile.map(\.heartRate), [142, 152])
        XCTAssertEqual(result.profile.map(\.beginsSegment), [true, true])
        XCTAssertEqual(result.durationSeconds, 60.25)
        XCTAssertNil(result.distanceMeters)
    }

    func testTCXIndoorSamplesAndNamespaceFiltering() throws {
        let xml = """
        <t:TrainingCenterDatabase xmlns:t="http://www.garmin.com/xmlschemas/TrainingCenterDatabase/v2" xmlns:u="urn:other">
          <t:Activities><t:Activity><t:Lap><t:Track>
            <t:Trackpoint><t:Time>2026-01-01T12:00:00Z</t:Time><t:HeartRateBpm><t:Value>135</t:Value></t:HeartRateBpm>
              <t:Extensions><u:TPX><u:Watts>400</u:Watts></u:TPX></t:Extensions>
            </t:Trackpoint>
          </t:Track></t:Lap></t:Activity></t:Activities>
        </t:TrainingCenterDatabase>
        """
        let result = try TCXRouteDecoder.decode(data: Data(xml.utf8), filename: "indoor.tcx")
        XCTAssertFalse(result.hasMapContent)
        XCTAssertEqual(result.profile.first?.heartRate, 135)
        XCTAssertNil(result.profile.first?.power)
    }

    func testKMLKeepsLinesSeparateAndIncludesNamedPointGeometry() throws {
        let xml = """
        <kml xmlns="http://www.opengis.net/kml/2.2"><Document><name>Pass</name>
          <Folder><Placemark><MultiGeometry>
            <LineString><coordinates>179,34,1 -179,35,6</coordinates></LineString>
            <LineString><coordinates>179.1,36 179.2,36</coordinates></LineString>
            <Point><coordinates>180,34.5</coordinates></Point>
          </MultiGeometry><name>Trailhead &amp; shelter</name></Placemark></Folder>
        </Document></kml>
        """
        let result = try KMLRouteDecoder.decode(data: Data(xml.utf8), filename: "pass.kml")
        XCTAssertEqual(result.metadata.name, "Pass")
        XCTAssertEqual(result.segments.map(\.count), [2, 2])
        XCTAssertEqual(result.placemarks.map(\.name), ["Trailhead & shelter"])
        let payload = try XCTUnwrap(MapLibreRoutePayload(result))
        XCTAssertEqual(payload.placemarks.first?.position[0], 180)
        XCTAssertLessThan(payload.bounds[1][0] - payload.bounds[0][0], 3)
    }

    func testPinOnlyKMLAndXMLRejections() throws {
        let xml = "<kml><Placemark><name>Summit</name><Point><coordinates>-118,34</coordinates></Point></Placemark></kml>"
        let result = try KMLRouteDecoder.decode(data: Data(xml.utf8), filename: "pin.kml")
        XCTAssertTrue(result.hasMapContent)
        XCTAssertFalse(result.hasRouteLine)
        XCTAssertNotNil(result.mapBounds)
        XCTAssertThrowsError(try KMLRouteDecoder.decode(
            data: Data(("<!DOCTYPE kml [<!ENTITY example 'example'>]>" + xml).utf8), filename: "entity.kml"))
        XCTAssertThrowsError(try KMLRouteDecoder.decode(
            data: Data("<kml><Placemark></kml>".utf8), filename: "malformed.kml"))
    }
}
