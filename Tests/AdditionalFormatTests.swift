import XCTest

final class AdditionalFormatTests: XCTestCase {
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
