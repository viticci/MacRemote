cask "macremote" do
  version "1.3.2"
  sha256 "e5c8ad474c47d21154e58cf37793d3fa20eb61d7a522eb5f51568d85cb3a0878"

  url "https://github.com/viticci/MacRemote/releases/download/v#{version}/MacRemote-#{version}-macos-universal2.zip"
  name "MacRemote"
  desc "Share chosen command-line tools with AI apps over MCP"
  homepage "https://github.com/viticci/MacRemote"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: :tahoe

  app "MacRemote.app"

  uninstall quit: "com.macstories.MacRemote"

  zap trash: [
    "~/Library/Application Support/MacRemote",
    "~/Library/Caches/com.macstories.MacRemote",
    "~/Library/HTTPStorages/com.macstories.MacRemote",
    "~/Library/HTTPStorages/com.macstories.MacRemote.binarycookies",
    "~/Library/Preferences/com.macstories.MacRemote.plist",
    "~/Library/Saved Application State/com.macstories.MacRemote.savedState",
  ]
end
