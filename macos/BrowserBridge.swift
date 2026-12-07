import Foundation
import Network

let browserPort: UInt16 = 43187

@MainActor
final class BrowserBridge {
    private struct Connection {
        let socket: NWConnection
        var source: Source?
        var lastSeen = ProcessInfo.processInfo.systemUptime
    }

    private let pairingCode: String?
    private var listener: NWListener?
    private var connections: [UUID: Connection] = [:]
    private(set) var listening = false

    init(pairingCode: String?) {
        self.pairingCode = pairingCode
    }

    func start() {
        guard listener == nil, let pairingCode else { return }
        let browserProtocol = "ghub-meetings-\(pairingCode)"
        let webSocket = NWProtocolWebSocket.Options()
        webSocket.maximumMessageSize = 48
        webSocket.autoReplyPing = true
        webSocket.setClientRequestHandler(.main) { protocols, headers in
            let origins = headers.filter { $0.name.caseInsensitiveCompare("Origin") == .orderedSame }
            let extensionOrigin = origins.first?.value.range(
                of: #"^chrome-extension://[a-p]{32}$"#, options: .regularExpression
            ) != nil
            let accept = origins.count == 1 && extensionOrigin && protocols.contains(browserProtocol)
            return .init(status: accept ? .accept : .reject,
                         subprotocol: accept ? browserProtocol : nil, additionalHeaders: nil)
        }

        let parameters = NWParameters.tcp
        parameters.defaultProtocolStack.applicationProtocols.insert(webSocket, at: 0)
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: browserPort)!)
        guard let server = try? NWListener(using: parameters) else { return }
        listener = server
        server.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                guard let self else { return }
                switch state {
                case .ready:
                    self.listening = true
                case .failed, .cancelled:
                    self.listening = false
                    self.listener = nil
                default: break
                }
            }
        }
        server.newConnectionHandler = { [weak self] socket in
            MainActor.assumeIsolated {
                guard let self else { socket.cancel(); return }
                self.accept(socket)
            }
        }
        server.start(queue: .main)
    }

    func sources(at time: TimeInterval) -> Set<Source> {
        for (id, connection) in connections where time - connection.lastSeen > 38 {
            close(id)
        }
        return Set(connections.values.compactMap(\.source))
    }

    private func accept(_ socket: NWConnection) {
        guard connections.count < 16 else { socket.cancel(); return }
        let id = UUID()
        connections[id] = Connection(socket: socket)
        socket.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                switch state {
                case .failed, .cancelled: self?.close(id)
                default: break
                }
            }
        }
        socket.start(queue: .main)
        receive(id, socket)
    }

    private func receive(_ id: UUID, _ socket: NWConnection) {
        socket.receiveMessage { [weak self] bytes, context, _, error in
            MainActor.assumeIsolated {
                guard let self, let connection = self.connections[id] else { return }
                let frame = context?.protocolMetadata(definition: NWProtocolWebSocket.definition)
                    as? NWProtocolWebSocket.Metadata
                guard error == nil, frame?.opcode == .text, let bytes,
                      let text = String(data: bytes, encoding: .utf8), let source = Source(rawValue: text),
                      connection.source == nil || connection.source == source else {
                    self.close(id)
                    return
                }
                self.connections[id]?.source = source
                self.connections[id]?.lastSeen = ProcessInfo.processInfo.systemUptime
                self.receive(id, socket)
            }
        }
    }

    private func close(_ id: UUID) {
        guard let socket = connections.removeValue(forKey: id)?.socket else { return }
        socket.stateUpdateHandler = nil
        socket.cancel()
    }
}
