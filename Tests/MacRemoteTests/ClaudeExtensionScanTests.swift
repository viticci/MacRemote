import Foundation
import Testing
@testable import MacRemote

@Suite("Claude Desktop extensions that start a command")
struct ClaudeExtensionScanTests {
    @Test("A binary extension is a command in its own folder, and scanning it starts nothing")
    func binaryExtension() async throws {
        let home = try ExtensionHome()
        defer { home.remove() }
        let folder = try home.install("com.example.moneypenny", mcpConfig: """
        {"command": "${__dirname}/moneypenny", "args": ["--db", "${HOME}/Library/x", "${DOCUMENTS}${/}y"],
         "env": {"PLAIN": "s3cret", "DATA": "${__dirname}/data"}}
        """)
        let ran = home.url.appendingPathComponent("ran")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("data"), withIntermediateDirectories: true)
        try home.executable(folder.appendingPathComponent("moneypenny"), script: "touch '\(ran.path)'")

        let candidate = try #require(await home.scan().first)
        #expect(candidate.id == "claude_extension.moneypenny")
        #expect(candidate.displayName == "Moneypenny")
        #expect(candidate.bridgeable)
        #expect(candidate.transport == .stdio)
        #expect(candidate.command.map(resolved) == resolved(folder.appendingPathComponent("moneypenny").path))
        #expect(candidate.args == ["--db", home.url.path + "/Library/x", home.url.path + "/Documents/y"])
        #expect(!FileManager.default.fileExists(atPath: ran.path))

        // A plain value is read from the manifest when the server starts, so a
        // secret never reaches tools.json; a placeholder is filled in now.
        let plain = try #require(candidate.environment.first { $0.name == "PLAIN" })
        #expect(plain.value == nil)
        #expect(plain.valueSource?.keyPath == ["server", "mcp_config", "env", "PLAIN"])
        let data = try #require(candidate.environment.first { $0.name == "DATA" })
        #expect(data.value.map(resolved) == resolved(folder.appendingPathComponent("data").path))
    }

    @Test("The Mac's own command and environment replace the common ones, and a bare path is inside the extension")
    func platformOverrides() async throws {
        let home = try ExtensionHome()
        defer { home.remove() }
        let folder = try home.install("a", mcpConfig: """
        {"command": "server/other", "args": ["--common"], "env": {"A": "1", "B": "1"},
         "platform_overrides": {"darwin": {"command": "server/mac", "args": [], "env": {"B": "2"}},
                                "win32": {"command": "server/win.exe"}}}
        """)
        try home.executable(folder.appendingPathComponent("server/mac"), script: "exit 0")

        let candidate = try #require(await home.scan().first)
        #expect(candidate.bridgeable)
        #expect(candidate.command.map(resolved) == resolved(folder.appendingPathComponent("server/mac").path))
        #expect(candidate.args.isEmpty)
        #expect(candidate.environment.map(\.name) == ["A", "B"])
        #expect(candidate.environment.last?.valueSource?.keyPath
            == ["server", "mcp_config", "platform_overrides", "darwin", "env", "B"])
    }

    @Test("An extension MacRemote can't start is listed with the reason", arguments: [
        (#"{"command": "/usr/bin/true", "args": ["${user_config.folder}"]}"#, "settings you make in Claude Desktop"),
        (#"{"command": "/usr/bin/true", "env": {"KEY": "${user_config.api_key}"}}"#, "settings you make in Claude Desktop"),
        (#"{"command": "/usr/bin/true", "args": ["${arch}"]}"#, "uses arch"),
        (#"{"command": "${__dirname}/missing"}"#, "Executable not found"),
        (#"{"args": ["x"]}"#, "doesn't say which command"),
    ])
    func blockedExtensions(mcpConfig: String, reason: String) async throws {
        let home = try ExtensionHome()
        defer { home.remove() }
        try home.install("a", mcpConfig: mcpConfig)
        let candidate = try #require(await home.scan().first)
        #expect(!candidate.bridgeable)
        #expect(candidate.reason?.contains(reason) == true, "\(candidate.reason ?? "no reason")")
    }

    @Test("An extension turned off in Claude Desktop is listed but can't be imported")
    func disabledExtension() async throws {
        let home = try ExtensionHome()
        defer { home.remove() }
        try home.install("ant.dir.example", mcpConfig: #"{"command": "/usr/bin/true"}"#)
        #expect(await home.scan().first?.bridgeable == true)
        try home.write(#"{"isEnabled": false}"#, to: "Claude Extensions Settings/ant.dir.example.json")
        #expect(await home.scan().first?.reason == "Turned off in Claude Desktop.")
    }

    @Test("Only the manifest at the top of an extension is a server")
    func nestedManifests() async throws {
        let home = try ExtensionHome()
        defer { home.remove() }
        try home.install("a", mcpConfig: #"{"command": "/usr/bin/true"}"#)
        try home.write(
            #"{"name": "nested", "server": {"mcp_config": {"command": "/usr/bin/false"}}}"#,
            to: "Claude Extensions/a/node_modules/nested/manifest.json"
        )
        #expect(await home.scan().map(\.command) == ["/usr/bin/true"])
    }
}

private func resolved(_ path: String) -> String {
    URL(fileURLWithPath: path).resolvingSymlinksInPath().path
}

/// A home folder with Claude Desktop's extension folders in it.
private struct ExtensionHome {
    let url: URL

    init() throws {
        url = TestFolder.run.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    func remove() { try? FileManager.default.removeItem(at: url) }

    func scan() async -> [LocalMCPServerCandidate] {
        await LocalMCPScanner(homeDirectory: url, executablePath: { _ in nil })
            .scan(includeRemote: false, probe: false, includeRuntimeSources: false)
            .filter { $0.source == "claude_extension" }
    }

    @discardableResult
    func install(_ id: String, mcpConfig: String) throws -> URL {
        try write(
            #"{"name": "moneypenny", "display_name": "Moneypenny", "server": {"type": "binary", "mcp_config": \#(mcpConfig)}}"#,
            to: "Claude Extensions/\(id)/manifest.json"
        ).deletingLastPathComponent()
    }

    @discardableResult
    func write(_ text: String, to path: String) throws -> URL {
        let file = url.appendingPathComponent("Library/Application Support/Claude").appendingPathComponent(path)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file)
        return file
    }

    func executable(_ file: URL, script: String) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("#!/bin/sh\n\(script)\n".utf8).write(to: file)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
    }
}
