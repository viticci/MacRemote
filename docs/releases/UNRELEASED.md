# Unreleased Changes

Changes on `main` that are not in a released build yet. When a release ships,
these notes move to `docs/releases/<version>.md` and the user docs are updated
to match. See "Docs describe the latest release" in AGENTS.md.

## Fixed

- **Xcode's MCP server couldn't be added.** Import stopped with "missing resultType". MacRemote now connects to Xcode, and to other servers that answer a question they don't know the same way.
- **The Tools page slowed to a crawl with many tools selected.** Every selected row rebuilt the whole page to draw its right-click menu.
