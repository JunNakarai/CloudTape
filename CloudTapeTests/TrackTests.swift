import XCTest
@testable import CloudTape

final class TrackTests: XCTestCase {
    func testSearchMatchesMetadataAndExcludesUnrelatedTracks() {
        let root = URL(fileURLWithPath: "/music")
        let song = Track.from(url: root.appendingPathComponent("Song.mp3"), root: root)
            .withMetadata(title: "First Noel", artist: "Studio", album: "Sessions", duration: nil, artworkData: nil)
        let tracks = [song, Track.from(url: root.appendingPathComponent("Other.mp3"), root: root)]
        for query in ["noel", "STUDIO", "Sessions"] {
            XCTAssertEqual(tracks.filter { $0.matchesSearch(query) }, [song])
        }
        XCTAssertFalse(tracks.contains { $0.matchesSearch("missing") })
    }

    func testTrackFromURLUsesRelativeFolderAsSubtitle() {
        let root = URL(fileURLWithPath: "/tmp/CloudTape")
        let url = root.appendingPathComponent("Albums/Track One.mp3")

        let track = Track.from(url: url, root: root)

        XCTAssertEqual(track.id, url)
        XCTAssertEqual(track.title, "Track One")
        XCTAssertEqual(track.subtitle, "Albums")
        XCTAssertNil(track.artist)
        XCTAssertNil(track.album)
    }

    func testWithMetadataPrefersNonEmptyTitleAndArtistAlbumSubtitle() {
        let url = URL(fileURLWithPath: "/tmp/CloudTape/Track One.mp3")
        let track = Track.from(url: url, root: URL(fileURLWithPath: "/tmp/CloudTape"))

        let enriched = track.withMetadata(
            title: "  Metadata Title  ",
            artist: "Artist",
            album: "Album",
            duration: 123,
            artworkData: Data([0x01, 0x02])
        )

        XCTAssertEqual(enriched.title, "Metadata Title")
        XCTAssertEqual(enriched.subtitle, "Artist - Album")
        XCTAssertEqual(enriched.duration, 123)
        XCTAssertEqual(enriched.artworkData, Data([0x01, 0x02]))
    }

    func testMetadataEnrichmentPreservesAdditionDate() {
        let url = URL(fileURLWithPath: "/music/A.mp3")
        let date = Date(timeIntervalSince1970: 123)
        let track = Track.from(url: url, root: url.deletingLastPathComponent(), dateAdded: date)
        let enriched = track.withMetadata(title: "New title", artist: "Artist", album: nil, duration: 10, artworkData: nil)
        XCTAssertEqual(enriched.dateAdded, date)
        XCTAssertEqual(enriched.id, track.id)
    }

    func testWithMetadataKeepsFilenameTitleWhenMetadataTitleIsBlank() {
        let url = URL(fileURLWithPath: "/tmp/CloudTape/Track One.mp3")
        let track = Track.from(url: url, root: URL(fileURLWithPath: "/tmp/CloudTape"))

        let enriched = track.withMetadata(
            title: "   ",
            artist: nil,
            album: nil,
            duration: nil,
            artworkData: nil
        )

        XCTAssertEqual(enriched.title, "Track One")
        XCTAssertEqual(enriched.subtitle, track.subtitle)
    }
}
