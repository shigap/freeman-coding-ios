import UIKit
import WebKit
import Vision
import CoreImage
import PhotosUI
import UniformTypeIdentifiers

/// Hosts the whole application UI (Resources/index.html) inside a WKWebView and exposes
/// native services to the page: QR generation (CoreImage), QR decoding (Vision),
/// camera scanning (AVCaptureMetadataOutput) and saving QR to Photos.
final class WebViewController: UIViewController, WKScriptMessageHandler, WKUIDelegate,
                               PHPickerViewControllerDelegate {

    private var webView: WKWebView!
    private let ciContext = CIContext()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.937, green: 0.937, blue: 0.937, alpha: 1)

        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        let ucc = config.userContentController
        ucc.add(self, name: "native")

        webView = WKWebView(frame: .zero, configuration: config)
        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.uiDelegate = self
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic
        webView.backgroundColor = UIColor(red: 0.937, green: 0.937, blue: 0.937, alpha: 1)
        webView.isOpaque = false
        view.addSubview(webView)

        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        guard let url = Bundle.main.url(forResource: "index", withExtension: "html") else {
            return
        }
        webView.loadFileURL(url, allowingReadAccessTo: Bundle.main.bundleURL)
    }

    // MARK: - JS -> native

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let action = body["action"] as? String else { return }
        let id = (body["id"] as? NSNumber)?.intValue ?? 0
        switch action {
        case "qrPng":
            let code = body["code"] as? String ?? ""
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                let b64 = self?.makeQrBase64(code) ?? ""
                DispatchQueue.main.async { self?.sendNativeResult(id, b64) }
            }
        case "scanCamera":
            DispatchQueue.main.async { [weak self] in self?.openScanner() }
        case "pickImage":
            DispatchQueue.main.async { [weak self] in self?.openImagePicker() }
        case "openQr":
            let code = body["code"] as? String ?? ""
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                let b64 = self?.makeQrBase64(code) ?? ""
                DispatchQueue.main.async { self?.sendNativeResult(id, b64) }
            }
        case "saveQr":
            let code = body["code"] as? String ?? ""
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                let b64 = self?.makeQrBase64(code) ?? ""
                DispatchQueue.main.async { self?.saveQrToPhotos(b64) }
            }
        default:
            break
        }
    }

    private func sendNativeResult(_ id: Int, _ b64: String) {
        let js = "window.fc_nativeResult && window.fc_nativeResult(\(id), " + jsString(b64) + ");"
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    private func jsString(_ s: String) -> String {
        let data = try? JSONSerialization.data(withJSONObject: [s], options: [])
        if let data = data, let str = String(data: data, encoding: .utf8),
           str.count >= 2 {
            return String(str.dropFirst().dropLast())
        }
        return "\"\""
    }

    // MARK: - QR generation (CoreImage)

    private func makeQrImage(_ message: String) -> UIImage? {
        guard let data = message.data(using: .utf8),
              let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(data, forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let output = filter.outputImage else { return nil }
        let scale: CGFloat = 10
        let scaled = output.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        guard let cg = ciContext.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cg)
    }

    private func makeQrBase64(_ code: String) -> String {
        guard let img = makeQrImage(code), let data = img.pngData() else { return "" }
        return data.base64EncodedString()
    }

    // MARK: - Save QR to Photos

    private func saveQrToPhotos(_ b64: String) {
        guard let data = Data(base64Encoded: b64), let img = UIImage(data: data) else {
            callJs("fc_toast", "qrSaveFail")
            return
        }
        UIImageWriteToSavedPhotosAlbum(img, self, #selector(imageSaved(_:didFinishSavingWithError:contextInfo:)), nil)
    }

    @objc private func imageSaved(_ image: UIImage, didFinishSavingWithError error: Error?,
                                  contextInfo: UnsafeMutableRawPointer?) {
        if error == nil {
            webView.evaluateJavaScript("window.fc_toast && window.fc_toast(window.T ? window.T.qrSaved : 'QR saved');", completionHandler: nil)
        } else {
            webView.evaluateJavaScript("window.fc_toast && window.fc_toast(window.T ? window.T.qrSaveFail : 'Failed');", completionHandler: nil)
        }
    }

    private func callJs(_ fn: String, _ key: String) {
        webView.evaluateJavaScript("if (window.\(fn)) { window.\(fn)(window.T ? window.T.\(key) : \(jsString(key))); }", completionHandler: nil)
    }

    // MARK: - Camera scanner

    private func openScanner() {
        let vc = ScannerViewController()
        vc.modalPresentationStyle = .fullScreen
        vc.onText = { [weak self] text in
            guard let self = self else { return }
            let js = "window.fc_setDecodedText && window.fc_setDecodedText(" + self.jsString(text) + ");"
            self.webView.evaluateJavaScript(js, completionHandler: nil)
        }
        present(vc, animated: true)
    }

    // MARK: - Image picker (QR from file)

    private func openImagePicker() {
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.filter = .images
        config.selectionLimit = 1
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = self
        present(picker, animated: true)
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard let provider = results.first?.itemProvider,
              provider.canLoadObject(ofClass: UIImage.self) else { return }
        provider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
            guard let self = self, let image = object as? UIImage else { return }
            DispatchQueue.global(qos: .userInitiated).async {
                let text = self.decodeQR(from: image)
                DispatchQueue.main.async {
                    if let text = text, !text.isEmpty {
                        self.webView.evaluateJavaScript("window.fc_setDecodedText && window.fc_setDecodedText(\(self.jsString(text)));", completionHandler: nil)
                    } else {
                        self.webView.evaluateJavaScript("window.fc_setStatus && window.fc_setStatus(window.T ? window.T.qrNotFound : 'QR not found');", completionHandler: nil)
                    }
                }
            }
        }
    }

    // MARK: - Vision QR decode

    private func decodeQR(from image: UIImage) -> String? {
        guard let cgImage = image.cgImage else { return nil }
        let request = VNDetectBarcodesRequest()
        request.symbologies = [.qr]
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        do {
            try handler.perform([request])
            if let result = request.results?.first(where: { $0.payloadStringValue != nil }) {
                return result.payloadStringValue
            }
        } catch {
            return nil
        }
        return nil
    }
}
