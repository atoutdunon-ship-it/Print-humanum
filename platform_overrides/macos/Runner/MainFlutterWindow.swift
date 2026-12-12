import Cocoa
import FlutterMacOS
import Vision

/// Fenêtre principale + canal OCR natif (Apple Vision, 100 % local).
class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.minSize = NSSize(width: 960, height: 640)
    self.title = "Print Humanum"

    let channel = FlutterMethodChannel(name: "print_humanum/ocr", binaryMessenger: flutterViewController.engine.binaryMessenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "recognize",
            let args = call.arguments as? [String: Any],
            let path = args["path"] as? String,
            let image = NSImage(contentsOfFile: path),
            let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        result(FlutterError(code: "bad_args", message: "Image illisible", details: nil))
        return
      }
      let request = VNRecognizeTextRequest { req, err in
        let reply: Any
        if let err = err {
          reply = FlutterError(code: "ocr", message: err.localizedDescription, details: nil)
        } else {
          let lines = (req.results as? [VNRecognizedTextObservation] ?? []).compactMap { $0.topCandidates(1).first?.string }
          reply = lines.joined(separator: "\n")
        }
        DispatchQueue.main.async { result(reply) }
      }
      request.recognitionLevel = .accurate
      request.usesLanguageCorrection = true
      request.recognitionLanguages = ["fr-FR", "en-US"]
      DispatchQueue.global(qos: .userInitiated).async {
        do {
          try VNImageRequestHandler(cgImage: cg, options: [:]).perform([request])
        } catch {
          DispatchQueue.main.async { result(FlutterError(code: "ocr", message: error.localizedDescription, details: nil)) }
        }
      }
    }

    RegisterGeneratedPlugins(registry: flutterViewController)
    super.awakeFromNib()
  }
}
