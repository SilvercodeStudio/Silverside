import DiskArbitration
import Foundation
import IOKit

/// Tells the model when a disc comes or goes, through DiskArbitration, on the main run loop: a
/// CD, and a DVD or Blu-ray disc, which the drive's page names; and when a DVD is mounted,
/// since its volume tells DVD-Audio from DVD-Video. It also tells when a drive comes or goes,
/// through IOKit: DiskArbitration knows only discs, so a USB drive switched on with no disc
/// in it stayed out of the list (GitHub issue 7).
final class DiskWatcher {
    /// Touched by `deinit`, which is nonisolated; the session itself runs on the main run loop.
    private nonisolated(unsafe) let session: DASession?
    private nonisolated(unsafe) let port: IONotificationPortRef?
    private nonisolated(unsafe) var iterators = [io_iterator_t]()
    private let changed: () -> Void

    init(changed: @escaping () -> Void) {
        self.changed = changed
        session = DASessionCreate(kCFAllocatorDefault)
        port = IONotificationPortCreate(kIOMainPortDefault)
        let context = Unmanaged.passUnretained(self).toOpaque()
        if let session {
            for kind in ["IOCDMedia", "IODVDMedia", "IOBDMedia"] {
                let match = [kDADiskDescriptionMediaKindKey as String: kind] as CFDictionary
                DARegisterDiskAppearedCallback(session, match, DiskWatcher.diskChanged, context)
                DARegisterDiskDisappearedCallback(session, match, DiskWatcher.diskChanged, context)
                if kind != "IOCDMedia" {
                    DARegisterDiskDescriptionChangedCallback(
                        session, match, [kDADiskDescriptionVolumePathKey] as CFArray, DiskWatcher.descriptionChanged,
                        context)
                }
            }
            DASessionScheduleWithRunLoop(session, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        }
        if let port {
            CFRunLoopAddSource(
                CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(port).takeUnretainedValue(), .defaultMode)
            // The class that `OpticalDrive.all()` lists: every CD, DVD, and Blu-ray drive.
            for type in [kIOFirstMatchNotification, kIOTerminatedNotification] {
                var iterator: io_iterator_t = 0
                guard
                    IOServiceAddMatchingNotification(
                        port, type, IOServiceMatching("IOCDBlockStorageDevice"), DiskWatcher.driveChanged, context,
                        &iterator) == KERN_SUCCESS
                else { continue }
                // The drives there now are listed at launch; emptying the iterator arms it.
                Self.drain(iterator)
                iterators.append(iterator)
            }
        }
    }

    deinit {
        if let session {
            DASessionUnscheduleFromRunLoop(session, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        }
        for iterator in iterators { IOObjectRelease(iterator) }
        if let port { IONotificationPortDestroy(port) }
    }

    private nonisolated static let diskChanged: DADiskAppearedCallback = { _, context in
        guard let context else { return }
        let watcher = Unmanaged<DiskWatcher>.fromOpaque(context).takeUnretainedValue()
        MainActor.assumeIsolated { watcher.changed() }
    }

    private nonisolated static let descriptionChanged: DADiskDescriptionChangedCallback = { _, _, context in
        guard let context else { return }
        let watcher = Unmanaged<DiskWatcher>.fromOpaque(context).takeUnretainedValue()
        MainActor.assumeIsolated { watcher.changed() }
    }

    private nonisolated static let driveChanged: IOServiceMatchingCallback = { context, iterator in
        // The iterator must be emptied each time, or it tells of no more drives.
        drain(iterator)
        guard let context else { return }
        let watcher = Unmanaged<DiskWatcher>.fromOpaque(context).takeUnretainedValue()
        MainActor.assumeIsolated { watcher.changed() }
    }

    private nonisolated static func drain(_ iterator: io_iterator_t) {
        while case let service = IOIteratorNext(iterator), service != 0 { IOObjectRelease(service) }
    }
}
