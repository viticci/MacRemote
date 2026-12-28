# Unreleased Changes

Changes on `main` that are not in a released build yet. When a release ships,
these notes move to `docs/releases/<version>.md` and the user docs are updated
to match. See "Docs describe the latest release" in AGENTS.md.

## New

- **MacRemote runs on macOS 15 Sequoia, on Intel and Apple silicon Macs.** An older Mac kept as a server can now run it. Everything works the same; on macOS 15 the window uses standard buttons and bars where macOS 26 has Liquid Glass.
- **Extensions you installed in Claude Desktop show up in Scan This Mac.** Import one and its tools work in every app you connect to MacRemote. An extension that is turned off in Claude, or needs settings you typed into Claude, is listed with the reason it can't be imported.
- **Other apps can offer their MCP server with one click.** A `macremote://` link opens **Add MCP Server…** with everything filled in. Nothing is saved or started until you choose **Add Server**, and its tools start Not Shared. If you make an app with an MCP server, see [Add an MCP Server to MacRemote with a Link](https://github.com/viticci/MacRemote/blob/main/docs/ADD_SERVER_LINK.md).
- **An app that signs in with the Single Header token now has a card in Apps.** Choose its tools and use Always Allow, as with any other app. The card is there before the app's first request, so you can set it up first. **Sign Out…** replaces the token. Every app that sends the token shares the card, because MacRemote can't tell them apart.
- **Apps can read large results without opening a link.** When a result is too big for one reply, the app can now ask MacRemote for the whole file (up to 5 MB) instead of having to download it. This helps chat apps that can't open links to your Mac.

## Changed

- **Apps stay signed in for 30 days by default** (was 24 hours). An app has to sign in again only if it goes 30 days without using MacRemote. This also applies to your Mac if you never changed **Refresh token** in **Settings › Security ▸ Token lifetime**; if you did, your choice stays. Each app gets the longer time from its next sign-in or renewal. To go back, choose **24 hours**.
