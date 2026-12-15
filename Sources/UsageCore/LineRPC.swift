import Foundation

/// Newline-delimited requests to a CLI's own stdio protocol. No network or TUI.
final class LineRPC {
    private let pty: PTY
    private var buffer = Data()
    private var nextID = 1

    init(_ pty: PTY) throws {
        self.pty = pty
        try pty.configureLineProtocol()
    }

    func perform(_ action: TerminalAction) throws -> Any? {
        guard let value = action.value else { throw UsageError.invalidStep }
        switch action.op {
        case .fail:
            switch value {
            case "signIn": throw UsageError.signIn
            case "unsupported": throw UsageError.unsupported
            case "noCredit": throw UsageError.noCredit
            case "nothingToReset": throw UsageError.nothingToReset
            default: throw UsageError.unconfirmed
            }
        case .notify, .request: break
        default: throw UsageError.invalidStep
        }
        let id = String(nextID)
        var message: [String: Any] = ["method": value]
        if action.op == .request { message["id"] = id; nextID += 1 }
        if let params = action.params {
            guard params.utf8.count <= 4096,
                  let object = try? JSONSerialization.jsonObject(with: Data(params.utf8)) as? [String: Any]
            else { throw UsageError.invalidStep }
            message["params"] = object
        }
        var bytes = try JSONSerialization.data(withJSONObject: message, options: [.withoutEscapingSlashes, .sortedKeys])
        guard bytes.count <= 4096 else { throw UsageError.invalidStep }
        bytes.append(10)
        try pty.write(Array(bytes)[...])
        guard action.op == .request else { return nil }
        return try response(to: id)
    }

    private func response(to id: String) throws -> Any {
        var start = buffer.startIndex
        while true {
            if let end = buffer[start...].firstIndex(of: 10) {
                let line = buffer[..<end]
                buffer = buffer[(end + 1)...]
                start = buffer.startIndex
                // Ignore diagnostics and asynchronous notifications, never answer server requests.
                guard let object = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
                      object["method"] == nil, object["id"] as? String == id else { continue }
                if let error = object["error"] as? [String: Any] {
                    if let issue = UsageError.blocker(error["message"] as? String ?? "") { throw issue }
                    if let code = error["code"] as? Int, [-32601, -32602].contains(code) { throw UsageError.unsupported }
                    throw UsageError("The CLI couldn’t retrieve account limits. Try again later.")
                }
                guard let result = object["result"] else { throw UsageError.unsupported }
                return result
            }
            start = buffer.endIndex
            guard let chunk = try pty.read() else { throw UsageError("The CLI closed before replying.") }
            buffer.append(contentsOf: chunk)
        }
    }
}
