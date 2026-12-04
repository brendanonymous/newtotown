#!/usr/bin/env swift
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Derive a color variant of the approved raster artwork, without redrawing,
// moving, masking, or resampling any geometry at the source resolution.
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let masters = root.appendingPathComponent("Design/Brand")
let output = masters.appendingPathComponent("Women")
let appOutput = root.appendingPathComponent("App/Assets.xcassets/BrandLogoWomen.imageset")
let manager = FileManager.default
try manager.createDirectory(at: output, withIntermediateDirectories: true)
try manager.createDirectory(at: appOutput, withIntermediateDirectories: true)

struct Template: Decodable { let colors: Colors }
struct Colors: Decodable { let primary: [String]; let background: [String] }
let template = try JSONDecoder().decode(Template.self, from: Data(contentsOf: root.appendingPathComponent(
    "Sources/NewToTownCore/Branding/Templates/Women/theme.json")))

func rgb(_ hex: String) -> [Double] {
    guard hex.count == 6, let value = Int(hex, radix: 16) else { fatalError("Invalid palette hex: \(hex)") }
    return [Double((value >> 16) & 255), Double((value >> 8) & 255), Double(value & 255)]
}
let sourceTile = rgb("B5BEA6"), sourceLetter = rgb("FBF8F4")
let plum = rgb(template.colors.primary[0]), linen = rgb(template.colors.background[0])

struct Palette {
    let tile: [Double]
    let letter: [Double]
    var scale: [Double] { (0..<3).map { (tile[$0] - letter[$0]) / (sourceTile[$0] - sourceLetter[$0]) } }
    func map(_ source: [Double]) -> [Double] {
        let multiplier = scale
        return (0..<3).map { min(255, max(0, letter[$0] + (source[$0] - sourceLetter[$0]) * multiplier[$0])) }
    }
}
let primary = Palette(tile: plum, letter: linen)
let inverse = Palette(tile: linen, letter: plum)

func export(_ sourceName: String, size: Int, opaque: Bool, palette: Palette, to destinationURL: URL) {
    guard let source = CGImageSourceCreateWithURL(masters.appendingPathComponent(sourceName) as CFURL, nil),
        let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: size,
        ] as CFDictionary) else { fatalError("Cannot load \(sourceName)") }
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let bitmap = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
        bytesPerRow: size * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
        let storage = bitmap.data else { fatalError("Cannot allocate export") }
    bitmap.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
    let pixels = storage.assumingMemoryBound(to: UInt8.self)
    let scale = palette.scale
    for offset in stride(from: 0, to: size * size * 4, by: 4) {
        let alpha = Double(pixels[offset + 3]) / 255
        guard alpha > 0 else { continue }
        for channel in 0..<3 {
            let value = Double(pixels[offset + channel]) / alpha
            let mapped = min(255, max(0, palette.letter[channel] + (value - sourceLetter[channel]) * scale[channel]))
            pixels[offset + channel] = UInt8((mapped * alpha).rounded())
        }
        // Alpha stays byte-for-byte unchanged, including antialiased tile edges.
    }
    // App Store exports omit the alpha channel; rounded logos retain it.
    guard let exportBitmap = opaque ? CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
        bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) : bitmap,
        let mappedImage = bitmap.makeImage() else { fatalError("Cannot create export image") }
    if opaque { exportBitmap.draw(mappedImage, in: CGRect(x: 0, y: 0, width: size, height: size)) }
    guard let result = exportBitmap.makeImage(), let destination = CGImageDestinationCreateWithURL(
        destinationURL as CFURL, UTType.png.identifier as CFString, 1, nil) else { fatalError("Cannot save export") }
    CGImageDestinationAddImage(destination, result, nil)
    guard CGImageDestinationFinalize(destination) else { fatalError("Cannot finish export") }
    print("Exported \(destinationURL.lastPathComponent) (\(size)px)")
}

// Recolor only existing SVG color tokens. Both path data and tile geometry are unchanged.
func vector(_ name: String, palette: Palette, to filename: String) throws {
    let original = try String(contentsOf: masters.appendingPathComponent(name), encoding: .utf8)
    let expression = try NSRegularExpression(pattern: "#[0-9A-Fa-f]{6}")
    var result = original
    for match in expression.matches(in: original, range: NSRange(original.startIndex..., in: original)).reversed() {
        let range = Range(match.range, in: result)!
        let old = String(result[range].dropFirst())
        let mapped = palette.map(rgb(old)).map { Int($0.rounded()) }
        result.replaceSubrange(range, with: String(format: "#%02X%02X%02X", mapped[0], mapped[1], mapped[2]))
    }
    try result.write(to: output.appendingPathComponent(filename), atomically: true, encoding: .utf8)
}

for (label, palette) in [("Plum", primary), ("Linen", inverse)] {
    try vector("NewToTown_Corrected_Editable_Vector_Square.svg", palette: palette,
        to: "NewToTown_Women_\(label)_Square.svg")
    try vector("NewToTown_Corrected_Editable_Vector_Rounded.svg", palette: palette,
        to: "NewToTown_Women_\(label)_Rounded.svg")
    for size in [1024, 8192] {
        export("NewToTown_iOS_Square_8192px.png", size: size, opaque: true, palette: palette,
            to: output.appendingPathComponent("NewToTown_Women_\(label)_Square_\(size)px.png"))
        export("NewToTown_Rounded_Transparent_8192px.png", size: size, opaque: false, palette: palette,
            to: output.appendingPathComponent("NewToTown_Women_\(label)_Rounded_\(size)px.png"))
    }
}
try Data(contentsOf: output.appendingPathComponent("NewToTown_Women_Plum_Rounded_1024px.png"))
    .write(to: appOutput.appendingPathComponent("BrandLogoWomen.png"), options: .atomic)
try """
{
  "images": [{ "filename": "BrandLogoWomen.png", "idiom": "universal" }],
  "info": { "author": "xcode", "version": 1 }
}
""".write(to: appOutput.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
