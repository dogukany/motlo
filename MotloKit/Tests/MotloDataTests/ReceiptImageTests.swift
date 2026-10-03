import CoreGraphics
import Foundation
import ImageIO
import MotloData
import Testing
import UniformTypeIdentifiers

struct ReceiptImageTests {
    private func png(width: Int, height: Int) throws -> Data {
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.9, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try #require(context.makeImage())
        let data = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        #expect(CGImageDestinationFinalize(destination))
        return data as Data
    }

    private func pixelSize(of data: Data) throws -> (width: Int, height: Int) {
        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        let width = try #require(properties[kCGImagePropertyPixelWidth] as? Int)
        let height = try #require(properties[kCGImagePropertyPixelHeight] as? Int)
        return (width, height)
    }

    @Test func largePhotosComeDownToTheLongestEdge() throws {
        let prepared = try #require(ReceiptImage.prepare(try png(width: 4000, height: 3000)))
        let size = try pixelSize(of: prepared)
        #expect(size.width == 2048)
        #expect(size.height == 1536)
        #expect(prepared.prefix(2) == Data([0xFF, 0xD8]))  // JPEG
    }

    @Test func smallPhotosAreNotBlownUp() throws {
        let prepared = try #require(ReceiptImage.prepare(try png(width: 300, height: 200)))
        let size = try pixelSize(of: prepared)
        #expect(size.width == 300)
        #expect(size.height == 200)
    }

    @Test func unreadableDataGivesNothing() {
        #expect(ReceiptImage.prepare(Data("not an image".utf8)) == nil)
        #expect(ReceiptImage.prepare(Data()) == nil)
    }
}
