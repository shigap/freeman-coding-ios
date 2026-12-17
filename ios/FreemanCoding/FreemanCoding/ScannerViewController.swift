import UIKit
import AVFoundation

/// Fullscreen QR scanner (AVCaptureSession + AVCaptureMetadataOutput).
/// Calls `onText` with the decoded payload, then dismisses.
final class ScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {

    var onText: ((String) -> Void)?

    private var session: AVCaptureSession?
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private let sessionQueue = DispatchQueue(label: "scanner.session")
    private var handled = false

    private let hintLabel = UILabel()
    private let stopButton = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        let tv = UIView()
        tv.translatesAutoresizingMaskIntoConstraints = false
        tv.backgroundColor = .black
        view.addSubview(tv)
        self.textureHost = tv

        hintLabel.translatesAutoresizingMaskIntoConstraints = false
        hintLabel.text = "Наведите камеру на QR-код"
        hintLabel.textColor = .white
        hintLabel.font = UIFont.systemFont(ofSize: 15)
        hintLabel.textAlignment = .center
        hintLabel.numberOfLines = 0
        view.addSubview(hintLabel)

        stopButton.translatesAutoresizingMaskIntoConstraints = false
        stopButton.setTitle("Остановить", for: .normal)
        stopButton.titleLabel?.font = UIFont.systemFont(ofSize: 20)
        stopButton.setTitleColor(.white, for: .normal)
        stopButton.backgroundColor = UIColor(white: 0.2, alpha: 1)
        stopButton.layer.cornerRadius = 3
        stopButton.addTarget(self, action: #selector(stopTapped), for: .touchUpInside)
        view.addSubview(stopButton)

        NSLayoutConstraint.activate([
            tv.topAnchor.constraint(equalTo: view.topAnchor),
            tv.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tv.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tv.bottomAnchor.constraint(equalTo: hintLabel.topAnchor, constant: -8),
            hintLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            hintLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            hintLabel.bottomAnchor.constraint(equalTo: stopButton.topAnchor, constant: -8),
            stopButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            stopButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            stopButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),
            stopButton.heightAnchor.constraint(equalToConstant: 48)
        ])
    }

    private var textureHost: UIView?

    @objc private func stopTapped() {
        stop()
        dismiss(animated: true)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        requestCameraAndStart()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stop()
    }

    private func requestCameraAndStart() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            start()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                if granted { DispatchQueue.main.async { self?.start() } }
                else { DispatchQueue.main.async { self?.dismiss(animated: true) } }
            }
        default:
            dismiss(animated: true)
        }
    }

    private func start() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            let session = AVCaptureSession()
            session.sessionPreset = .high
            guard let device = AVCaptureDevice.default(for: .video),
                  let input = try? AVCaptureDeviceInput(device: device),
                  session.canAddInput(input) else {
                DispatchQueue.main.async { self.dismiss(animated: true) }
                return
            }
            session.addInput(input)

            let output = AVCaptureMetadataOutput()
            if session.canAddOutput(output) {
                session.addOutput(output)
                output.setMetadataObjectsDelegate(self, queue: .main)
                output.metadataObjectTypes = [.qr]
            }

            DispatchQueue.main.async {
                let layer = AVCaptureVideoPreviewLayer(session: session)
                layer.videoGravity = .resizeAspectFill
                if let host = self.textureHost {
                    layer.frame = host.bounds
                    host.layer.addSublayer(layer)
                }
                self.previewLayer = layer
                self.session = session
            }
            session.startRunning()
        }
    }

    private func stop() {
        sessionQueue.async { [weak self] in
            self?.session?.stopRunning()
            self?.session = nil
        }
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput,
                        didOutput metadataObjects: [AVMetadataObject],
                        from connection: AVCaptureConnection) {
        guard !handled else { return }
        if let obj = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
           obj.type == .qr, let text = obj.stringValue, !text.isEmpty {
            handled = true
            stop()
            onText?(text)
            dismiss(animated: true)
        }
    }
}
