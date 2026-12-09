import AppKit
import ApplicationServices
import Darwin
import Foundation
import ServiceManagement
import SwiftUI

let appName = "G HUB Meetings"
let appID = "local.ghub-meetings"
let fileManager = FileManager.default
let home = fileManager.homeDirectoryForCurrentUser
let cache = home.appendingPathComponent("Library/Caches/\(appID)")

enum Source: String, Codable, CaseIterable {
    case meet, chat, zoom, teams

    var label: String {
        switch self {
        case .meet: return "Google Meet"
        case .chat: return "Google Chat"
        case .zoom: return "Zoom"
        case .teams: return "Microsoft Teams"
        }
    }
}

struct Problem: LocalizedError {
    let detail: String
    var errorDescription: String? { detail }
}

func makeDirectory(_ directory: URL) throws {
    try fileManager.createDirectory(at: directory, withIntermediateDirectories: true,
                                    attributes: [.posixPermissions: 0o700])
}

func axValue(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
    var result: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, attribute as CFString, &result) == .success else { return nil }
    return result
}

let zoomLabels: Set<String> = [
    "leave", "leave meeting", "leave webinar", "end", "end meeting", "end meeting for all",
    "salir", "salir de la reunión", "abandonar la reunión", "abandonar el seminario web",
    "finalizar", "finalizar la reunión", "finalizar la reunión para todos"
]
let teamsIDs: Set<String> = ["hangup-button", "call-duration-custom"]

func hasCallControls(_ process: pid_t, source: Source) -> Bool {
    let app = AXUIElementCreateApplication(process)
    AXUIElementSetMessagingTimeout(app, 0.18)
    let windows = axValue(app, kAXWindowsAttribute) as? [AXUIElement] ?? []
    if source == .zoom, windows.contains(where: {
        (axValue($0, kAXIdentifierAttribute) as? String) == "zm.meeting.window.main"
    }) {
        return true
    }
    var pending = windows.map { ($0, 0) }
    let deadline = ProcessInfo.processInfo.systemUptime + 0.45
    var index = 0
    while index < pending.count, index < 650, ProcessInfo.processInfo.systemUptime < deadline {
        let (element, level) = pending[index]
        index += 1
        if source == .teams {
            if let value = axValue(element, "AXDOMIdentifier") as? String, teamsIDs.contains(value) { return true }
        } else if let role = axValue(element, kAXRoleAttribute) as? String,
                  [kAXButtonRole, kAXMenuButtonRole].contains(role) {
            for attr in [kAXTitleAttribute, kAXDescriptionAttribute, kAXHelpAttribute] {
                guard let title = axValue(element, attr) as? String else { continue }
                let normalized = title.replacingOccurrences(of: #"\s*\([^)]*\)\s*$"#, with: "",
                                                           options: .regularExpression)
                    .trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                if zoomLabels.contains(normalized) { return true }
            }
        }
        if level < 15, let children = axValue(element, kAXChildrenAttribute) as? [AXUIElement] {
            pending.append(contentsOf: children.map { ($0, level + 1) })
        }
    }
    return false
}

func hasTeamsPowerAssertion(_ pids: [pid_t]) -> Bool {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
    process.arguments = ["-g", "assertions"]
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    guard (try? process.run()) != nil else { return false }
    let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    process.waitUntilExit()
    return output.split(separator: "\n").contains { line in
        line.contains("Microsoft Teams Call in progress") && pids.contains { line.contains("pid \($0)(") }
    }
}

func nativeSources() -> Set<Source> {
    let apps = NSWorkspace.shared.runningApplications
    let trusted = AXIsProcessTrusted()
    var active = Set<Source>()
    if trusted, apps.filter({ $0.bundleIdentifier == "us.zoom.xos" })
        .contains(where: { hasCallControls($0.processIdentifier, source: .zoom) }) {
        active.insert(.zoom)
    }
    if trusted, apps.contains(where: isInGoogleChatHuddle) {
        active.insert(.chat)
    }
    let teams = apps.filter { ["com.microsoft.teams2", "com.microsoft.teams"].contains($0.bundleIdentifier ?? "") }
    if !teams.isEmpty {
        if (trusted && teams.contains(where: { hasCallControls($0.processIdentifier, source: .teams) }))
            || hasTeamsPowerAssertion(teams.map(\.processIdentifier)) {
            active.insert(.teams)
        }
    }
    return active
}

struct ProfileID: Codable {
    let id: String
}

struct BoolValue: Codable {
    var value: Bool? = nil
}

struct Profile: Decodable {
    let id: String
    let name: String
}

struct ProfileList: Decodable {
    let profiles: [Profile]
}

struct Ack: Decodable {}

struct Request<Payload: Encodable>: Encodable {
    let msgId = UUID().uuidString
    let verb: String
    let path: String
    let origin = "frontend"
    let payload: Payload?
}

struct Reply<Payload: Decodable>: Decodable {
    struct Result: Decodable {
        let code: String
    }

    let msgId: String
    let result: Result?
    let payload: Payload?
}

final class GHub {
    private let session = URLSession(configuration: .ephemeral)
    private let socket: URLSessionWebSocketTask

    init() {
        socket = session.webSocketTask(with: URL(string: "ws://127.0.0.1:9010")!, protocols: ["json"])
        socket.maximumMessageSize = 4 * 1024 * 1024
        socket.resume()
    }

    deinit { session.invalidateAndCancel() }

    private func call<Payload: Encodable, Response: Decodable>(
        _ verb: String, _ path: String, _ payload: Payload?, expecting _: Response.Type
    ) async throws -> Response? {
        let request = Request(verb: verb, path: path, payload: payload)
        let bytes = try JSONEncoder().encode(request)
        let timeout = Task { [socket] in
            do {
                try await Task.sleep(for: .seconds(2))
                socket.cancel(with: .goingAway, reason: nil)
            } catch {}
        }
        defer { timeout.cancel() }
        try await socket.send(.string(String(decoding: bytes, as: UTF8.self)))
        while true {
            let data: Data
            switch try await socket.receive() {
            case .data(let raw): data = raw
            case .string(let string): data = Data(string.utf8)
            @unknown default: continue
            }
            guard let envelope = try? JSONDecoder().decode(Reply<Ack>.self, from: data),
                  envelope.msgId == request.msgId else { continue }
            guard envelope.result?.code == "SUCCESS" else {
                throw Problem(detail: "G HUB rechazó \(path) (\(envelope.result?.code ?? "sin respuesta")).")
            }
            return try JSONDecoder().decode(Reply<Response>.self, from: data).payload
        }
    }

    private func get<Response: Decodable>(_ path: String, _ type: Response.Type) async throws -> Response {
        guard let answer = try await call("GET", path, nil as BoolValue?, expecting: type) else {
            throw Problem(detail: "G HUB no devolvió \(path).")
        }
        return answer
    }

    func state() async throws -> ProfileState {
        let auto = try await get("/profiles/auto_switching", BoolValue.self).value ?? false
        let id = try await get("/profile/active", ProfileID.self).id
        guard !id.isEmpty else { throw Problem(detail: "G HUB does not have an active profile yet.") }
        return ProfileState(id: id, auto: auto)
    }

    func meetingsID() async throws -> String {
        let profiles = try await get("/profiles", ProfileList.self).profiles
        let candidates = profiles.filter { $0.name.caseInsensitiveCompare("Meetings") == .orderedSame }
        guard candidates.count == 1, let profile = candidates.first else {
            throw Problem(detail: "Create one G HUB profile named Meetings.")
        }
        return profile.id
    }

    func setAuto(_ enabled: Bool) async throws {
        _ = try await call("SET", "/profiles/auto_switching", BoolValue(value: enabled), expecting: Ack.self)
    }

    func setActive(_ id: String) async throws {
        _ = try await call("SET", "/profile/active", ProfileID(id: id), expecting: Ack.self)
    }
}

struct ProfileState: Codable, Equatable {
    let id: String
    let auto: Bool
}

struct RestorePoint: Codable {
    let previous: ProfileState
    let target: String
}

@MainActor
final class ProfileController {
    let journal = cache.appendingPathComponent("Restore.json")
    private(set) var engaged = false

    var needsRestore: Bool { fileManager.fileExists(atPath: journal.path) }

    func reconcile(_ inCall: Bool) async throws {
        if inCall == engaged && (engaged || !needsRestore) { return }
        let hub = GHub()
        if needsRestore {
            try await restore(using: hub)
        }
        engaged = false
        guard inCall else { return }

        let old = try await hub.state()
        let target = try await hub.meetingsID()
        if old.id == target && !old.auto {
            engaged = true
            return
        }
        try makeDirectory(cache)
        let record = RestorePoint(previous: old, target: target)
        try JSONEncoder().encode(record).write(to: journal, options: .atomic)
        do {
            if old.auto { try await hub.setAuto(false) }
            if old.id != target { try await hub.setActive(target) }
            guard try await hub.state() == ProfileState(id: target, auto: false) else {
                throw Problem(detail: "G HUB did not confirm the Meetings profile.")
            }
            engaged = true
        } catch {
            try? await restore(using: GHub())
            throw error
        }
    }

    private func restore(using hub: GHub) async throws {
        let record = try JSONDecoder().decode(RestorePoint.self, from: Data(contentsOf: journal))
        let current = try await hub.state()
        // Respect changes the user made in G HUB while the call was active.
        if !current.auto && (current.id == record.target || current.id == record.previous.id) {
            if current.id != record.previous.id {
                try await hub.setActive(record.previous.id)
            }
            if record.previous.auto {
                try await hub.setAuto(true)
            }
            let restored = try await hub.state()
            guard restored.auto == record.previous.auto,
                  restored.auto || restored.id == record.previous.id else {
                throw Problem(detail: "G HUB did not confirm the previous profile.")
            }
        }
        try fileManager.removeItem(at: journal)
    }
}

@MainActor
final class Monitor: NSObject, NSApplicationDelegate {
    private let profile = ProfileController()
    private let pairingCode = buildBridgeToken ?? (try? BrowserPairing.code(in: home.appendingPathComponent(
        "Library/Application Support/\(appID)/Pairing", isDirectory: true
    )))
    private lazy var browser = BrowserBridge(pairingCode: pairingCode)
    private let control = ControlState()
    private var window: NSWindow?
    private let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let stateItem = NSMenuItem(title: "Starting…", action: nil, keyEquivalent: "")
    private let axItem = NSMenuItem(title: "Enable Desktop Call Detection", action: #selector(enableAccessibility), keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "Open at Login", action: #selector(toggleLogin), keyEquivalent: "")
    private let pauseItem = NSMenuItem(title: "Pause", action: #selector(togglePause), keyEquivalent: "")
    private var tick: Timer?
    private var work: Task<Void, Never>?
    private var paused = false
    private var terminating = false
    private var lastCall: TimeInterval?
    private var testUntil: TimeInterval?
    private var retryAfter: TimeInterval = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        menu.addItem(stateItem)
        menu.addItem(.separator())
        for item in [
            NSMenuItem(title: "Open Control Window", action: #selector(showWindow), keyEquivalent: ""),
            NSMenuItem(title: "Browser Extension…", action: #selector(browserHelp), keyEquivalent: ""),
            axItem, loginItem, pauseItem,
            NSMenuItem(title: "Test Profile Switch", action: #selector(testProfile), keyEquivalent: "")
        ] {
            item.target = self
            menu.addItem(item)
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit G HUB Meetings", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        status.menu = menu
        browser.start()
        setIcon(active: false)
        tick = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
        update()
        if !UserDefaults.standard.bool(forKey: "HasOpenedControlWindow") {
            showWindow()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showWindow()
        return false
    }

    @objc private func showWindow() {
        if window == nil {
            let panel = ControlPanel(
                state: control,
                togglePause: { [weak self] in self?.togglePause() },
                toggleLogin: { [weak self] in self?.toggleLogin() },
                testProfile: { [weak self] in self?.testProfile() },
                enableAccessibility: { [weak self] in self?.enableAccessibility() },
                copyPairingCode: { [weak self] in
                    guard let code = self?.pairingCode else { return }
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(code, forType: .string)
                }
            )
            let newWindow = NSWindow(contentViewController: NSHostingController(rootView: panel))
            newWindow.title = appName
            newWindow.styleMask = [.titled, .closable, .miniaturizable]
            newWindow.isReleasedWhenClosed = false
            newWindow.center()
            window = newWindow
        }
        refreshControls()
        UserDefaults.standard.set(true, forKey: "HasOpenedControlWindow")
        NSApplication.shared.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    private func refreshControls() {
        let trusted = AXIsProcessTrusted()
        let loginEnabled = SMAppService.mainApp.status == .enabled
        axItem.isHidden = trusted
        loginItem.state = loginEnabled ? .on : .off
        pauseItem.title = paused ? "Resume" : "Pause"
        control.hasAccessibility = trusted
        control.canPairBrowser = pairingCode != nil
        control.opensAtLogin = loginEnabled
        control.paused = paused
    }

    private func setIcon(active: Bool) {
        status.button?.image = NSImage(systemSymbolName: active ? "video.fill" : "video",
                                       accessibilityDescription: appName)
        status.button?.toolTip = stateItem.title
        control.message = stateItem.title
        control.active = active
    }

    private func update() {
        guard work == nil, !terminating else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now >= retryAfter else { return }

        refreshControls()
        if !browser.listening { browser.start() }
        let fromBrowser = browser.sources(at: now)
        let bypass = paused
        work = Task { [weak self] in
            guard let self else { return }
            let sources: Set<Source> = bypass ? [] : await Task.detached(priority: .utility) {
                nativeSources()
            }.value.union(fromBrowser)
            defer { work = nil }
            let testing = !paused && (testUntil ?? 0) > now
            if !sources.isEmpty { lastCall = now }
            let recentCall = lastCall.map { now - $0 < 4.5 } ?? false
            let active = !paused && (testing || recentCall)
            do {
                try await profile.reconcile(active)
                if testing {
                    stateItem.title = "Testing the Meetings profile"
                } else if !sources.isEmpty && active {
                    let names = Source.allCases.filter { sources.contains($0) }.map(\.label).joined(separator: ", ")
                    stateItem.title = "Meetings active · \(names)"
                } else {
                    if !browser.listening && !active && !paused {
                        stateItem.title = "Browser bridge unavailable"
                    } else {
                        stateItem.title = paused ? "Paused" : (active ? "Restoring the previous profile…" : "Waiting for a meeting")
                    }
                }
            } catch {
                stateItem.title = (error as? Problem)?.detail ?? "Reconnecting to G HUB…"
                retryAfter = now + 5
            }
            setIcon(active: profile.engaged)
        }
    }

    @objc private func testProfile() {
        paused = false
        retryAfter = 0
        testUntil = ProcessInfo.processInfo.systemUptime + 10
        update()
    }

    @objc private func togglePause() {
        paused.toggle()
        lastCall = nil
        testUntil = nil
        retryAfter = 0
        update()
    }

    @objc private func browserHelp() {
        let alert = NSAlert()
        alert.messageText = browser.listening ? "Local connection ready" : "Conexión local no disponible"
        alert.informativeText = "If you installed the browser extension separately, copy the pairing code from the control window and paste it into the extension. The unpacked extension from the same build pairs automatically."
        alert.runModal()
    }

    @objc private func enableAccessibility() {
        let option = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([option: true] as CFDictionary)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func toggleLogin() {
        do {
            let service = SMAppService.mainApp
            switch service.status {
            case .enabled: try service.unregister()
            case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
            default: try service.register()
            }
            refreshControls()
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard !terminating else { return .terminateLater }
        terminating = true
        Task {
            await work?.value
            do {
                try await profile.reconcile(false)
                sender.reply(toApplicationShouldTerminate: true)
            } catch {
                let alert = NSAlert()
                alert.messageText = "G HUB has not restored the previous profile yet"
                alert.informativeText = "If you quit now, G HUB Meetings will try again the next time you open it."
                alert.addButton(withTitle: "Keep Trying")
                alert.addButton(withTitle: "Quit")
                let shouldExit = alert.runModal() == .alertSecondButtonReturn
                terminating = false
                sender.reply(toApplicationShouldTerminate: shouldExit)
            }
        }
        return .terminateLater
    }
}

@main
struct Launcher {
    @MainActor
    static func main() {
        if let arg = CommandLine.arguments.dropFirst().first {
            Task { @MainActor in
                do {
                    try await command(arg)
                    exit(0)
                } catch {
                    report(error)
                }
            }
            dispatchMain()
        }

        let app = NSApplication.shared
        let monitor = Monitor()
        app.setActivationPolicy(.accessory)
        app.delegate = monitor
        app.run()
    }

    static func report(_ error: Error) -> Never {
        FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
        exit(1)
    }

    @MainActor
    static func command(_ arg: String) async throws {
        switch arg {
        case "--register-login":
            if SMAppService.mainApp.status != .enabled {
                try SMAppService.mainApp.register()
            }
            print("Inicio de sesión: \(SMAppService.mainApp.status == .enabled ? "activado" : "requiere aprobación")")
        case "--probe":
            let hub = GHub()
            let state = try await hub.state()
            print("G HUB disponible · perfil Meetings \(try await hub.meetingsID() == state.id ? "activo" : "disponible") · cambio automático \(state.auto)")
            print("Llamadas en apps de escritorio: \(nativeSources().map(\.label).sorted())")
            print("Accesibilidad: \(AXIsProcessTrusted())")
            print("Inicio de sesión: \(SMAppService.mainApp.status == .enabled)")
        case "--test-cycle":
            let controller = ProfileController()
            let before = try await GHub().state()
            do {
                try await controller.reconcile(true)
                let hub = GHub()
                guard try await hub.state() == ProfileState(id: hub.meetingsID(), auto: false) else {
                    throw Problem(detail: "La prueba no activó Meetings.")
                }
                print("Meetings activo.")
                try await controller.reconcile(false)
            } catch {
                try? await controller.reconcile(false)
                throw error
            }
            guard try await GHub().state() == before, !controller.needsRestore else {
                throw Problem(detail: "La prueba no restauró el estado inicial.")
            }
            print("Perfil y modo de cambio anteriores restaurados.")
        default:
            throw Problem(detail: "Opción desconocida.")
        }
    }
}
