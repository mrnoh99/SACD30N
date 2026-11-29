import SwiftUI

struct SettingsView: View {
    @Environment(HEOSClient.self) private var client
    @Environment(\.dismiss) private var dismiss
    @State private var hostText = ""
    @State private var scanner = NetworkScanner()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("예: 192.168.0.50", text: $hostText)
                        .keyboardType(.numbersAndPunctuation)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .onSubmit(applyHost)
                    Button("연결", action: applyHost)
                        .disabled(hostText.trimmingCharacters(in: .whitespaces).isEmpty)
                } header: {
                    Text("SACD 30n IP 주소")
                } footer: {
                    Text("기기 메뉴의 네트워크 정보나 공유기 관리 화면에서 확인할 수 있습니다. 공유기에서 고정 IP(DHCP 예약)를 지정해 두면 편합니다.")
                }

                Section {
                    Button {
                        Task { await scanner.scan() }
                    } label: {
                        HStack {
                            Text(scanner.isScanning ? "검색 중…" : "네트워크에서 찾기")
                            Spacer()
                            if scanner.isScanning { ProgressView() }
                        }
                    }
                    .disabled(scanner.isScanning)

                    if scanner.isScanning {
                        ProgressView(value: scanner.progress)
                    }
                    if let message = scanner.message, !scanner.isScanning {
                        Text(message).font(.footnote).foregroundStyle(.secondary)
                    }
                    ForEach(scanner.devices) { device in
                        Button {
                            hostText = device.host
                            applyHost()
                        } label: {
                            VStack(alignment: .leading) {
                                Text(device.name)
                                Text("\(device.model)  \(device.host)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                } header: {
                    Text("자동 검색")
                }

                if client.players.count > 1 {
                    Section("제어할 기기") {
                        ForEach(client.players) { player in
                            Button {
                                client.selectPlayer(player.pid)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(player.name)
                                        Text(player.model).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if player.pid == client.selectedPid {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                            .foregroundStyle(.primary)
                        }
                    }
                }

                Section("상태") {
                    LabeledContent("연결", value: client.status.label)
                    if let player = client.currentPlayer {
                        LabeledContent("이름", value: player.name)
                        LabeledContent("모델", value: player.model)
                        LabeledContent("IP", value: player.ip)
                        LabeledContent("펌웨어", value: player.version)
                    }
                    Button("다시 연결") { client.connect(force: true) }
                        .disabled(client.host.isEmpty)
                }
            }
            .navigationTitle("설정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("완료") { dismiss() }
                }
            }
            .onAppear { hostText = client.host }
        }
    }

    private func applyHost() {
        let host = hostText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !host.isEmpty else { return }
        client.setHost(host)
        client.connect(force: true)
    }
}
