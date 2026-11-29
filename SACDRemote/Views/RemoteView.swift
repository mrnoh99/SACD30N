import SwiftUI

struct RemoteView: View {
    @Environment(HEOSClient.self) private var client
    @State private var showSettings = false
    @State private var showFavorites = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 28) {
                    StatusBanner(status: client.status)
                    NowPlayingSection()
                    TransportSection()
                    VolumeSection()
                    InputSection()
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .refreshable { await client.refreshPlayerState() }
            .navigationTitle(client.currentPlayer?.name ?? "SACD 30n")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showFavorites = true } label: {
                        Image(systemName: "star")
                    }
                    .disabled(!client.isConnected)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .sheet(isPresented: $showFavorites) { FavoritesView() }
            .alert("알림", isPresented: Binding(
                get: { client.lastError != nil },
                set: { if !$0 { client.lastError = nil } }
            )) {
                Button("확인", role: .cancel) {}
            } message: {
                Text(client.lastError ?? "")
            }
            .onAppear {
                if client.status == .notConfigured { showSettings = true }
            }
        }
    }
}

// MARK: - 상태 표시

private struct StatusBanner: View {
    let status: HEOSClient.Status

    var body: some View {
        if status != .connected {
            HStack(spacing: 8) {
                if status == .connecting {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "wifi.exclamationmark")
                }
                Text(status.label)
                    .font(.footnote)
                    .lineLimit(2)
                Spacer()
            }
            .padding(12)
            .background(.orange.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
        }
    }
}

// MARK: - 현재 재생

private struct NowPlayingSection: View {
    @Environment(HEOSClient.self) private var client

    var body: some View {
        VStack(spacing: 14) {
            artwork
                .frame(width: 220, height: 220)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .shadow(color: .black.opacity(0.2), radius: 8, y: 4)

            VStack(spacing: 4) {
                Text(title)
                    .font(.title3.weight(.semibold))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }

            if client.durationMs > 0 {
                VStack(spacing: 2) {
                    ProgressView(value: Double(min(client.positionMs, client.durationMs)),
                                 total: Double(client.durationMs))
                    HStack {
                        Text(formatTime(client.positionMs))
                        Spacer()
                        Text(formatTime(client.durationMs))
                    }
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var title: String {
        guard let media = client.nowPlaying else { return "재생 중인 항목 없음" }
        return media.song.isEmpty ? (media.station.isEmpty ? "—" : media.station) : media.song
    }

    private var subtitle: String {
        guard let media = client.nowPlaying else { return " " }
        return [media.artist, media.album].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    @ViewBuilder
    private var artwork: some View {
        if let url = client.nowPlaying?.imageURL {
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFill()
                } else {
                    placeholder
                }
            }
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        ZStack {
            LinearGradient(colors: [.gray.opacity(0.35), .gray.opacity(0.15)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: "opticaldisc")
                .font(.system(size: 72, weight: .thin))
                .foregroundStyle(.secondary)
        }
    }

    private func formatTime(_ ms: Int) -> String {
        let seconds = ms / 1000
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

// MARK: - 재생 버튼

private struct TransportSection: View {
    @Environment(HEOSClient.self) private var client

    var body: some View {
        HStack(spacing: 0) {
            control("backward.fill", size: 28) { client.previous() }
            control(client.playState == .play ? "pause.circle.fill" : "play.circle.fill", size: 64) {
                client.togglePlayPause()
            }
            control("forward.fill", size: 28) { client.next() }
        }
        .overlay(alignment: .trailing) {
            Button { client.stop() } label: {
                Image(systemName: "stop.fill").font(.system(size: 18))
            }
            .foregroundStyle(.secondary)
            .padding(.trailing, 4)
        }
        .disabled(!client.isConnected)
    }

    private func control(_ symbol: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size))
                .frame(maxWidth: .infinity, minHeight: 72)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 볼륨

private struct VolumeSection: View {
    @Environment(HEOSClient.self) private var client

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 14) {
                Button { client.toggleMute() } label: {
                    Image(systemName: client.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .frame(width: 28)
                }
                .foregroundStyle(client.isMuted ? Color.red : Color.primary)

                Slider(
                    value: Binding(get: { client.volume }, set: { client.setVolume($0) }),
                    in: 0...100,
                    step: 1,
                    onEditingChanged: { editing in
                        client.isAdjustingVolume = editing
                    }
                )

                Text("\(Int(client.volume))")
                    .font(.body.monospacedDigit())
                    .frame(width: 34, alignment: .trailing)
            }

            HStack(spacing: 12) {
                stepButton("minus") { client.volumeDown() }
                stepButton("plus") { client.volumeUp() }
            }
        }
        .padding(16)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14))
        .disabled(!client.isConnected)
    }

    private func stepButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.title3.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.bordered)
    }
}

// MARK: - 입력 전환

private struct InputSection: View {
    @Environment(HEOSClient.self) private var client

    private let columns = [GridItem(.adaptive(minimum: 96), spacing: 10)]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("입력").font(.headline)
                Spacer()
                if !client.inputsFromDevice {
                    Text("기본 목록").font(.caption).foregroundStyle(.secondary)
                }
            }
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(client.inputs) { input in
                    Button { client.playInput(input) } label: {
                        VStack(spacing: 6) {
                            Image(systemName: input.symbolName).font(.title3)
                            Text(input.name).font(.caption).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, minHeight: 64)
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .disabled(!client.isConnected)
    }
}

#Preview {
    RemoteView().environment(HEOSClient())
}
