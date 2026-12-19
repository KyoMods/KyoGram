import Foundation
import UIKit
import XCTest
import ImageCompression

final class AstroPhotoCompressionTests: XCTestCase {
    func testActualJpegBytesVaryWithExplicitQuality() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: CGSize(width: 64, height: 64), format: format).image { context in
            var noise: UInt32 = 0x92AC31
            for y in 0 ..< 64 {
                for x in 0 ..< 64 {
                    noise = noise &* 1_664_525 &+ 1_013_904_223
                    context.cgContext.setFillColor(UIColor(
                        red: CGFloat((noise >> 16) & 255) / 255.0,
                        green: CGFloat((noise >> 8) & 255) / 255.0,
                        blue: CGFloat(noise & 255) / 255.0,
                        alpha: 1.0
                    ).cgColor)
                    context.fill(CGRect(x: x, y: y, width: 1, height: 1))
                }
            }
        }
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).path
        defer { try? FileManager.default.removeItem(atPath: path) }
        let compact = try XCTUnwrap(compressImageToJPEG(image, quality: 0.6, tempFilePath: path, explicitQuality: 48))
        let detailed = try XCTUnwrap(compressImageToJPEG(image, quality: 0.6, tempFilePath: path, explicitQuality: 84))
        let stock = try XCTUnwrap(compressImageToJPEG(image, quality: 0.6, tempFilePath: path))
        XCTAssertLessThan(compact.count, detailed.count)
        XCTAssertNotEqual(compact, stock)
        XCTAssertNotEqual(detailed, stock)
        XCTAssertEqual(UIImage(data: compact)?.size, image.size)
        XCTAssertEqual(UIImage(data: detailed)?.size, image.size)
    }
}
