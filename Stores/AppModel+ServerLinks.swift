import Foundation

/// Links that offer an MCP server (SPEC D112). A link only opens the Add MCP
/// Server sheet with its fields filled in; the owner decides there.
extension AppModel {
    /// Opens a `macremote://` link. While one link's sheet is open, another
    /// link is ignored: a website must not be able to change what the owner is
    /// about to add under their pointer.
    func openLink(_ url: URL) {
        guard addServerLink == nil else {
            appendLog(level: .info, "Ignored a link: the Add MCP Server sheet is already open for another one.")
            return
        }
        openMainWindow()
        do {
            addServerLink = try AddServerLink(url: url)
            selection = .tools
        } catch {
            linkProblem = error.localizedDescription
        }
    }

    /// Whether the owner added this server from a link, so a first import of
    /// it starts every tool Not Shared.
    func isAddedFromLink(_ candidate: LocalMCPServerCandidate) -> Bool {
        guard candidate.isInAddedServerList else { return false }
        return addedMCPServerList.isAddedFromLink(names: addedRows(of: candidate).map(\.displayName))
    }
}
