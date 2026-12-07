import AppKit

extension Notification.Name {
    static let rfMountedVolumesReady = Notification.Name("rustyfiles.mountedVolumesReady")
}

/// Mount notifications also arrive while AppKit is tracking menus. Volume metadata can block,
/// especially on a network share. Collect it once off the UI thread, then redraw after tracking.
@MainActor
final class MountedVolumes: NSObject {
    struct Entry: Sendable {
        let url: URL
        let title: String
        let isLocal: Bool?
        let ejectable: Bool
        let total: Int64
        let free: Int64
        let plainFree: Int64
    }

    static let shared = MountedVolumes()
    private(set) var entries: [Entry] = []
    private var loading = false
    private var refreshAgain = false

    private override init() {
        super.init()
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification, NSWorkspace.didRenameVolumeNotification] {
            center.addObserver(self, selector: #selector(requestRefresh), name: name, object: nil)
        }
        requestRefresh()
    }

    @objc func requestRefresh() {
        if loading {
            refreshAgain = true
            return
        }
        loading = true
        Task.detached(priority: .utility) { [weak self] in
            let latest = Self.readEntries()
            RunLoop.main.perform(inModes: [.default]) { [weak self] in
                MainActor.assumeIsolated { self?.publish(latest) }
            }
        }
    }

    private func publish(_ latest: [Entry]) {
        entries = latest
        loading = false
        let again = refreshAgain
        refreshAgain = false
        NotificationCenter.default.post(name: .rfMountedVolumesReady, object: self)
        if again { requestRefresh() }
    }

    nonisolated static func readEntries() -> [Entry] {
        let keys: Set<URLResourceKey> = [
            .volumeLocalizedNameKey, .volumeIsBrowsableKey, .volumeIsLocalKey,
            .volumeIsRemovableKey, .volumeIsEjectableKey, .volumeIsInternalKey,
            .volumeTotalCapacityKey, .volumeAvailableCapacityKey, .volumeAvailableCapacityForImportantUsageKey,
        ]
        // Some browsable shares are also marked hidden; use their browsable flag, as before.
        return (FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: nil, options: []) ?? []).compactMap { url in
            guard let v = try? url.resourceValues(forKeys: keys), v.volumeIsBrowsable == true else { return nil }
            return Entry(url: url, title: v.volumeLocalizedName ?? url.lastPathComponent, isLocal: v.volumeIsLocal,
                         ejectable: v.volumeIsLocal == false || v.volumeIsRemovable == true || v.volumeIsEjectable == true || v.volumeIsInternal == false,
                         total: Int64(v.volumeTotalCapacity ?? 0), free: HomeView.freeBytes(v),
                         plainFree: Int64(v.volumeAvailableCapacity ?? 0))
        }
    }
}
