import SwiftUI

struct TestView: View {
    @State private var testResults: [String] = []
    @State private var isLoading = false

    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Text("Spotifly Service Tester")
                    .font(.title)
                    .fontWeight(.bold)

                if isLoading {
                    ProgressView()
                        .scaleEffect(1.5)
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(testResults, id: \.self) { result in
                            Text(result)
                                .font(.system(.body, design: .monospaced))
                                .padding(8)
                                .background(Color.gray.opacity(0.2))
                                .cornerRadius(4)
                        }
                    }
                    .padding()
                }

                VStack(spacing: 15) {
                    Button("Test 1: Get Auth Token") {
                        test1_AuthToken()
                    }
                    .buttonStyle(.borderedProminent)

                    Button("Test 2: Search for 'Swift'") {
                        test2_SearchTracks()
                    }
                    .buttonStyle(.borderedProminent)

                    Button("Test 3: Search for 'Taylor Swift'") {
                        test3_SearchTaylorSwift()
                    }
                    .buttonStyle(.borderedProminent)

                    Button("Clear Results") {
                        testResults.removeAll()
                    }
                    .buttonStyle(.bordered)
                }
                .padding()
            }
            .navigationTitle("Tests")
        }
    }

    // TEST 1: Authentication
    func test1_AuthToken() {
        testResults.append("--- TEST 1: AUTH TOKEN ---")
        isLoading = true

        Task {
            do {
                let token = try await AuthService.shared.getValidToken()
                testResults.append("✅ Got token: \(token.prefix(20))...")
                testResults.append("Token length: \(token.count) characters")
            } catch {
                testResults.append("❌ Auth failed: \(error.localizedDescription)")
            }
            isLoading = false
        }
    }

    // TEST 2: Search for "Swift"
    func test2_SearchTracks() {
        testResults.append("--- TEST 2: SEARCH 'SWIFT' ---")
        isLoading = true

        Task {
            do {
                let tracks = try await SpotifyService.shared.searchTracks(query: "Swift")
                testResults.append("✅ Found \(tracks.count) tracks")

                if let first = tracks.first {
                    testResults.append("First track:")
                    testResults.append("  Name: \(first.name)")
                    testResults.append("  Artist: \(first.artistName)")
                    testResults.append("  Duration: \(first.formattedDuration)")
                    testResults.append("  Has preview: \(first.previewURL != nil ? "Yes" : "No")")
                }
            } catch {
                testResults.append("❌ Search failed: \(error.localizedDescription)")
            }
            isLoading = false
        }
    }

    // TEST 3: Search for "Taylor Swift"
    func test3_SearchTaylorSwift() {
        testResults.append("--- TEST 3: SEARCH 'TAYLOR SWIFT' ---")
        isLoading = true

        Task {
            do {
                let tracks = try await SpotifyService.shared.searchTracks(query: "Taylor Swift", limit: 5)
                testResults.append("✅ Found \(tracks.count) tracks")

                for (index, track) in tracks.enumerated() {
                    testResults.append("\(index + 1). \(track.name)")
                    testResults.append("   By: \(track.artistName)")
                    testResults.append("   Preview: \(track.previewURL?.prefix(30) ?? "None")...")
                }
            } catch let error as SpotifyError {
                testResults.append("❌ Spotify Error: \(error.errorDescription ?? "Unknown")")
            } catch {
                testResults.append("❌ Error: \(error.localizedDescription)")
            }
            isLoading = false
        }
    }
}

#Preview {
    TestView()
}
