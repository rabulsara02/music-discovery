//
//  TrackRowView.swift
//  Spotifly
//
//  A reusable row component that displays a single track's metadata in a
//  compact horizontal layout. Designed to be embedded in any List or
//  LazyVStack — search results, favorites, playlist detail, etc.
//
//  ── Layout ────────────────────────────────────────────────────────────
//
//  ┌────────┬────────────────────────────────┬──────────┐
//  │        │  Track Name                    │  3:45    │
//  │  Art   │  [E] Artist Name               │    ♡    │
//  │ 56×56  │                                │          │
//  └────────┴────────────────────────────────┴──────────┘
//
//  ── Why AsyncImage? ───────────────────────────────────────────────────
//
//  Album artwork URLs come from the Spotify API at runtime, so we can't
//  bundle them in the asset catalog. AsyncImage loads the image from the
//  network on a background thread and caches it for the lifetime of the
//  view hierarchy. The phase-based switch gives us granular control over
//  loading (ProgressView), success (the actual artwork), and failure
//  (a music-note placeholder) without writing any custom image-loading code.
//

import SwiftUI

/// A single track row showing album art, title, artist, and duration.
///
/// Accepts a `Track` value and renders its metadata in a layout that
/// mirrors Spotify's track rows. The row is stateless beyond the image
/// load — all data comes from the injected `Track` and all interactions
/// are handled by the parent view via `.onTapGesture` or `Button`.
///
/// ```swift
/// List(tracks) { track in
///     TrackRowView(track: track)
///         .onTapGesture { play(track) }
/// }
/// ```
struct TrackRowView: View {

    // MARK: - Properties

    /// The track whose metadata this row displays.
    let track: Track

    // MARK: - Body

    var body: some View {
        HStack(spacing: Spacing.sm) {

            // ── Album Artwork ──────────────────────────────────────────
            albumArtwork

            // ── Track Info ─────────────────────────────────────────────
            trackInfo

            Spacer()

            // ── Duration & Actions ─────────────────────────────────────
            trailingInfo
        }
        .padding(.vertical, Spacing.xs)
        .contentShape(Rectangle())
    }

    // MARK: - Subviews

    /// Album artwork loaded asynchronously from the track's image URL.
    /// Shows a spinner while loading and a music-note icon on failure.
    private var albumArtwork: some View {
        AsyncImage(url: URL(string: track.imageURL)) { phase in
            switch phase {
            case .empty:
                Rectangle()
                    .fill(Color.gray.opacity(0.2))
                    .overlay {
                        ProgressView()
                    }

            case .success(let image):
                image
                    .resizable()
                    .aspectRatio(contentMode: .fill)

            case .failure:
                Rectangle()
                    .fill(Color.gray.opacity(0.2))
                    .overlay {
                        Image(systemName: "music.note")
                            .foregroundColor(.gray)
                    }

            @unknown default:
                EmptyView()
            }
        }
        .frame(width: 56, height: 56)
        .cornerRadius(4)
    }

    /// Track name and artist label, stacked vertically.
    /// Both lines are truncated to one line to keep rows a uniform height.
    private var trackInfo: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(track.name)
                .font(.body)
                .fontWeight(.medium)
                .foregroundColor(.primary)
                .lineLimit(1)

            HStack(spacing: Spacing.xxs) {
                // Explicit-content badge, shown only when applicable.
                if track.explicit == true {
                    Image(systemName: "e.square.fill")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                Text(track.artistName)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
    }

    /// Duration label and a heart icon placeholder for the favorites feature.
    private var trailingInfo: some View {
        VStack(alignment: .trailing, spacing: Spacing.xxs) {
            Text(track.formattedDuration)
                .font(.caption)
                .foregroundColor(.secondary)

            Image(systemName: "heart")
                .font(.body)
                .foregroundColor(.secondary)
        }
    }
}

// MARK: - Preview

#Preview {
    List {
        TrackRowView(track: .mockTrack)
        TrackRowView(track: .mockTrack)
    }
    .listStyle(.plain)
}
