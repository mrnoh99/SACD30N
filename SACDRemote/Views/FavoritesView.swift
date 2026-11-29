import SwiftUI

/// HEOS 앱에서 등록한 즐겨찾기(인터넷 라디오, 스트리밍 등)를 재생한다.
struct FavoritesView: View {
    @Environment(HEOSClient.self) private var client
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if client.favorites.isEmpty && !client.isLoadingFavorites {
                    Text("즐겨찾기가 없습니다.\nHEOS 앱에서 즐겨찾기를 추가하면 여기에 표시됩니다.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                ForEach(client.favorites) { favorite in
                    Button {
                        client.playFavorite(favorite)
                        dismiss()
                    } label: {
                        HStack(spacing: 12) {
                            AsyncImage(url: favorite.imageURL) { image in
                                image.resizable().scaledToFill()
                            } placeholder: {
                                Image(systemName: "star.fill").foregroundStyle(.secondary)
                            }
                            .frame(width: 44, height: 44)
                            .clipShape(RoundedRectangle(cornerRadius: 6))

                            Text(favorite.name)
                                .foregroundStyle(.primary)
                        }
                    }
                }
            }
            .overlay {
                if client.isLoadingFavorites { ProgressView() }
            }
            .refreshable { await client.loadFavorites() }
            .navigationTitle("즐겨찾기")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("닫기") { dismiss() }
                }
            }
            .task { await client.loadFavorites() }
        }
    }
}
