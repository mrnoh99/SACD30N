import SwiftUI

/// HEOS 재생 대기열. 곡을 누르면 그 곡부터 재생한다.
struct QueueView: View {
    @Environment(HEOSClient.self) private var client
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if client.queue.isEmpty && !client.isLoadingQueue {
                    Text("대기열이 비어 있습니다.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                ForEach(client.queue) { item in
                    Button {
                        client.playQueueItem(item)
                        dismiss()
                    } label: {
                        HStack(spacing: 12) {
                            AsyncImage(url: item.imageURL) { image in
                                image.resizable().scaledToFill()
                            } placeholder: {
                                Image(systemName: "music.note").foregroundStyle(.secondary)
                            }
                            .frame(width: 44, height: 44)
                            .clipShape(RoundedRectangle(cornerRadius: 6))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.song.isEmpty ? "—" : item.song)
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Text([item.artist, item.album].filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
            }
            .overlay {
                if client.isLoadingQueue { ProgressView() }
            }
            .refreshable { await client.loadQueue() }
            .navigationTitle("대기열")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("닫기") { dismiss() }
                }
            }
            .task { await client.loadQueue() }
        }
    }
}
