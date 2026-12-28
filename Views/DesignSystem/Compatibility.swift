import SwiftUI

// macOS 15 support (SPEC D111). MacRemote is designed for macOS 26; on macOS 15
// the parts of Liquid Glass that don't exist there fall back to the closest
// standard control. Views call these helpers and never check the version
// themselves. The hero's glass stays in `Views/ConnectionHero.swift`, and
// `Tokens`, `DeferredSwitch`, and `SecretField` beside this file each hold one
// check of their own.
// On macOS 26 and later each helper is exactly the system call it names.

enum Compatibility {
    /// The Finder face, new in macOS 26. On macOS 15 an unknown symbol would
    /// draw nothing.
    static var finderSymbol: String {
        if #available(macOS 26, *) { "finder" } else { "folder" }
    }
}

extension View {
    /// `.buttonStyle(.glass)`, or a standard bordered button on macOS 15.
    func glassButtonStyle() -> some View {
        if #available(macOS 26, *) {
            return buttonStyle(.glass)
        } else {
            return buttonStyle(.bordered)
        }
    }

    /// `.buttonStyle(.glassProminent)`, or the standard prominent button on
    /// macOS 15.
    func glassProminentButtonStyle() -> some View {
        if #available(macOS 26, *) {
            return buttonStyle(.glassProminent)
        } else {
            return buttonStyle(.borderedProminent)
        }
    }

    /// The text under a form section. macOS 15 draws it at body size against
    /// the trailing edge, which is hard to read over several lines.
    @ViewBuilder func formFooterText() -> some View {
        if #available(macOS 26, *) {
            self
        } else {
            font(TypeRamp.truthNote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// The soft fade where a page scrolls under the toolbar. macOS 15 draws
    /// its own toolbar background instead.
    func softTopScrollEdge() -> some View {
        if #available(macOS 26, *) {
            return scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            return self
        }
    }

    /// The hard line where Activity scrolls under the toolbar.
    func hardTopScrollEdge() -> some View {
        if #available(macOS 26, *) {
            return scrollEdgeEffectStyle(.hard, for: .top)
        } else {
            return self
        }
    }

    /// `.backgroundExtensionEffect()`. On macOS 15 the sidebar is opaque, so
    /// there is nothing to extend under.
    func extendsUnderSidebar() -> some View {
        if #available(macOS 26, *) {
            return backgroundExtensionEffect()
        } else {
            return self
        }
    }

    /// `.safeAreaBar(edge: .bottom)`, or a plain inset with the standard bar
    /// background on macOS 15.
    func bottomBar(@ViewBuilder content: () -> some View) -> some View {
        if #available(macOS 26, *) {
            return safeAreaBar(edge: .bottom, content: content)
        } else {
            return safeAreaInset(edge: .bottom, content: content)
        }
    }
}

/// The gap between two groups of toolbar buttons. macOS 15 spaces groups
/// itself.
struct ToolbarGap: ToolbarContent {
    var isFixed = false

    var body: some ToolbarContent {
        if #available(macOS 26, *) {
            ToolbarSpacer(isFixed ? .fixed : .flexible)
        }
    }
}
