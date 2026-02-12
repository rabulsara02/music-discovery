//
//  Track.swift
//  Spotifly
//
//  Data model representing a single track from the Spotify Web API.
//  Maps directly to the Track object returned by endpoints such as
//  /v1/tracks/{id} and /v1/search?type=track.
//

import Foundation

/// A single audio track from the Spotify catalog.
///
/// `Track` is the core playback unit in Spotifly. It holds metadata surfaced
/// throughout the app — search results, album detail screens, the now-playing
/// bar, and playlist rows all render data from this model.
///
/// Conforms to:
/// - `Codable`      — JSON decoding/encoding against the Spotify Web API.
/// - `Identifiable` — SwiftUI list diffing via the Spotify-assigned `id`.
/// - `Hashable`     — Use in sets and as dictionary keys.
/// - `Equatable`    — Value-based equality checks.
struct Track: Codable, Identifiable, Hashable, Equatable {

    // MARK: - Stored Properties

    /// Spotify's unique identifier for the track (e.g. `"11dFghVXANMlKmJXsNCbNl"`).
    let id: String

    /// Display name of the track (e.g. `"Shake It Off"`).
    let name: String

    /// Ordered list of artists credited on the track.
    /// The first entry is the primary artist shown in most UI contexts.
    let artists: [Artist]

    /// The album this track belongs to, including artwork URLs.
    let album: Album

    /// A URL to a 30-second MP3 preview of the track.
    /// `nil` when Spotify does not provide a preview for this track.
    let previewURL: String?

    /// Track length in milliseconds (e.g. `219000` for a ~3:39 song).
    let durationMS: Int

    /// Popularity score from 0 (least popular) to 100 (most popular).
    /// Calculated by Spotify based on recent stream count and recency.
    let popularity: Int?

    /// Whether the track contains explicit lyrics or content.
    let explicit: Bool?

    // MARK: - CodingKeys

    /// Maps Swift camelCase property names to the Spotify API's snake_case JSON keys.
    enum CodingKeys: String, CodingKey {
        case id
        case name
        case artists
        case album
        case previewURL  = "preview_url"
        case durationMS  = "duration_ms"
        case popularity
        case explicit
    }

    // MARK: - Computed Properties

    /// The primary artist's name, used in compact UI rows.
    ///
    /// Returns `"Unknown Artist"` when the `artists` array is empty,
    /// which can occur with certain regional or removed catalog entries.
    var artistName: String {
        artists.first?.name ?? "Unknown Artist"
    }

    /// URL string for the track's album artwork.
    ///
    /// Returns the first available image URL from the album's image array,
    /// or an empty string if no artwork exists. Consumers should handle
    /// the empty-string case with a placeholder image.
    var imageURL: String {
        album.images.first?.url ?? ""
    }

    /// Human-readable duration formatted as `"M:SS"`.
    ///
    /// Converts `durationMS` from milliseconds into a minutes-and-seconds
    /// string suitable for display in track rows and the now-playing bar.
    ///
    /// ```
    /// 219000 → "3:39"
    /// 225000 → "3:45"
    ///  45000 → "0:45"
    /// ```
    var formattedDuration: String {
        let totalSeconds = durationMS / 1000
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

// MARK: - Preview Mock Data

extension Track {

    /// A sample `Track` populated with realistic placeholder data.
    ///
    /// Use this in SwiftUI previews and unit tests to avoid network calls
    /// while still rendering meaningful content on screen.
    static var mockTrack: Track {
        Track(
            id: "mock1",
            name: "Shake It Off",
            artists: [
                Artist(id: "artist1", name: "Taylor Swift")
            ],
            album: Album(
                id: "album1",
                name: "1989",
                images: [
                    SpotifyImage(url: "https://i.scdn.co/image/ab67616d0000b273a1b8b4a3fc1c5e9b1c3b5e7d", height: 640, width: 640)
                ]
            ),
            previewURL: "https://example.com/preview.mp3",
            durationMS: 219000,
            popularity: 85,
            explicit: false
        )
    }
}
