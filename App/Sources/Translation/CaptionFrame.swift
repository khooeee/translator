import CoreMedia
import UIKit

/// Renders compact captions into a reusable pixel buffer for Picture in Picture.
@MainActor
struct CaptionFrame {
    static let aspectRatio: CGFloat = CGFloat(width) / CGFloat(height)

    private static let width = 640
    private static let height = 360

    private let pixels: CVPixelBuffer
    private let format: CMVideoFormatDescription

    init?(content: Content) {
        let attributes = [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary
        var pixels: CVPixelBuffer?
        guard CVPixelBufferCreate(kCFAllocatorDefault, Self.width, Self.height, kCVPixelFormatType_32BGRA, attributes, &pixels) == kCVReturnSuccess,
              let pixels, Self.draw(content, in: pixels) else { return nil }
        var format: CMVideoFormatDescription?
        guard CMVideoFormatDescriptionCreateForImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: pixels,
                                                            formatDescriptionOut: &format) == noErr,
              let format else { return nil }
        self.pixels = pixels
        self.format = format
    }

    func makeSampleBuffer() -> CMSampleBuffer? {
        // An unsynchronized display layer presents timestamps on the host clock.
        var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 4),
                                        presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()),
                                        decodeTimeStamp: .invalid)
        var sample: CMSampleBuffer?
        guard CMSampleBufferCreateReadyWithImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: pixels,
                                                       formatDescription: format, sampleTiming: &timing,
                                                       sampleBufferOut: &sample) == noErr, let sample else { return nil }
        // Each frame is a live snapshot. A newer caption can replace a queued frame.
        if let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: true),
           let entry = CFArrayGetValueAtIndex(attachments, 0) {
            let dictionary = Unmanaged<CFMutableDictionary>.fromOpaque(entry).takeUnretainedValue()
            CFDictionarySetValue(dictionary, Unmanaged.passUnretained(kCMSampleAttachmentKey_DisplayImmediately).toOpaque(),
                                 Unmanaged.passUnretained(kCFBooleanTrue).toOpaque())
        }
        return sample
    }

    private static func draw(_ content: Content, in pixels: CVPixelBuffer) -> Bool {
        guard CVPixelBufferLockBaseAddress(pixels, []) == kCVReturnSuccess else { return false }
        defer { CVPixelBufferUnlockBaseAddress(pixels, []) }
        let bitmap = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let context = CGContext(data: CVPixelBufferGetBaseAddress(pixels), width: width, height: height,
                                      bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(pixels),
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: bitmap) else { return false }
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1, y: -1)
        UIGraphicsPushContext(context)
        defer { UIGraphicsPopContext() }

        TranslationTheme.canvas.setFill()
        UIRectFill(CGRect(x: 0, y: 0, width: width, height: height))
        CaptionFrameLayout(content: content).draw(in: CGRect(x: 0, y: 0, width: width, height: height))
        return true
    }
}
