import Vision
import AppKit

// OCR one or more images with Apple's Vision framework.
// Usage: swift ocr-image.swift IMAGE_PATH [IMAGE_PATH ...]
// Prints recognized text per image, in Vision's line order.
// Exit 1 when any image fails to load or recognize.

func ocr(_ path: String) -> Bool {
    guard let img = NSImage(contentsOfFile: path),
          let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        FileHandle.standardError.write("cannot load image: \(path)\n".data(using: .utf8)!)
        return false
    }
    let request = VNRecognizeTextRequest { result, _ in
        guard let observations = result.results as? [VNRecognizedTextObservation] else { return }
        for observation in observations {
            if let text = observation.topCandidates(1).first {
                print(text.string)
            }
        }
    }
    request.recognitionLevel = VNRequestTextRecognitionLevel.accurate
    let handler = VNImageRequestHandler(cgImage: cg)
    do {
        try handler.perform([request])
        return true
    } catch {
        FileHandle.standardError.write("recognition failed: \(path): \(error)\n".data(using: .utf8)!)
        return false
    }
}

let paths = CommandLine.arguments.dropFirst()
guard !paths.isEmpty else {
    FileHandle.standardError.write("usage: swift ocr-image.swift IMAGE_PATH [IMAGE_PATH ...]\n".data(using: .utf8)!)
    exit(2)
}
var ok = true
for path in paths {
    print("=== \(path) ===")
    ok = ocr(path) && ok
}
exit(ok ? 0 : 1)