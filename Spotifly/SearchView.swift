//
//  SearchView.swift
//  Spotifly
//
//  The main search screen. Presents a native iOS search bar at the top and
//  renders one of four mutually exclusive states below it depending on what
//  the user has done and what the ViewModel reports:
//
//  ── UI State Machine ──────────────────────────────────────────────────
//
//  ┌──────────────┐  user types   ┌───────────┐  API responds  ┌─────────┐
//  │  Initial     │ ────────────► │  Loading  │ ──────────────► │ Results │
//  │  (prompt)    │               │  (spinner)│                 │  (list) │
//  └──────────────┘               └───────────┘                 └─────────┘
//                                       │                            │
//                                       │ API fails            query cleared
//                                       ▼                            │
//                                 ┌───────────┐                      │
//                                 │   Error   │                      │
//                                 │  (alert)  │ ◄────────────────────┘
//                                 └───────────┘        (retry)
//
//  The View itself contains zero business logic — it reads @Published
//  properties from SearchViewModel and renders the appropriate state.
//  User actions (typing, tapping retry) flow back to the ViewModel via
//  bindings and method calls.
//

import SwiftUI

/// The primary search screen showing a search bar and a list of track results.
///
/// Uses SwiftUI's `.searchable` modifier for the native iOS search experience
/// and delegates all state management to `SearchViewModel`. The view renders
/// four possible states — initial prompt, loading spinner, results list, and
/// empty/no-results — based solely on the ViewModel's published properties.
///
/// ```swift
/// // In your app's tab bar or navigation root:
/// SearchView()
/// ```
struct SearchView: View {

    // MARK: - State

    /// The ViewModel that owns search state and coordinates with SpotifyService.
    /// Created once with @StateObject so it survives view re-renders.
    @StateObject private var viewModel = SearchViewModel()

    // MARK: - Body

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                searchContent
            }
            .navigationTitle("Search")
            .searchable(
                text: $viewModel.searchQuery,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Songs, artists, albums..."
            )
            .alert("Error", isPresented: hasError) {
                Button("Retry") {
                    viewModel.retry()
                }
                Button("Cancel", role: .cancel) {
                    viewModel.errorMessage = nil
                }
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
        }
    }

    // MARK: - Subviews

    /// Selects the correct content view based on the current ViewModel state.
    ///
    /// Only one of these four branches is visible at any time — they are
    /// mutually exclusive by construction.
    @ViewBuilder
    private var searchContent: some View {
        if viewModel.isLoading {
            loadingState
        } else if viewModel.tracks.isEmpty && !viewModel.searchQuery.isEmpty {
            emptyState
        } else if !viewModel.tracks.isEmpty {
            resultsList
        } else {
            initialState
        }
    }

    /// Spinner shown while the API request is in flight.
    private var loadingState: some View {
        VStack {
            Spacer()
            ProgressView()
                .scaleEffect(1.5)
            Text("Searching...")
                .foregroundColor(.secondary)
                .padding(.top, Spacing.xs)
            Spacer()
        }
    }

    /// Shown when the search completed but returned zero results.
    private var emptyState: some View {
        VStack(spacing: Spacing.md) {
            Spacer()
            Image(systemName: "magnifyingglass")
                .font(.system(size: 60))
                .foregroundColor(.secondary)
            Text("No tracks found")
                .font(.title2)
                .fontWeight(.semibold)
            Text("Try a different search term")
                .foregroundColor(.secondary)
            Spacer()
        }
    }

    /// The scrollable list of track results, rendered with `TrackRowView`.
    private var resultsList: some View {
        List(viewModel.tracks) { track in
            TrackRowView(track: track)
                .contentShape(Rectangle())
                .onTapGesture {
                    // TODO: Play track preview via AudioPlayerService
                    print("Tapped: \(track.name)")
                }
        }
        .listStyle(.plain)
    }

    /// The landing state shown before the user has typed anything.
    private var initialState: some View {
        VStack(spacing: Spacing.md) {
            Spacer()
            Image(systemName: "music.note.list")
                .font(.system(size: 60))
                .foregroundColor(SpotiflyColors.brandGreen)
            Text("Search for Music")
                .font(.title2)
                .fontWeight(.semibold)
            Text("Find your favorite songs and artists")
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            Spacer()
        }
    }

    // MARK: - Helpers

    /// Binding that derives its Boolean value from `errorMessage != nil`.
    /// Drives the `.alert` modifier — the alert is presented when this is `true`
    /// and dismissed when the user taps a button (which nils out the message).
    private var hasError: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )
    }
}

// MARK: - Preview

#Preview {
    SearchView()
}
