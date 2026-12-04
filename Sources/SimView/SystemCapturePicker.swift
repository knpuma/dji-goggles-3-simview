import ScreenCaptureKit

@available(macOS 14.0, *)
final class SystemCapturePicker: NSObject, SCContentSharingPickerObserver {
    private var continuation: CheckedContinuation<SCContentFilter, Error>?

    func choose() async throws -> SCContentFilter {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<SCContentFilter, Error>) in
            self.continuation = continuation
            let picker = SCContentSharingPicker.shared
            picker.add(self)
            picker.isActive = true
            picker.present(using: .window)
        }
    }

    func contentSharingPicker(_ picker: SCContentSharingPicker,
                              didUpdateWith filter: SCContentFilter,
                              for stream: SCStream?) {
        finish(.success(filter), picker: picker)
    }

    func contentSharingPicker(_ picker: SCContentSharingPicker,
                              didCancelFor stream: SCStream?) {
        finish(.failure(Phrase("Selección cancelada. Elige una ventana para continuar.",
                               "Selection cancelled. Choose a window to continue.")), picker: picker)
    }

    func contentSharingPickerStartDidFailWithError(_ error: Error) {
        finish(.failure(Phrase("macOS no pudo abrir el selector de pantalla.",
                               "macOS could not open the screen picker.")), picker: .shared)
    }

    private func finish(_ result: Result<SCContentFilter, Error>, picker: SCContentSharingPicker) {
        picker.remove(self)
        picker.isActive = false
        guard let continuation else { return }
        self.continuation = nil
        continuation.resume(with: result)
    }

    deinit {
        SCContentSharingPicker.shared.remove(self)
    }
}
