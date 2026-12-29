import Foundation
import Network
import Darwin

/// Lightweight local HTTP file server using Apple's `Network` framework (`NWListener`)
/// that streams files in 1 MB chunks and auto-detects the device's `en0` Wi-Fi IPv4 address.
@MainActor
final class WiFiTransferServer: ObservableObject {
    @Published var isRunning = false
    @Published var port: UInt16 = 8080
    @Published var localIP: String = "127.0.0.1"

    private var listener: NWListener?

    var serverURL: String {
        "http://\(localIP):\(port)"
    }

    func toggle() {
        if isRunning { stop() } else { start() }
    }

    func start() {
        guard listener == nil else { return }
        localIP = Self.detectWiFiIPv4() ?? "127.0.0.1"
        do {
            let params = NWParameters.tcp
            let nwPort = NWEndpoint.Port(rawValue: port) ?? 8080
            let newListener = try NWListener(using: params, on: nwPort)
            newListener.newConnectionHandler = { [weak self] conn in
                self?.handle(connection: conn)
            }
            newListener.start(queue: .global(qos: .utility))
            self.listener = newListener
            self.isRunning = true
        } catch {
            self.isRunning = false
        }
    }

    func stop() {
        listener?.cancel()
        listener = nil
        isRunning = false
    }

    private nonisolated func handle(connection: NWConnection) {
        connection.start(queue: .global(qos: .utility))
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { data, _, _, _ in
            guard let data, let request = String(data: data, encoding: .utf8) else {
                connection.cancel()
                return
            }
            let firstLine = request.components(separatedBy: "\r\n").first ?? ""
            let path = firstLine.components(separatedBy: " ").dropFirst().first ?? "/"
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]

            if path == "/" {
                let files = (try? FileManager.default.contentsOfDirectory(atPath: docs.path)) ?? []
                let links = files.map { "<li><a href=\"/\($0.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? $0)\">\($0)</a></li>" }.joined()
                let html = "<html><body style='font-family:sans-serif;background:#020912;color:#eef8ff;padding:24px'><h2>💧 AquaPull Wi-Fi Vault</h2><ul>\(links)</ul></body></html>"
                let resp = "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nConnection: close\r\n\r\n\(html)"
                connection.send(content: resp.data(using: .utf8), completion: .contentProcessed { _ in connection.cancel() })
            } else {
                let fileName = path.trimmingCharacters(in: CharacterSet(charactersIn: "/")).removingPercentEncoding ?? ""
                let fileURL = docs.appendingPathComponent(fileName)
                guard let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path),
                      let fileSize = attrs[.size] as? Int64,
                      let handle = try? FileHandle(forReadingFrom: fileURL) else {
                    let notFound = "HTTP/1.1 404 Not Found\r\nConnection: close\r\n\r\n"
                    connection.send(content: notFound.data(using: .utf8), completion: .contentProcessed { _ in connection.cancel() })
                    return
                }
                let header = "HTTP/1.1 200 OK\r\nContent-Length: \(fileSize)\r\nContent-Disposition: attachment; filename=\"\(fileName)\"\r\nConnection: close\r\n\r\n"
                connection.send(content: header.data(using: .utf8), completion: .contentProcessed { _ in
                    Self.streamFile(handle: handle, over: connection)
                })
            }
        }
    }

    private nonisolated static func streamFile(handle: FileHandle, over connection: NWConnection) {
        let chunk = (try? handle.read(upToCount: 1_048_576)) ?? Data()
        if chunk.isEmpty {
            try? handle.close()
            connection.cancel()
            return
        }
        connection.send(content: chunk, completion: .contentProcessed { error in
            if error != nil {
                try? handle.close()
                connection.cancel()
            } else {
                streamFile(handle: handle, over: connection)
            }
        })
    }

    private static func detectWiFiIPv4() -> String? {
        var address: String?
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }

        for ptr in sequence(first: firstAddr, next: { $0.pointee.ifa_next }) {
            let interface = ptr.pointee
            let family = interface.ifa_addr.pointee.sa_family
            if family == UInt8(AF_INET), String(cString: interface.ifa_name) == "en0" {
                var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                getnameinfo(interface.ifa_addr, socklen_t(interface.ifa_addr.pointee.sa_len),
                            &hostname, socklen_t(hostname.count), nil, 0, NI_NUMERICHOST)
                address = String(cString: hostname)
                break
            }
        }
        return address
    }
}
