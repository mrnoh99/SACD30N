import Foundation

/// HEOS CLI 응답 한 줄(JSON)을 파싱한 결과.
///
/// 형식 예:
/// `{"heos":{"command":"player/get_volume","result":"success","message":"pid=123&level=30"}}`
struct HEOSResponse {
    let command: String
    let result: String?
    let rawMessage: String
    let message: [String: String]
    let payload: Any?

    var isSuccess: Bool { result == nil || result == "success" }
    var isEvent: Bool { command.hasPrefix("event/") }
    /// browse 계열 명령은 먼저 "command under process"를 보내고 나중에 실제 결과를 보낸다.
    var isUnderProcess: Bool { rawMessage.hasPrefix("command under process") }

    var payloadArray: [[String: Any]] { payload as? [[String: Any]] ?? [] }
    var payloadDict: [String: Any] { payload as? [String: Any] ?? [:] }

    init?(line: String) {
        guard let data = line.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let heos = object["heos"] as? [String: Any],
              let command = heos["command"] as? String
        else { return nil }

        self.command = command
        self.result = heos["result"] as? String
        let raw = heos["message"] as? String ?? ""
        self.rawMessage = raw
        self.message = HEOSResponse.parseMessage(raw)
        self.payload = object["payload"]
    }

    /// `key=value&key2=value2` 형식의 message 필드를 딕셔너리로 변환한다.
    static func parseMessage(_ raw: String) -> [String: String] {
        var dict: [String: String] = [:]
        for part in raw.split(separator: "&", omittingEmptySubsequences: true) {
            if let eq = part.firstIndex(of: "=") {
                let key = String(part[..<eq])
                let value = String(part[part.index(after: eq)...])
                dict[key] = value.removingPercentEncoding ?? value
            } else {
                dict[String(part)] = ""
            }
        }
        return dict
    }
}

enum HEOSCommand {
    /// `heos://group/command?key=value&...\r\n` 문자열을 만든다.
    static func build(_ command: String, _ params: [(String, String)]) -> String {
        var line = "heos://" + command
        if !params.isEmpty {
            line += "?" + params.map { "\($0.0)=\(encode($0.1))" }.joined(separator: "&")
        }
        return line + "\r\n"
    }

    /// HEOS CLI 규격: 값 안의 '%', '&', '=' 문자는 퍼센트 인코딩해야 한다.
    static func encode(_ value: String) -> String {
        value
            .replacingOccurrences(of: "%", with: "%25")
            .replacingOccurrences(of: "&", with: "%26")
            .replacingOccurrences(of: "=", with: "%3D")
    }
}

enum HEOSError: LocalizedError {
    case notConnected
    case timeout(String)
    case failed(command: String, message: String)
    case connectionClosed

    var errorDescription: String? {
        switch self {
        case .notConnected: return "기기에 연결되어 있지 않습니다."
        case .timeout(let command): return "응답 시간 초과: \(command)"
        case .failed(let command, let message): return "\(command) 실패: \(message)"
        case .connectionClosed: return "연결이 종료되었습니다."
        }
    }
}

/// JSON 값(NSNumber 또는 String)을 Int로 변환한다.
func heosInt(_ value: Any?) -> Int? {
    switch value {
    case let number as NSNumber: return number.intValue
    case let string as String: return Int(string)
    default: return nil
    }
}
