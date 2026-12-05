import Foundation

/// Which scanned MCP servers already have imported tools. Built once from the
/// saved tools, so the Tools page and the sidebar badge can ask about every
/// server cheaply.
///
/// It follows the rules refresh uses (`AppModel.refreshableImportedMCPTools`).
/// A server belongs to a family through its runtime identity, through the
/// config row that declared it, or through its endpoint for a tool saved
/// before identities existed. The config row matters because signing in or
/// out, or editing the row, changes the runtime identity but not the row.
/// Matching on the identity alone listed an imported server a second time,
/// as a server not imported yet (#18).
struct ImportedMCPFamilies {
    /// Family by runtime identity, and by endpoint for legacy tools.
    private var familyByIdentity: [String: String] = [:]
    /// Family by config row, for plain servers.
    private var familyByRow: [String: String] = [:]
    /// Family by provider and config row for first-party providers. Only the
    /// same provider matches these (D86): a plain server never takes a
    /// provider's family through a shared config row, and a row repointed at
    /// another provider never hands it the old provider's family.
    private var firstPartyFamilyByRow: [String: String] = [:]

    init(tools: [ToolDefinition]) {
        for tool in tools where tool.isMCPBridge {
            let family = ToolFamily.bridgeIdentity(of: tool)
            familyByIdentity[family] = family
            let provider = tool.mcpStdioBridge.flatMap { bridge in
                bridge.discoverySource == FirstPartyMCPProviderCatalog.discoverySource ? bridge.serverName : nil
            }
            for owner in tool.mcpBridgeDiscoveryOwners {
                if let provider {
                    firstPartyFamilyByRow[Self.key(provider: provider, row: owner.ownershipKey)] = family
                } else {
                    familyByRow[owner.ownershipKey] = family
                }
            }
        }
    }

    private static func key(provider: String, row: String) -> String {
        "\(provider)\u{1f}\(row)"
    }

    /// The Tools page key of the family this server's tools were imported
    /// into, or nil when none were.
    func family(of candidate: LocalMCPServerCandidate) -> String? {
        if let family = familyByIdentity[candidate.persistedServerIdentity] {
            return family
        }
        let rows = candidate.configurationOwners
        if let family = rows.lazy.compactMap({ familyByIdentity[$0.serverIdentity] }).first {
            return family
        }
        if let endpoint = candidate.bridgeIdentity, let family = familyByIdentity[endpoint] {
            return family
        }
        if let provider = FirstPartyMCPProviderCatalog.provider(
            forCandidateSource: candidate.source,
            name: candidate.name
        ), let family = rows.lazy.compactMap({
            firstPartyFamilyByRow[Self.key(provider: provider.name, row: $0.ownershipKey)]
        }).first {
            return family
        }
        return rows.lazy.compactMap { familyByRow[$0.ownershipKey] }.first
    }
}
