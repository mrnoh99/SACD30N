import Foundation

struct HEOSPlayer: Identifiable, Hashable {
    let pid: Int
    let name: String
    let model: String
    let ip: String
    let version: String

    var id: Int { pid }

    init?(_ dict: [String: Any]) {
        guard let pid = heosInt(dict["pid"]) else { return nil }
        self.pid = pid
        self.name = dict["name"] as? String ?? "HEOS 기기"
        self.model = dict["model"] as? String ?? ""
        self.ip = dict["ip"] as? String ?? ""
        self.version = dict["version"] as? String ?? ""
    }
}

enum PlayState: String {
    case play, pause, stop, unknown
}

struct NowPlaying: Equatable {
    var song: String
    var artist: String
    var album: String
    var station: String
    var imageURL: URL?
    var sourceID: Int?

    init(_ dict: [String: Any]) {
        song = dict["song"] as? String ?? ""
        artist = dict["artist"] as? String ?? ""
        album = dict["album"] as? String ?? ""
        station = dict["station"] as? String ?? ""
        if let s = dict["image_url"] as? String, !s.isEmpty {
            imageURL = URL(string: s)
        }
        sourceID = heosInt(dict["sid"])
    }

    var isEmpty: Bool { song.isEmpty && artist.isEmpty && album.isEmpty && station.isEmpty }
}

struct HEOSInput: Identifiable, Hashable {
    let mid: String
    let name: String

    var id: String { mid }

    init(mid: String, name: String? = nil) {
        self.mid = mid
        self.name = name ?? HEOSInput.displayNames[mid] ?? mid.replacingOccurrences(of: "inputs/", with: "")
    }

    init?(_ dict: [String: Any]) {
        guard let mid = dict["mid"] as? String, mid.hasPrefix("inputs/") else { return nil }
        let name = (dict["name"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        self.init(mid: mid, name: name)
    }

    var symbolName: String {
        if mid.contains("cd") || mid.contains("disc") { return "opticaldisc" }
        if mid.contains("usb") { return "cable.connector.horizontal" }
        if mid.contains("optical") { return "light.max" }
        return "cable.connector"
    }

    static let displayNames: [String: String] = [
        "inputs/cd": "CD",
        "inputs/optical_in_1": "광 입력",
        "inputs/optical_in_2": "광 입력 2",
        "inputs/coax_in_1": "동축 입력",
        "inputs/coax_in_2": "동축 입력 2",
        "inputs/usbdac": "USB-DAC",
        "inputs/aux_in_1": "AUX",
        "inputs/analog_in_1": "아날로그 입력",
    ]

    /// 기기에서 입력 목록을 가져오지 못했을 때 쓰는 SACD 30n 후면 디지털 입력.
    static let defaults: [HEOSInput] = [
        HEOSInput(mid: "inputs/coax_in_1"),
        HEOSInput(mid: "inputs/optical_in_1"),
        HEOSInput(mid: "inputs/usbdac"),
    ]
}

struct HEOSFavorite: Identifiable, Hashable {
    /// play_preset 에 쓰는 1부터 시작하는 번호
    let index: Int
    let name: String
    let imageURL: URL?

    var id: Int { index }
}

struct HEOSQueueItem: Identifiable, Hashable {
    let qid: Int
    let song: String
    let artist: String
    let album: String
    let imageURL: URL?

    var id: Int { qid }

    init?(_ dict: [String: Any]) {
        guard let qid = heosInt(dict["qid"]) else { return nil }
        self.qid = qid
        song = dict["song"] as? String ?? ""
        artist = dict["artist"] as? String ?? ""
        album = dict["album"] as? String ?? ""
        imageURL = (dict["image_url"] as? String).flatMap { $0.isEmpty ? nil : URL(string: $0) }
    }
}
