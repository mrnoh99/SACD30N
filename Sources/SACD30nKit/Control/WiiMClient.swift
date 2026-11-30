import Foundation

/// WiiM Mini 의 공식 HTTP API (`https://<IP>/httpapi.asp?command=...`).
/// 같은 Wi-Fi 에서 재생·일시정지·이전·다음·정지를 보낸다.
@MainActor
@Observable
final class WiiMClient {
    private static let hostKey = "sacd30n.wiimHost"

    private(set) var host: String = UserDefaults.standard.string(forKey: WiiMClient.hostKey) ?? ""
    /// 마지막 응답 (설정 화면 확인용)
    private(set) var lastResponse: String?

    var isConfigured: Bool { !host.isEmpty }

    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 4
        config.timeoutIntervalForResource = 6
        return URLSession(configuration: config, delegate: LocalDeviceTrust(), delegateQueue: nil)
    }()

    func setHost(_ newHost: String) {
        host = newHost.trimmingCharacters(in: .whitespacesAndNewlines)
        UserDefaults.standard.set(host, forKey: Self.hostKey)
        lastResponse = nil
    }

    /// 명령을 보내고, 실패하면 오류 문장을 돌려준다.
    @discardableResult
    func send(_ command: String) async -> String? {
        guard isConfigured else { return "설정에서 WiiM Mini IP를 입력하세요." }
        var lastError = "WiiM Mini에 연결하지 못했습니다."
        // WiiM 은 자체 서명 인증서의 https 를 쓴다. 옛 펌웨어를 위해 http 도 시도한다.
        for scheme in ["https", "http"] {
            guard let url = URL(string: "\(scheme)://\(host)/httpapi.asp?command=\(command)") else { continue }
            do {
                let (data, response) = try await session.data(from: url)
                if let http = response as? HTTPURLResponse, http.statusCode == 200 {
                    lastResponse = String(decoding: data.prefix(300), as: UTF8.self)
                    return nil
                }
                lastError = "WiiM Mini 응답 오류"
            } catch {
                lastError = "WiiM Mini 연결 실패: \(error.localizedDescription)"
            }
        }
        lastResponse = lastError
        return lastError
    }
}

/// 같은 네트워크의 기기(IP 주소)가 쓰는 자체 서명 인증서를 받아들인다.
private final class LocalDeviceTrust: NSObject, URLSessionDelegate, @unchecked Sendable {
    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge)
        async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           let trust = challenge.protectionSpace.serverTrust {
            return (.useCredential, URLCredential(trust: trust))
        }
        return (.performDefaultHandling, nil)
    }
}
