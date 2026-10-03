//
//  ReceiptImage.swift
//  MotloData
//
//  A receipt photo as it is kept: no longer than 2048 pixels on its longest
//  side, as a JPEG. Enough to read the smallest print, small enough to sync.
//

import Foundation
import ImageIO
import UniformTypeIdentifiers

nonisolated public enum ReceiptImage {
    /// The prepared JPEG, or nil when the data isn't an image.
    public static func prepare(_ data: Data, maxPixelSize: Int = 2048, quality: Double = 0.7) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, image,
                                   [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }
}
