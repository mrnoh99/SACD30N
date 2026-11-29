import SwiftUI
import UIKit

/// 실물 리모컨과 같은 배치의 메인 화면.
struct RemoteView: View {
    @Environment(HEOSClient.self) private var heos
    @Environment(MarantzControl.self) private var ip
    @AppStorage(VolumeTarget.storageKey) private var volumeTargetRaw = VolumeTarget.amp.rawValue
    @State private var sheet: ActiveSheet?

    enum ActiveSheet: String, Identifiable {
        case settings, favorites, queue
        var id: String { rawValue }
    }

    private var volumeTarget: VolumeTarget { VolumeTarget(rawValue: volumeTargetRaw) ?? .amp }
    private var dispatcher: RemoteDispatcher {
        RemoteDispatcher(heos: heos, ip: ip, volumeTarget: volumeTarget)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                DisplayPanel(
                    volumeTarget: volumeTarget,
                    onSettings: { sheet = .settings },
                    onFavorites: { sheet = .favorites },
                    onQueue: { sheet = .queue }
                )

                remoteBody
            }
            .frame(maxWidth: 420)
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .background(Color(white: 0.05).ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .sheet(item: $sheet) { item in
            switch item {
            case .settings: SettingsView()
            case .favorites: FavoritesView()
            case .queue: QueueView()
            }
        }
        .alert("알림", isPresented: Binding(
            get: { heos.lastError != nil },
            set: { if !$0 { heos.lastError = nil } }
        )) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(heos.lastError ?? "")
        }
        .onAppear {
            if heos.status == .notConfigured { sheet = .settings }
        }
    }

    // MARK: - 리모컨 본체

    private var remoteBody: some View {
        VStack(spacing: 22) {
            topRow
            sourcePanel
            transport
            ampPanel
            menuRow
            cursorPad
            backSetupRow
            numberPad
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 24)
        .background(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(LinearGradient(colors: [Color(white: 0.24), Color(white: 0.13)],
                                     startPoint: .top, endPoint: .bottom))
                .shadow(color: .black.opacity(0.7), radius: 12, y: 6)
        )
    }

    private var topRow: some View {
        HStack {
            captioned("CD") { iconKey(.cdPower, "power", size: 50) }
            Spacer()
            captioned(" ") { iconKey(.eject, "eject.fill", size: 50, iconSize: 15) }
            Spacer()
            captioned(sleepCaption) { textKey(.sleep, "SLEEP", size: 50) }
            Spacer()
            captioned("AMP") { iconKey(.ampPower, "power", size: 50) }
        }
        .padding(.horizontal, 6)
    }

    private var sleepCaption: String {
        guard let minutes = ip.sleepMinutes, minutes > 0 else { return " " }
        return "\(minutes)분"
    }

    private var sourcePanel: some View {
        Grid(horizontalSpacing: 0, verticalSpacing: 16) {
            GridRow {
                sourceKey(.internetRadio, "INTERNET\nRADIO")
                sourceKey(.usb, "USB", active: ip.source == "USB")
                sourceKey(.musicServers, "MUSIC\nSERVERS")
            }
            GridRow {
                sourceKey(.optical, "OPTICAL", active: ip.source?.hasPrefix("OPTICAL") == true)
                sourceKey(.coaxial, "COAXIAL", active: ip.source == "COAXIAL")
                sourceKey(.usbDac, "USB-DAC", active: ip.source == "PC")
            }
            GridRow {
                sourceKey(.cd, "CD", active: ip.source == "CD")
                sourceKey(.bluetooth, "Bluetooth", active: ip.source == "BT")
                sourceKey(.favorites, "FAVORITES")
            }
        }
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .background(PanelOutline())
    }

    private func sourceKey(_ key: RemoteKey, _ title: String, active: Bool = false) -> some View {
        textKey(key, title, size: 58, active: active)
            .frame(maxWidth: .infinity)
    }

    private var transport: some View {
        VStack(spacing: 14) {
            HStack {
                iconKey(.previous, "backward.end.alt.fill", size: 58, iconSize: 17)
                    .frame(maxWidth: .infinity)
                iconKey(.playPause, "playpause.fill", size: 58, iconSize: 18)
                    .frame(maxWidth: .infinity)
                iconKey(.next, "forward.end.alt.fill", size: 58, iconSize: 17)
                    .frame(maxWidth: .infinity)
            }
            iconKey(.stop, "stop.fill", size: 58, iconSize: 15)
        }
    }

    private var ampPanel: some View {
        Grid(horizontalSpacing: 0, verticalSpacing: 6) {
            GridRow {
                iconKey(.inputUp, "chevron.up", size: 66, iconSize: 22)
                captioned("TONE/BALANCE") { roundKeyPlaceholder(size: 50) }
                iconKey(.volumeUp, "plus", size: 66, iconSize: 24)
            }
            GridRow {
                Text("INPUT").panelCaption()
                Color.clear.frame(height: 1)
                Text("VOLUME").panelCaption()
            }
            GridRow {
                iconKey(.inputDown, "chevron.down", size: 66, iconSize: 22)
                iconKey(.mute, isMuted ? "speaker.slash.fill" : "speaker.slash", size: 50, iconSize: 16,
                        active: isMuted)
                iconKey(.volumeDown, "minus", size: 66, iconSize: 24)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(PanelOutline(title: volumeTarget == .amp ? "AMP" : "SACD 30n"))
    }

    private var isMuted: Bool {
        volumeTarget == .player && (ip.muted ?? heos.isMuted)
    }

    private var menuRow: some View {
        HStack(alignment: .top) {
            VStack(spacing: 4) {
                Text("QUEUE").keyCaption()
                plainKey(.queueProgram, size: 46)
                Text("PROGRAM").keyCaption()
            }
            Spacer()
            VStack(spacing: 4) {
                Text("OPTION").keyCaption()
                plainKey(.option, size: 46)
            }
        }
        .padding(.horizontal, 22)
    }

    private var cursorPad: some View {
        CursorPad(
            isEnabled: dispatcher.isAvailable(.enter),
            action: { key in press(key) }
        )
    }

    private var backSetupRow: some View {
        HStack {
            VStack(spacing: 4) {
                Text("BACK").keyCaption()
                plainKey(.back, size: 46)
            }
            Spacer()
            VStack(spacing: 4) {
                Text("SETUP").keyCaption()
                plainKey(.setup, size: 46)
            }
        }
        .padding(.horizontal, 22)
    }

    private var numberPad: some View {
        let letters = ["@./", "ABC", "DEF", "GHI", "JKL", "MNO", "PQRS", "TUV", "WXYZ"]
        return Grid(horizontalSpacing: 0, verticalSpacing: 12) {
            GridRow {
                ForEach(1...4, id: \.self) { n in
                    numberKey(n, letters[n - 1])
                }
            }
            GridRow {
                ForEach(5...8, id: \.self) { n in
                    numberKey(n, letters[n - 1])
                }
            }
            GridRow {
                numberKey(9, letters[8])
                numberKey(0, "")
                captioned(" ") { textKey(.plus10, "+10", size: 48) }.frame(maxWidth: .infinity)
                captioned(" ") { textKey(.clear, "CLEAR", size: 48) }.frame(maxWidth: .infinity)
            }
            GridRow {
                captioned("RANDOM") { iconKey(.random, "shuffle", size: 44, iconSize: 14) }.frame(maxWidth: .infinity)
                captioned("REPEAT") { iconKey(.repeatMode, "repeat", size: 44, iconSize: 14) }.frame(maxWidth: .infinity)
                captioned("INFO") { iconKey(.info, "info", size: 44, iconSize: 15) }.frame(maxWidth: .infinity)
                captioned("DIMMER") { iconKey(.dimmer, "sun.max", size: 44, iconSize: 15) }.frame(maxWidth: .infinity)
            }
        }
    }

    private func numberKey(_ n: Int, _ letters: String) -> some View {
        captioned(letters.isEmpty ? " " : letters) {
            key(.digit(n), size: 48) {
                Text("\(n)").font(.system(size: 20, weight: .medium))
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - 키 생성 도우미

    private func press(_ key: RemoteKey) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        dispatcher.press(key)
    }

    private func key<Label: View>(_ key: RemoteKey, size: CGFloat, active: Bool = false,
                                  @ViewBuilder label: () -> Label) -> some View {
        Button { press(key) } label: { label() }
            .buttonStyle(RoundKeyStyle(size: size, active: active))
            .disabled(!dispatcher.isAvailable(key))
    }

    private func textKey(_ key: RemoteKey, _ title: String, size: CGFloat, active: Bool = false) -> some View {
        self.key(key, size: size, active: active) {
            Text(title)
                .font(.system(size: title.count > 8 ? 9 : 11, weight: .semibold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 4)
        }
    }

    private func iconKey(_ key: RemoteKey, _ symbol: String, size: CGFloat, iconSize: CGFloat = 16,
                         active: Bool = false) -> some View {
        self.key(key, size: size, active: active) {
            Image(systemName: symbol).font(.system(size: iconSize, weight: .semibold))
        }
    }

    private func plainKey(_ key: RemoteKey, size: CGFloat) -> some View {
        self.key(key, size: size) { Color.clear }
    }

    private func roundKeyPlaceholder(size: CGFloat) -> some View {
        Button {} label: { Color.clear }
            .buttonStyle(RoundKeyStyle(size: size, active: false))
            .disabled(true)
    }

    private func captioned<Content: View>(_ caption: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 5) {
            Text(caption).keyCaption()
            content()
        }
    }
}

// MARK: - 표시창

private struct DisplayPanel: View {
    @Environment(HEOSClient.self) private var heos
    @Environment(MarantzControl.self) private var ip
    let volumeTarget: VolumeTarget
    let onSettings: () -> Void
    let onFavorites: () -> Void
    let onQueue: () -> Void

    private let amber = Color(red: 1.0, green: 0.74, blue: 0.32)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Text(heos.currentPlayer?.name ?? "SACD 30n")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
                Spacer()
                indicator("HEOS", on: heos.isConnected)
                indicator("IP", on: ip.isConnected)
                Button(action: onSettings) {
                    Image(systemName: "gearshape.fill")
                }
                .foregroundStyle(.white.opacity(0.7))
            }

            HStack(spacing: 12) {
                artwork
                    .frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                VStack(alignment: .leading, spacing: 3) {
                    Text(sourceText)
                        .font(.system(.caption, design: .monospaced).weight(.bold))
                        .foregroundStyle(amber)
                    Text(title)
                        .font(.system(.subheadline, design: .monospaced).weight(.semibold))
                        .foregroundStyle(amber)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(amber.opacity(0.7))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 12) {
                statusText
                    .font(.system(.caption2, design: .monospaced).weight(.semibold))
                    .foregroundStyle(amber.opacity(0.85))
                Spacer()
                Button(action: onFavorites) { Image(systemName: "star.fill") }
                    .disabled(!heos.isConnected)
                Button(action: onQueue) { Image(systemName: "list.bullet") }
                    .disabled(!heos.isConnected)
            }
            .foregroundStyle(.white.opacity(0.75))
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.black)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )
        )
    }

    private var sourceText: String {
        if ip.power == false { return "STANDBY" }
        return ip.sourceLabel ?? "—"
    }

    private var title: String {
        guard let media = heos.nowPlaying else { return ip.power == false ? "" : " " }
        if !media.song.isEmpty { return media.song }
        return media.station
    }

    private var subtitle: String {
        guard let media = heos.nowPlaying else { return " " }
        return [media.artist, media.album].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private var statusText: Text {
        var parts: [String] = []
        if volumeTarget == .player {
            if let v = ip.volume {
                parts.append(String(format: v.truncatingRemainder(dividingBy: 1) == 0 ? "VOL %.0f" : "VOL %.1f", v))
            } else if heos.isConnected {
                parts.append("VOL \(Int(heos.volume))")
            }
            if ip.muted == true || (ip.muted == nil && heos.isMuted) { parts.append("MUTE") }
        }
        if let s = ip.sleepMinutes, s > 0 { parts.append("SLEEP \(s)") }
        switch heos.playState {
        case .play: parts.append("▶︎")
        case .pause: parts.append("❚❚")
        case .stop: parts.append("■")
        case .unknown: break
        }
        return Text(parts.joined(separator: "  "))
    }

    @ViewBuilder
    private var artwork: some View {
        if let url = heos.nowPlaying?.imageURL {
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFill()
                } else {
                    artPlaceholder
                }
            }
        } else {
            artPlaceholder
        }
    }

    private var artPlaceholder: some View {
        ZStack {
            Color(white: 0.12)
            Image(systemName: "opticaldisc")
                .font(.system(size: 28, weight: .thin))
                .foregroundStyle(amber.opacity(0.6))
        }
    }

    private func indicator(_ title: String, on: Bool) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(on ? Color.green : Color.red.opacity(0.8))
                .frame(width: 6, height: 6)
            Text(title)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.6))
        }
    }
}

// MARK: - 원형 커서 패드

private struct CursorPad: View {
    let isEnabled: Bool
    let action: (RemoteKey) -> Void

    private let gold = Color(red: 0.80, green: 0.64, blue: 0.36)
    private let diameter: CGFloat = 230

    var body: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [Color(white: 0.10), Color(white: 0.03)],
                                     center: .center, startRadius: 10, endRadius: diameter / 2))
                .overlay(Circle().stroke(
                    LinearGradient(colors: [gold, gold.opacity(0.4), gold],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 3))
                .shadow(color: .black.opacity(0.6), radius: 6, y: 3)

            direction(.cursorUp, glyph: Capsule().frame(width: 2, height: 16), offset: CGSize(width: 0, height: -82))
            direction(.cursorDown, glyph: Capsule().frame(width: 2, height: 16), offset: CGSize(width: 0, height: 82))
            direction(.cursorLeft, glyph: Capsule().frame(width: 16, height: 2), offset: CGSize(width: -82, height: 0))
            direction(.cursorRight, glyph: Capsule().frame(width: 16, height: 2), offset: CGSize(width: 82, height: 0))

            Button { action(.enter) } label: {
                Text("ENTER").font(.system(size: 14, weight: .semibold))
            }
            .buttonStyle(RoundKeyStyle(size: 88, active: false))
        }
        .frame(width: diameter, height: diameter)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.5)
    }

    private func direction<G: View>(_ key: RemoteKey, glyph: G, offset: CGSize) -> some View {
        Button { action(key) } label: {
            glyph
                .foregroundStyle(.white.opacity(0.8))
                .frame(width: 64, height: 64)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressHighlightStyle())
        .offset(offset)
    }
}

// MARK: - 스타일

private struct RoundKeyStyle: ButtonStyle {
    let size: CGFloat
    let active: Bool

    func makeBody(configuration: Configuration) -> some View {
        RoundKey(configuration: configuration, size: size, active: active)
    }

    private struct RoundKey: View {
        let configuration: ButtonStyleConfiguration
        let size: CGFloat
        let active: Bool
        @Environment(\.isEnabled) private var isEnabled

        private let gold = Color(red: 0.86, green: 0.70, blue: 0.40)

        var body: some View {
            configuration.label
                .foregroundStyle(.white.opacity(isEnabled ? 0.92 : 0.35))
                .frame(width: size, height: size)
                .background(
                    Circle().fill(LinearGradient(
                        colors: [Color(white: configuration.isPressed ? 0.30 : 0.20), Color(white: 0.06)],
                        startPoint: .top, endPoint: .bottom))
                )
                .overlay(Circle().stroke(active ? gold : Color.white.opacity(0.07), lineWidth: active ? 2 : 1))
                .shadow(color: .black.opacity(0.65), radius: configuration.isPressed ? 1 : 3,
                        y: configuration.isPressed ? 1 : 3)
                .scaleEffect(configuration.isPressed ? 0.94 : 1)
                .contentShape(Circle())
                .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
        }
    }
}

private struct PressHighlightStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Circle().fill(Color.white.opacity(configuration.isPressed ? 0.12 : 0)))
    }
}

private struct PanelOutline: View {
    var title: String? = nil
    private let gold = Color(red: 0.80, green: 0.68, blue: 0.48)

    var body: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .stroke(gold.opacity(0.45), lineWidth: 1)
            .overlay(alignment: .bottom) {
                if let title {
                    Text(title)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(gold.opacity(0.9))
                        .padding(.horizontal, 8)
                        .background(Color(white: 0.14))
                        .offset(y: 7)
                }
            }
    }
}

private extension Text {
    func keyCaption() -> some View {
        self.font(.system(size: 10, weight: .semibold))
            .foregroundStyle(Color.white.opacity(0.55))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    func panelCaption() -> some View {
        self.font(.system(size: 10, weight: .semibold))
            .foregroundStyle(Color(red: 0.80, green: 0.68, blue: 0.48).opacity(0.7))
    }
}

#Preview {
    RemoteView()
        .environment(HEOSClient())
        .environment(MarantzControl())
}
