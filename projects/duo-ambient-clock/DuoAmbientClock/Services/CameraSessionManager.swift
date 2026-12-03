import AVFoundation
import SwiftUI

// The session graph and start/stop operations belong to one serial queue.
final class CameraSessionManager: @unchecked Sendable {
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "com.ibanks.duoambientclock.capture")
    private var configured = false

    enum Status: Equatable, Sendable {
        case off, starting, running, denied, unavailable, interrupted, failed

        var label: String {
            switch self {
            case .off: "Camera off"
            case .starting: "Starting camera"
            case .running: "Camera running"
            case .denied: "Camera access denied or restricted"
            case .unavailable: "Front camera unavailable"
            case .interrupted: "Camera interrupted"
            case .failed: "Camera could not start"
            }
        }
    }

    func setRunning(_ enabled: Bool) async -> Status {
        await withCheckedContinuation { continuation in
            queue.async {
                continuation.resume(returning: self.applyRunning(enabled))
            }
        }
    }

    private func applyRunning(_ enabled: Bool) -> Status {
        guard enabled else {
            if session.isRunning { session.stopRunning() }
            return .off
        }
        if !configured {
            let cameras = AVCaptureDevice.DiscoverySession(
                deviceTypes: [.builtInWideAngleCamera, .builtInUltraWideCamera],
                mediaType: .video, position: .front
            )
            guard let device = cameras.devices.first else { return .unavailable }
            guard let input = try? AVCaptureDeviceInput(device: device) else { return .failed }
            session.beginConfiguration()
            defer { session.commitConfiguration() }
            guard session.canAddInput(input) else { return .failed }
            session.addInput(input)
            if session.canSetSessionPreset(.vga640x480) { session.sessionPreset = .vga640x480 }
            configured = true
        }
        if session.isInterrupted { return .interrupted }
        if !session.isRunning { session.startRunning() }
        return session.isRunning ? .running : .failed
    }
}

struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> Preview {
        let view = Preview()
        let layer = view.layer as! AVCaptureVideoPreviewLayer
        layer.videoGravity = .resizeAspectFill
        // A preview layer consumes the stream locally. There are no capture outputs.
        layer.session = session
        return view
    }

    func updateUIView(_ view: Preview, context: Context) {}

    final class Preview: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    }
}
