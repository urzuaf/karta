import CoreServices
import Foundation

final class FolderWatcher: @unchecked Sendable {
    private let queue = DispatchQueue(label: "karta.folder-watcher")
    private var stream: FSEventStreamRef?
    private var onChange: (@Sendable () -> Void)?

    deinit {
        stop()
    }

    func start(path: String, onChange: @escaping @Sendable () -> Void) {
        stop()
        self.onChange = onChange

        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )

        let flags = FSEventStreamCreateFlags(
            kFSEventStreamCreateFlagUseCFTypes |
            kFSEventStreamCreateFlagFileEvents |
            kFSEventStreamCreateFlagNoDefer
        )

        guard let stream = FSEventStreamCreate(
            nil,
            Self.callback,
            &context,
            [path] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            0.3,
            flags
        ) else {
            return
        }

        self.stream = stream
        FSEventStreamSetDispatchQueue(stream, queue)
        FSEventStreamStart(stream)
    }

    func stop() {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
        self.onChange = nil
    }

    private static let callback: FSEventStreamCallback = { _, info, _, eventPaths, _, _ in
        guard let info else { return }
        let watcher = Unmanaged<FolderWatcher>.fromOpaque(info).takeUnretainedValue()
        let paths = Unmanaged<CFArray>.fromOpaque(eventPaths).takeUnretainedValue() as? [String] ?? []

        let hasRelevantChange = paths.contains { path in
            !path.contains("/.git/") && !path.hasSuffix("/.git") &&
            !path.contains("/.karta/") && !path.hasSuffix("/.karta")
        }
        if hasRelevantChange {
            watcher.onChange?()
        }
    }
}
