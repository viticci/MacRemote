# Unreleased Changes

Changes on `main` that are not in a released build yet. When a release ships,
these notes move to `docs/releases/<version>.md` and the user docs are updated
to match. See "Docs describe the latest release" in AGENTS.md.

## New

- **MacRemote runs on macOS 15 Sequoia, on Intel and Apple silicon Macs.** An older Mac kept as a server can now run it. Everything works the same; on macOS 15 the window uses standard buttons and bars where macOS 26 has Liquid Glass.

## Changed

- **Apps stay signed in for 30 days by default** (was 24 hours). An app has to sign in again only if it goes 30 days without using MacRemote. This also applies to your Mac if you never changed **Refresh token** in **Settings › Security ▸ Token lifetime**; if you did, your choice stays. Each app gets the longer time from its next sign-in or renewal. To go back, choose **24 hours**.
