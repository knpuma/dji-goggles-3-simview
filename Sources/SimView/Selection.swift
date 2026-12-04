import ScreenCaptureKit
import AppKit

final class SelectionObserver: NSObject, SCContentSharingPickerObserver {
    let update: (SCContentFilter?, Bool) -> Void
    init(_ update: @escaping (SCContentFilter?, Bool) -> Void) { self.update = update }
    func contentSharingPicker(_ picker: SCContentSharingPicker, didCancelFor stream: SCStream?) { update(nil,false) }
    func contentSharingPicker(_ picker: SCContentSharingPicker, didUpdateWith filter: SCContentFilter, for stream: SCStream?) { update(filter,false) }
    func contentSharingPickerStartDidFailWithError(_ error: Error) { update(nil,true) }
}
