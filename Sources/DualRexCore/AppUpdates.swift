import AppKit
import Sparkle

@MainActor final class AppUpdates: NSObject {
    private var started = false
    private lazy var controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: nil, userDriverDelegate: nil)
    func start() {
        guard !started,
              let feed = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String,
              URL(string: feed)?.scheme == "https",
              let key = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String,
              Data(base64Encoded: key)?.count == 32 else { return }
        controller.startUpdater()
        started = true
    }
    var canCheck: Bool { started && controller.updater.canCheckForUpdates }
    func check() { if canCheck { controller.checkForUpdates(nil) } }
}
