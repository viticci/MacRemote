import Foundation

/// One Claude Desktop extension (an unpacked `.mcpb`) as MacRemote may start
/// it: what its `manifest.json` says to run, with Claude's own path
/// placeholders filled in (SPEC D112). Reading one runs nothing.
struct ClaudeExtension {
    /// Where the scanner looks: `<root>/<extension id>/manifest.json`.
    static func root(homeDirectory: URL) -> URL {
        homeDirectory.appendingPathComponent("Library/Application Support/Claude/Claude Extensions", isDirectory: true)
    }

    let command: String?
    let args: [String]
    let environment: [MCPStdioEnvironmentVariable]
    /// Why MacRemote can't start it, or nil.
    let blockedReason: String?

    /// Reads the `server` of the manifest at `manifestURL`. `isDisabled` is
    /// the owner's switch in Claude Desktop.
    init(server: [String: Any], manifestURL: URL, homeDirectory: URL, isDisabled: Bool) {
        let folder = manifestURL.deletingLastPathComponent()
        let config = server["mcp_config"] as? [String: Any] ?? [:]
        // Claude replaces the command and arguments with the platform's own
        // and lays its environment over the common one.
        let override = (config["platform_overrides"] as? [String: Any])?["darwin"] as? [String: Any] ?? [:]
        func text(_ value: Any?) -> String? {
            (value as? String).flatMap { $0.isEmpty ? nil : $0 }
        }

        var unknown: String?
        func filled(_ template: String) -> String {
            let (value, missing) = Self.filling(template, folder: folder, homeDirectory: homeDirectory)
            unknown = unknown ?? missing
            return value
        }

        let commandTemplate = text(override["command"]) ?? text(config["command"])
        // A path without a placeholder is inside the extension's folder.
        command = commandTemplate.map(filled).map { command in
            command.contains("/") && !command.hasPrefix("/") ? folder.appendingPathComponent(command).path : command
        }
        args = ((override["args"] ?? config["args"]) as? [Any] ?? []).map { filled(String(describing: $0)) }

        var variables = [String: MCPStdioEnvironmentVariable]()
        let manifestPath = ["server", "mcp_config"]
        for (values, keyPath) in [
            (config["env"], manifestPath + ["env"]),
            (override["env"], manifestPath + ["platform_overrides", "darwin", "env"]),
        ] {
            for (name, rawValue) in values as? [String: Any] ?? [:] {
                guard let template = rawValue as? String else { continue }
                // A plain value stays in the manifest, which may hold a
                // secret; one with a placeholder has to be filled in here.
                variables[name] = template.isEmpty || template.contains("${")
                    ? MCPStdioEnvironmentVariable(name: name, value: filled(template))
                    : MCPStdioEnvironmentVariable(name: name, valueSource: MCPBridgeHeaderValueSource(
                        kind: .jsonFile,
                        filePath: manifestURL.path,
                        keyPath: keyPath + [name]
                    ))
            }
        }
        environment = variables.values.sorted { $0.name < $1.name }

        blockedReason = if isDisabled {
            "Turned off in Claude Desktop."
        } else if commandTemplate == nil {
            "This extension doesn't say which command starts it."
        } else if let unknown {
            unknown.hasPrefix("user_config.")
                ? "This extension needs settings you make in Claude Desktop, and MacRemote can't read them. If its instructions give a command, use Add MCP Server… instead."
                : "This extension uses \(unknown), which only Claude Desktop can fill in."
        } else {
            nil
        }
    }

    /// Whether the owner turned the extension off in Claude Desktop, which
    /// keeps the switch in a file named after the extension's folder.
    static func isDisabled(manifestURL: URL, homeDirectory: URL) -> Bool {
        let id = manifestURL.deletingLastPathComponent().lastPathComponent
        let settings = root(homeDirectory: homeDirectory)
            .deletingLastPathComponent()
            .appendingPathComponent("Claude Extensions Settings/\(id).json")
        guard let data = try? Data(contentsOf: settings),
              let object = try? JSONSerialization.checkedObject(with: data) as? [String: Any] else {
            return false
        }
        return object["isEnabled"] as? Bool == false
    }

    /// Fills in the placeholders whose value is the same for every app on this
    /// Mac. `missing` names the first one left, such as `user_config.api_key`.
    private static func filling(
        _ template: String,
        folder: URL,
        homeDirectory: URL
    ) -> (value: String, missing: String?) {
        var value = ""
        var missing: String?
        var rest = Substring(template)
        while let start = rest.range(of: "${") {
            value += rest[..<start.lowerBound]
            guard let end = rest[start.upperBound...].firstIndex(of: "}") else {
                rest = rest[start.lowerBound...]
                break
            }
            let name = String(rest[start.upperBound..<end])
            switch name {
            case "__dirname": value += folder.path
            case "/", "pathSeparator": value += "/"
            case "HOME": value += homeDirectory.path
            case "DESKTOP": value += homeDirectory.appendingPathComponent("Desktop").path
            case "DOCUMENTS": value += homeDirectory.appendingPathComponent("Documents").path
            case "DOWNLOADS": value += homeDirectory.appendingPathComponent("Downloads").path
            default: missing = missing ?? name
            }
            rest = rest[rest.index(after: end)...]
        }
        return (value + rest, missing)
    }
}
