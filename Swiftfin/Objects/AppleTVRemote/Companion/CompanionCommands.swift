import Foundation
import os.log

private let log = CoreLog(category: "Commands")

/// HID button values for the Companion protocol `_hidC` command.
public enum CompanionButton: Int64 {
    case up = 1
    case down = 2
    case left = 3
    case right = 4
    case menu = 5
    case select = 6
    case home = 7
    case volumeUp = 8
    case volumeDown = 9
    case siri = 10
    case screensaver = 11
    case sleep = 12
    case wake = 13
    case playPause = 14
    case channelUp = 15
    case channelDown = 16
    case guide = 17
    case pageUp = 18
    case pageDown = 19
}

/// High-level command helpers for the Companion protocol.
extension CompanionConnection {

    /// Send a single button press (down + up) with configurable hold duration.
    func pressButton(_ button: CompanionButton, holdDuration: TimeInterval = 0.05, completion: ((Swift.Error?) -> Void)? = nil) {
        sendButtonDown(button)
        DispatchQueue.global().asyncAfter(deadline: .now() + holdDuration) { [weak self] in
            self?.sendButtonUp(button, completion: completion)
        }
    }

    func sendButtonDown(_ button: CompanionButton) {
        sendRequest(eventName: "_hidC", content: .dictionary([
            ("_hBtS", .int(1)),
            ("_hidC", .int(button.rawValue)),
        ]))
    }

    func sendButtonUp(_ button: CompanionButton, completion: ((Swift.Error?) -> Void)? = nil) {
        sendRequest(eventName: "_hidC", content: .dictionary([
            ("_hBtS", .int(2)),
            ("_hidC", .int(button.rawValue)),
        ]), completion: completion)
    }

    /// Start a companion session. Must be called after pair-verify before other commands.
    func startSession(completion: @escaping (Int64?) -> Void) {
        let localSID = Int64.random(in: 0...Int64(UInt32.max))
        log.debug("Starting session with local SID=\(localSID)")
        sendRequest(
            eventName: "_sessionStart",
            content: .dictionary([
                ("_srvT", .string("com.apple.tvremoteservices")),
                ("_sid", .int(localSID)),
            ]),
            responseHandler: { response in
                if let content = response["_c"],
                   let remoteSID = content["_sid"]?.intValue {
                    let fullSID = (remoteSID << 32) | localSID
                    log.info("Session started: remoteSID=\(remoteSID) fullSID=0x\(String(fullSID, radix: 16))")
                    completion(fullSID)
                } else {
                    log.warning("Session start response missing _sid")
                    completion(nil)
                }
            }
        )
    }

    /// Register a TV Remote Control session. Required precondition for
    /// tvOS 26.5+ to serve `FetchLaunchableApplicationsEvent` and
    /// `FetchAttentionState`; without this call the launcher daemon
    /// silently drops those requests. Older tvOS either responds with empty
    /// content or ignores it — either way the rest of the flow keeps working.
    ///
    /// Discovered by pyatv: https://github.com/postlund/pyatv/pull/2847
    func startTVRCSession(completion: @escaping () -> Void) {
        sendRequest(
            eventName: "TVRCSessionStart",
            content: .dictionary([
                ("ProtocolVersionKey", .string("1.2")),
            ]),
            responseHandler: { _ in completion() }
        )
    }

    /// Launch an app by bundle ID.
    func launchApp(bundleID: String, completion: ((Swift.Error?) -> Void)? = nil) {
        sendRequest(
            eventName: "_launchApp",
            content: .dictionary([
                ("_bundleID", .string(bundleID)),
            ]),
            completion: completion
        )
    }
}
