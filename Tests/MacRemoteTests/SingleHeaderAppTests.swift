import Foundation
import Testing
@testable import MacRemote

/// SPEC D113: whatever sends the Single Header token is one app in Apps, set
/// up like any other, from before its first request.
@MainActor
@Suite("The Single Header app in Apps")
struct SingleHeaderAppTests {
    private static let issuer = "https://macremote.example"
    private static let resource = "https://macremote.example/mcp"
    private static let id = OAuthCoordinator.staticHeaderClientID
    private static let toolID = "filesystem_write_file"

    @Test("It is listed only while Single Header is the sign-in method, and can be given Always Allow before it connects")
    func setUpBeforeConnecting() throws {
        let context = try Context()
        defer { context.cleanUp() }
        let model = context.makeModel()
        model.generateConnectorHeaderTokenIfNeeded()
        #expect(model.connectedClients.isEmpty)

        model.setConnectorAuthMode(.singleHeaderToken)
        let app = try #require(model.connectedClients.first)
        #expect(model.connectedClients.count == 1)
        #expect(app.id == Self.id)
        #expect(app.authenticationMethod == .headerToken)
        #expect(app.sessionState == .awaitingSignIn)
        #expect(!app.hasConnected)

        model.setNickname("Hermes", for: app)
        model.setToolAlwaysAllowed(true, toolID: Self.toolID, clientID: app.id)
        #expect(model.alwaysAllowedToolIDs(for: app.id) == [Self.toolID])
        #expect(model.connectedClients.first?.displayName == "Hermes")
    }

    @Test("Its first request marks it connected, and a relaunch remembers")
    func firstRequest() async throws {
        let context = try Context()
        defer { context.cleanUp() }
        let model = context.makeModel()
        model.setConnectorAuthMode(.singleHeaderToken)
        #expect(try send(tokenOf: model, to: model))
        #expect(await eventually { model.connectedClients.first?.hasConnected == true })

        let relaunched = context.makeModel()
        #expect(relaunched.connectedClients.first?.sessionState == .active)

        // A new token is one nothing has sent yet; the owner's choices stay.
        relaunched.setToolAlwaysAllowed(true, toolID: Self.toolID, clientID: Self.id)
        relaunched.rotateConnectorHeaderToken()
        #expect(relaunched.connectedClients.first?.hasConnected == false)
        #expect(relaunched.alwaysAllowedToolIDs(for: Self.id) == [Self.toolID])
    }

    @Test("Sign Out replaces the token and forgets every choice", arguments: [false, true])
    func signOut(everyApp: Bool) throws {
        let context = try Context()
        defer { context.cleanUp() }
        let model = context.makeModel()
        model.setConnectorAuthMode(.singleHeaderToken)
        let old = try #require(model.connectorHeaderToken?.clientSecret)
        #expect(accepts(old, model))
        model.setNickname("Hermes", for: try #require(model.connectedClients.first))
        model.setToolAlwaysAllowed(true, toolID: Self.toolID, clientID: Self.id)

        let result = try everyApp ? model.signOutAllApps().get() : model.signOutApp(id: Self.id).get()

        #expect(result.accessTokens == 1)
        #expect(result.alwaysAllowRules == 1)
        #expect(!accepts(old, model))
        let new = try #require(model.connectorHeaderToken?.clientSecret)
        #expect(new != old)
        let app = try #require(model.connectedClients.first)
        #expect(!app.hasConnected)
        #expect(app.displayName == OAuthCoordinator.staticHeaderClientName)
        #expect(model.alwaysAllowedToolIDs(for: Self.id).isEmpty)
        #expect(accepts(new, model))
    }

    enum SignOutPath: CaseIterable { case oneApp, everyApp, newAddress }

    @Test("When the Keychain won't save a new token, nothing is signed out or forgotten", arguments: SignOutPath.allCases)
    func signOutWithoutKeychain(path: SignOutPath) throws {
        let context = try Context()
        defer { context.cleanUp() }
        let model = context.makeModel()
        model.setConnectorAuthMode(.singleHeaderToken)
        let old = try #require(model.connectorHeaderToken?.clientSecret)
        let address = model.instanceID
        model.setNickname("Hermes", for: try #require(model.connectedClients.first))
        model.setToolAlwaysAllowed(true, toolID: Self.toolID, clientID: Self.id)

        context.keychain.refusesWrites = true
        switch path {
        case .oneApp: #expect(model.signOutApp(id: Self.id) == .failure(.tokenNotReplaced))
        case .everyApp: #expect(model.signOutAllApps() == .failure(.tokenNotReplaced))
        case .newAddress:
            model.rotateInstanceID()
            #expect(model.instanceID == address)
            #expect(model.instanceRotationProblem != nil)
        }
        #expect(accepts(old, model))
        #expect(model.connectedClients.first?.displayName == "Hermes")
        #expect(model.alwaysAllowedToolIDs(for: Self.id) == [Self.toolID])

        guard path == .newAddress else { return }
        context.keychain.refusesWrites = false
        model.rotateInstanceID()
        #expect(model.instanceID != address)
        #expect(!accepts(old, model))
        #expect(model.instanceRotationProblem == nil)
    }

    @Test("Deleting the token or leaving the method takes the app and its Always Allow with it", arguments: [false, true])
    func leaving(byDeleting: Bool) throws {
        let context = try Context()
        defer { context.cleanUp() }
        let model = context.makeModel()
        model.setConnectorAuthMode(.singleHeaderToken)
        // Nothing connected and nothing chosen: no question to ask.
        #expect(model.connectedAppsSignedOut(bySwitchingTo: .macRemoteOAuthOnly) == 0)
        model.setToolAlwaysAllowed(true, toolID: Self.toolID, clientID: Self.id)
        #expect(model.connectedAppsSignedOut(bySwitchingTo: .macRemoteOAuthOnly) == 1)

        if byDeleting {
            model.deleteConnectorHeaderToken()
            #expect(model.connectedClients.isEmpty)
            model.generateConnectorHeaderTokenIfNeeded()
        } else {
            let summary = model.setConnectorAuthMode(.macRemoteOAuthOnly)
            #expect(summary?.contains("1 Always Allow rule") == true)
            #expect(model.connectedClients.isEmpty)
            model.setConnectorAuthMode(.singleHeaderToken)
        }
        #expect(model.connectedClients.count == 1)
        #expect(model.alwaysAllowedToolIDs(for: Self.id).isEmpty)
    }

    @Test("Use of the token is reported at once, then at most once a minute")
    func useReports() throws {
        let uses = Uses()
        let coordinator = OAuthCoordinator(staticHeaderUseHandler: { uses.add($0) })
        coordinator.updateStaticHeaderToken("t")
        let start = Date()
        for offset in [0.0, 1, 59, 60, 61] {
            #expect(coordinator.validateAccessToken(
                "t", issuer: Self.issuer, resource: Self.resource, now: start.addingTimeInterval(offset)
            ))
        }
        #expect(uses.dates == [start, start.addingTimeInterval(60)])
        #expect(!coordinator.validateAccessToken("other", issuer: Self.issuer, resource: Self.resource))
    }

    private func accepts(_ token: String, _ model: AppModel) -> Bool {
        model.acceptsConnectorHeaderToken(token, issuer: Self.issuer, resource: Self.resource)
    }

    private func send(tokenOf model: AppModel, to other: AppModel) throws -> Bool {
        accepts(try #require(model.connectorHeaderToken?.clientSecret), other)
    }

    private func eventually(_ condition: () -> Bool) async -> Bool {
        for _ in 0..<500 {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return condition()
    }

    private final class Uses: @unchecked Sendable {
        private let lock = NSLock()
        private var stored: [Date] = []
        func add(_ date: Date) { lock.withLock { stored.append(date) } }
        var dates: [Date] { lock.withLock { stored } }
    }

    private struct Context {
        let suiteName = "MacRemoteSingleHeaderAppTests.\(UUID().uuidString)"
        let defaults: UserDefaults
        let folder: URL
        let tokens: OAuthClientCredentialStore
        let keychain = InMemoryKeychainSecretStore()

        init() throws {
            defaults = try #require(TestDefaults.suite(suiteName))
            folder = FileManager.default.temporaryDirectory.appendingPathComponent(suiteName, isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            tokens = OAuthClientCredentialStore(
                userDefaults: defaults,
                service: "com.macstories.MacRemote.tests.connectorHeaderToken",
                keychain: keychain
            )
        }

        @MainActor func makeModel() -> AppModel {
            makeTestAppModel(
                userDefaults: defaults,
                toolStore: ToolRegistryStore(fileURL: folder.appendingPathComponent("tools.json")),
                connectorHeaderTokenStore: tokens
            )
        }

        func cleanUp() {
            TestDefaults.suite(suiteName)?.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: folder)
        }
    }
}
