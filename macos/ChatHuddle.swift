import AppKit
import ApplicationServices
import Foundation

private let safariWebAppPrefix = "com.apple.Safari.WebApp."

func isGoogleChatWebApp(identifier: String?, info: [String: Any]) -> Bool {
    guard identifier?.hasPrefix(safariWebAppPrefix) == true else { return false }
    let manifest = info["Manifest"] as? [String: Any]
    let pushMetadata = info["WKPushBundleMetadata"] as? [String: Any]
    let locations = [manifest?["start_url"], manifest?["id"], pushMetadata?["manifestId"], info["WKManifestURL"]]
    return locations.contains { location in
        guard let location = location as? String, let url = URL(string: location),
              url.scheme == "https" else { return false }
        return url.host == "chat.google.com"
            || (url.host == "mail.google.com" && (url.path == "/chat" || url.path.hasPrefix("/chat/")))
    }
}

struct ChatHuddleControls {
    private var hangUp = false
    private var callControl = false
    private(set) var active = false

    mutating func observe(_ label: String) {
        let name = label.replacingOccurrences(of: #"\s*\([^)]*\)\s*$"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        switch name {
        case "leave huddle", "end huddle", "leave the huddle", "end the huddle",
             "salir del huddle", "abandonar el huddle", "finalizar el huddle":
            active = true
        case "end call", "leave call", "end the call", "leave the call", "hang up", "finalizar llamada", "finalizar la llamada",
             "salir de la llamada", "abandonar la llamada", "colgar":
            hangUp = true
        case "open meet in tab", "open meet in a tab", "open meet in new tab", "open meet in a new tab",
             "abrir meet en una pestaña", "abrir meet en una pestaña nueva",
             "microphone", "micrófono", "mute", "unmute", "mute microphone", "unmute microphone", "mute mic", "unmute mic",
             "turn off microphone", "turn on microphone", "turn on camera", "turn off camera",
             "silenciar micrófono", "silenciar el micrófono", "activar micrófono", "activar el micrófono",
             "desactivar micrófono", "desactivar el micrófono",
             "activar cámara", "activar la cámara", "desactivar cámara", "desactivar la cámara":
            callControl = true
        default:
            break
        }
        active = active || (hangUp && callControl)
    }
}

func isInGoogleChatHuddle(_ application: NSRunningApplication) -> Bool {
    guard application.bundleIdentifier?.hasPrefix(safariWebAppPrefix) == true,
          let location = application.bundleURL,
          let info = Bundle(url: location)?.infoDictionary,
          isGoogleChatWebApp(identifier: application.bundleIdentifier, info: info) else { return false }

    let element = AXUIElementCreateApplication(application.processIdentifier)
    AXUIElementSetMessagingTimeout(element, 0.12)
    let windows = axValue(element, kAXWindowsAttribute) as? [AXUIElement] ?? []
    let attributes = [kAXRoleAttribute, kAXChildrenAttribute, kAXEnabledAttribute,
                      kAXTitleAttribute, kAXDescriptionAttribute, kAXHelpAttribute]
    let deadline = ProcessInfo.processInfo.systemUptime + 0.45

    for window in windows {
        var controls = ChatHuddleControls()
        var pending = [window]
        var index = 0
        while index < pending.count, index < 900, ProcessInfo.processInfo.systemUptime < deadline {
            let item = pending[index]
            index += 1
            AXUIElementSetMessagingTimeout(item, 0.12)
            var data: CFArray?
            guard AXUIElementCopyMultipleAttributeValues(item, attributes as CFArray, [], &data) == .success,
                  let values = data as? [Any], values.count == attributes.count else { continue }
            if let role = values[0] as? String, [kAXButtonRole, kAXMenuButtonRole].contains(role),
               values[2] as? Bool != false {
                for attribute in values[3...] {
                    if let label = attribute as? String { controls.observe(label) }
                }
                if controls.active { return true }
            }
            if let children = values[1] as? [AXUIElement] {
                pending.append(contentsOf: children.reversed())
            }
        }
    }
    return false
}
