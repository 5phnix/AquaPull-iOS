import Foundation
import Network

/// Lightweight local HTTP file server using Apple's `Network` framework (`NWListener`)
/// so files in `Documents` can be downloaded from any PC/Mac browser on the same Wi-Fi.
@MainActor
final class WiFiTransferServer: ObservableObject {
    @Published var isRunning = false
    @Published var port: UInt16 = 8080

    private var listener: NWListener?

    func toggle() {
        if isRunning { stop() } else { start() }
    }

    func start() {
        guard listener == nil else { return }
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
                if let fileData = try? Data(contentsOf: fileURL) {
                    let header = "HTTP/1.1 200 OK\r\nContent-Length: \(fileData.count)\r\nContent-Disposition: attachment; filename=\"\(fileName)\"\r\nConnection: close\r\n\r\n"
                    var payload = Data(header.utf8)
                    payload.append(fileData)
                    connection.send(content: payload, completion: .contentProcessed { _ in connection.cancel() })
                } else {
                    let notFound = "HTTP/1.1 404 Not Found\r\nConnection: close\r\n\r\n"
                    connection.send(content: notFound.data(using: .utf8), completion: .contentProcessed { _ in connection.cancel() })
                }
            }
        }
    }
}
