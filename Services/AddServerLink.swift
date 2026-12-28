import Foundation

/// A link another app or a website offers so its MCP server can be added to
/// MacRemote (SPEC D112):
///
///     macremote://add-mcp-server?name=Moneypenny&config=<base64 of the JSON>
///
/// The JSON is `{"command": "…", "args": […], "env": {…}}` or `{"url": "…"}`,
/// the shape Claude Desktop and Cursor use (docs/ADD_SERVER_LINK.md).
///
/// Anyone can make such a link, so all of it is untrusted. It only fills in the
/// Add MCP Server sheet: nothing is saved or started until the owner chooses
/// Add Server there, and the tools start Not Shared. What the sheet can't show
/// exactly as it is, such as an invisible character, refuses the whole link.
struct AddServerLink: Equatable, Identifiable {
    static let scheme = "macremote"
    static let action = "add-mcp-server"
    /// Long enough for a real command, short enough to read before adding it.
    static let maximumLength = 8_192

    enum Server: Equatable {
        /// The command and the environment as the sheet's two fields take them.
        case command(String, environment: String)
        case address(String)
    }

    enum Problem: Error, Equatable, LocalizedError {
        case unknownLink
        case tooLong
        case nameMissing
        case unreadable
        case hiddenCharacters
        case unsupportedSetting(String)

        var errorDescription: String? {
            switch self {
            case .unknownLink:
                "MacRemote doesn't know this kind of link. A newer version may."
            case .tooLong:
                "The link is too long."
            case .nameMissing:
                "The link doesn't name the server."
            case .unreadable:
                "The link doesn't describe an MCP server in a way MacRemote can read."
            case .hiddenCharacters:
                "The link has invisible characters or line breaks in it, so MacRemote can't show you exactly what it would add."
            case .unsupportedSetting(let name):
                "The link has a setting MacRemote doesn't take from a link: \(name)."
            }
        }
    }

    let id = UUID()
    let name: String
    let server: Server

    init(url: URL) throws {
        guard url.absoluteString.utf8.count <= Self.maximumLength else { throw Problem.tooLong }
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.scheme?.lowercased() == Self.scheme,
              components.host?.lowercased() == Self.action,
              components.path.isEmpty || components.path == "/" else {
            throw Problem.unknownLink
        }
        func value(_ name: String) -> String? {
            let values = (components.queryItems ?? []).filter { $0.name == name }
            return values.count == 1 ? values[0].value : nil
        }

        guard let name = value("name")?.trimmingCharacters(in: .whitespaces), !name.isEmpty else {
            throw Problem.nameMissing
        }
        guard let data = value("config").flatMap(Self.decodedBase64),
              let config = try? JSONSerialization.checkedObject(with: data) as? [String: Any] else {
            throw Problem.unreadable
        }
        let known: Set<String> = ["type", "command", "args", "env", "url"]
        if let other = config.keys.sorted().first(where: { !known.contains($0) }) {
            throw Problem.unsupportedSetting(Self.visible(other))
        }

        switch (config["command"], config["url"]) {
        case (let command as String, nil) where !command.isEmpty:
            guard let args = (config["args"] ?? []) as? [String],
                  let environment = (config["env"] ?? [:]) as? [String: String] else {
                throw Problem.unreadable
            }
            let items = [command] + args
            let line = AddedMCPServers.commandLine(from: items)
            let environmentText = environment.sorted { $0.key < $1.key }
                .map { "\($0.key)=\($0.value)" }
                .joined(separator: "\n")
            try Self.requireVisible([name] + items + environment.keys + environment.values)
            // What the sheet reads back from its fields is what the link says.
            guard (try? AddedMCPServers.environment(from: environmentText)) == environment else {
                throw Problem.unreadable
            }
            server = .command(line, environment: environmentText)
        case (nil, let address as String) where config["args"] == nil && config["env"] == nil:
            try Self.requireVisible([name, address])
            server = .address(address)
        default:
            throw Problem.unreadable
        }
        self.name = name
    }

    /// Standard or URL-safe Base64, with or without its padding. A `+` that a
    /// web page left as it is may arrive as a space.
    private static func decodedBase64(_ text: String) -> Data? {
        var base64 = text
            .replacingOccurrences(of: " ", with: "+")
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while base64.count % 4 != 0 { base64.append("=") }
        return Data(base64Encoded: base64)
    }

    private static func requireVisible(_ values: [String]) throws {
        guard values.allSatisfy({ visible($0) == $0 }) else { throw Problem.hiddenCharacters }
    }

    /// The approval card's own rule for what counts as hidden.
    private static func visible(_ text: String) -> String {
        ToolCallApprovalArgument(name: text, value: .string("")).displayName
    }
}
