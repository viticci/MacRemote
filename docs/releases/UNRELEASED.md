# Unreleased Changes

Changes on `main` that are not in a released build yet. When a release ships,
these notes move to `docs/releases/<version>.md` and the user docs are updated
to match. See "Docs describe the latest release" in AGENTS.md.

## Changed

- **Apps stay signed in for 30 days by default** (was 24 hours). An app has to sign in again only if it goes 30 days without using MacRemote. This also applies to your Mac if you never changed **Refresh token** in **Settings › Security ▸ Token lifetime**; if you did, your choice stays. Each app gets the longer time from its next sign-in or renewal. To go back, choose **24 hours**.
