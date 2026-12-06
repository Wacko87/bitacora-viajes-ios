import UIKit
import Vision
import CoreImage
import CoreImage.CIFilterBuiltins

// CIContext is thread-safe for concurrent rendering; @unchecked Sendable avoids Swift 6 false positive
public final class CoinScannerService: @unchecked Sendable {
    public static let shared = CoinScannerService()

    private let ciContext = CIContext()

    private init() {}

    /// Crops and isolates a circular coin from an input image, making the surrounding area transparent.
    public func isolateCircularCoin(from image: UIImage) -> UIImage? {
        guard let cgImage = image.cgImage else { return nil }
        
        let width = CGFloat(cgImage.width)
        let height = CGFloat(cgImage.height)
        let minDimension = min(width, height)
        
        // Square crop around center
        let cropRect = CGRect(
            x: (width - minDimension) / 2.0,
            y: (height - minDimension) / 2.0,
            width: minDimension,
            height: minDimension
        )
        
        guard let croppedCG = cgImage.cropping(to: cropRect) else { return nil }
        
        let bounds = CGRect(x: 0, y: 0, width: minDimension, height: minDimension)
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: bounds.size, format: format)
        return renderer.image { rendererContext in
            rendererContext.cgContext.addEllipse(in: bounds)
            rendererContext.cgContext.clip()
            UIImage(cgImage: croppedCG).draw(in: bounds)
        }
    }

    /// Enhances metal relief and edge sharpness for numismatic preservation
    public func enhanceNumismaticRelief(image: UIImage) -> UIImage? {
        guard let ciImage = CIImage(image: image) else { return image }
        
        // Enhance sharpness and tone
        let unsharp = CIFilter.unsharpMask()
        unsharp.inputImage = ciImage
        unsharp.radius = 2.5
        unsharp.intensity = 0.8
        
        guard let sharpened = unsharp.outputImage else { return image }
        
        let controls = CIFilter.colorControls()
        controls.inputImage = sharpened
        controls.contrast = 1.15
        controls.saturation = 1.05
        
        guard let output = controls.outputImage,
              let cgResult = ciContext.createCGImage(output, from: output.extent) else {
            return image
        }
        
        return UIImage(cgImage: cgResult)
    }
}
