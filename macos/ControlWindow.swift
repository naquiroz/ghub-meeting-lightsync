import AppKit
import SwiftUI

@MainActor
final class ControlState: ObservableObject {
    @Published var message = "Waiting for a meeting"
    @Published var active = false
    @Published var paused = false
    @Published var opensAtLogin = false
    @Published var hasAccessibility = false
    @Published var copied = false
    @Published var canPairBrowser = true
}

struct ControlPanel: View {
    @ObservedObject var state: ControlState
    var togglePause: () -> Void
    var toggleLogin: () -> Void
    var testProfile: () -> Void
    var enableAccessibility: () -> Void
    var copyPairingCode: () -> Void

    private let accent = Color(red: 0.04, green: 0.47, blue: 0.35)

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 13) {
                Image(systemName: "video.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(accent.gradient, in: RoundedRectangle(cornerRadius: 13))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("G HUB Meetings")
                        .font(.system(size: 22, weight: .semibold))
                    Text("Profile switching for video calls")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 12) {
                Image(systemName: state.active ? "circle.inset.filled" : "circle")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(state.active ? accent : Color.secondary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(state.message)
                        .font(.system(size: 14, weight: .semibold))
                    Text("Logitech G HUB")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 12))
            .accessibilityElement(children: .combine)

            VStack(alignment: .leading, spacing: 12) {
                Toggle("Automatic switching", isOn: Binding(
                    get: { !state.paused }, set: { _ in togglePause() }
                ))
                Toggle("Open at login", isOn: Binding(
                    get: { state.opensAtLogin }, set: { _ in toggleLogin() }
                ))
                if !state.hasAccessibility {
                    Button("Enable Zoom desktop detection", action: enableAccessibility)
                        .buttonStyle(.link)
                }
            }
            .toggleStyle(PanelToggleStyle(accent: accent))

            Divider()
            HStack(spacing: 10) {
                Button(state.copied ? "Code copied" : "Copy pairing code") {
                    copyPairingCode()
                    state.copied = true
                }
                .disabled(!state.canPairBrowser)
                .help("Paste the code into the browser extension.")
                Spacer(minLength: 0)
                Button("Test profile", action: testProfile)
                    .buttonStyle(.borderedProminent)
            }
            .controlSize(.large)
        }
        .padding(24)
        .frame(width: 410)
        .background(Color(nsColor: .windowBackgroundColor))
        .tint(accent)
    }
}

private struct PanelToggleStyle: ToggleStyle {
    let accent: Color

    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack {
                configuration.label
                Spacer()
                Capsule()
                    .fill(configuration.isOn ? accent : Color.secondary.opacity(0.25))
                    .frame(width: 32, height: 18)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle()
                            .fill(.white)
                            .frame(width: 14, height: 14)
                            .padding(2)
                    }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
                .toggleStyle(.switch)
        }
    }
}
