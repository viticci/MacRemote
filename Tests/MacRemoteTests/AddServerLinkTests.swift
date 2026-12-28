import Foundation
import Testing
@testable import MacRemote

@Suite("Links that offer an MCP server")
struct AddServerLinkTests {
    @Test("A link fills in the exact command and environment, quoted so nothing runs together")
    func command() throws {
        let link = try link(#"{"command": "/Applications/My App.app/Contents/MacOS/mcp", "args": ["--name", "O'Hara \"x\" \\", ""], "env": {"B": "a b", "A": ""}}"#)
        #expect(link.name == "My Server")
        guard case .command(let line, let environment) = link.server else {
            Issue.record("Expected a command")
            return
        }
        #expect(try AddedMCPServers.commandItems(from: line)
            == ["/Applications/My App.app/Contents/MacOS/mcp", "--name", #"O'Hara "x" \"#, ""])
        #expect(environment == "A=\nB=a b")
    }

    @Test("An address, URL-safe Base64, and Base64 without padding are read too")
    func address() throws {
        #expect(try link(#"{"type": "http", "url": "https://mcp.example.com/mcp?x=1"}"#).server
            == .address("https://mcp.example.com/mcp?x=1"))
        let config = Data(#"{"command": "a", "args": ["???>>>"]}"#.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        let url = try #require(URL(string: "macremote://add-mcp-server?name=x&config=\(config)"))
        #expect(try AddServerLink(url: url).server == .command("a ???>>>", environment: ""))
    }

    @Test("A link the sheet can't show exactly, or that asks for more, is refused whole", arguments: [
        (#"{"command": "a", "args": ["safe\u202Etxt"]}"#, AddServerLink.Problem.hiddenCharacters),
        (#"{"command": "a", "args": ["one\ntwo"]}"#, .hiddenCharacters),
        (#"{"command": "a", "env": {"A": "1\nB=2"}}"#, .hiddenCharacters),
        (#"{"command": "a", "env": {"not a name": "1"}}"#, .unreadable),
        (#"{"command": "a", "env": {"A": "1 "}}"#, .unreadable),
        (#"{"command": "a", "url": "https://example.com"}"#, .unreadable),
        (#"{"command": "a", "args": [1]}"#, .unreadable),
        (#"{"url": "https://example.com", "headers": {"Authorization": "x"}}"#, .unsupportedSetting("headers")),
        (#"["a"]"#, .unreadable),
        ("nonsense", .unreadable),
    ])
    func refusals(config: String, problem: AddServerLink.Problem) {
        #expect(throws: problem) { try link(config) }
    }

    @Test("Another action, no name, and an oversized link are refused")
    func malformedLinks() throws {
        #expect(throws: AddServerLink.Problem.unknownLink) {
            try AddServerLink(url: #require(URL(string: "macremote://approve?name=x")))
        }
        #expect(throws: AddServerLink.Problem.nameMissing) {
            try AddServerLink(url: #require(URL(string: "macremote://add-mcp-server?config=e30=")))
        }
        #expect(throws: AddServerLink.Problem.tooLong) {
            try link(#"{"command": "\#(String(repeating: "a", count: 9_000))"}"#)
        }
    }

    @MainActor
    @Test("Opening a link saves and starts nothing, and a second link can't change the open sheet")
    func openingALink() throws {
        let home = TestFolder.run.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        let suiteName = "MacRemoteAddServerLinkTests.\(UUID().uuidString)"
        defer {
            TestDefaults.suite(suiteName)?.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: home)
        }
        let model = makeTestAppModel(
            userDefaults: try #require(TestDefaults.suite(suiteName)),
            toolStore: ToolRegistryStore(fileURL: home.appendingPathComponent("tools.json")),
            localMCPScanner: LocalMCPScanner(homeDirectory: home, executablePath: { _ in nil })
        )

        model.openLink(try url(#"{"command": "/usr/bin/true"}"#))
        let first = try #require(model.addServerLink)
        #expect(try model.addedMCPServerList.names().isEmpty)

        model.openLink(try url(#"{"command": "/usr/bin/false"}"#))
        #expect(model.addServerLink == first)

        model.addServerLink = nil
        model.openLink(try url("nonsense"))
        #expect(model.addServerLink == nil)
        #expect(model.linkProblem != nil)
    }

    private func link(_ config: String) throws -> AddServerLink {
        try AddServerLink(url: url(config))
    }

    private func url(_ config: String) throws -> URL {
        var components = URLComponents()
        components.scheme = "macremote"
        components.host = "add-mcp-server"
        components.queryItems = [
            URLQueryItem(name: "name", value: "My Server"),
            URLQueryItem(name: "config", value: Data(config.utf8).base64EncodedString()),
        ]
        return try #require(components.url)
    }
}
