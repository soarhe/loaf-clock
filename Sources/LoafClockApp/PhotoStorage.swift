import Foundation
#if canImport(ImageIO)
import ImageIO
#endif
#if canImport(UIKit)
import UIKit
#endif

/// 本地照片存储（使用 ImageIO 降采样，避免 48MP 原图在主线程解码触发高内存峰值）
public enum PhotoStorage {
    private static var photosDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = docs.appendingPathComponent("LoafClockPhotos", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    public static func fileURL(for filename: String) -> URL {
        photosDirectory.appendingPathComponent(filename)
    }

    /// 在后台线程用 ImageIO 降采样至最大长边 1400px 并编码为 JPEG；解码失败返回 nil，绝不将非法原始字节伪装为 .jpg
    public static func savePhotoAsync(data: Data, maxPixelSize: Int = 1400) async -> String? {
        await Task.detached(priority: .userInitiated) {
            savePhotoSync(data: data, maxPixelSize: maxPixelSize)
        }.value
    }

    public static func savePhotoSync(data: Data, maxPixelSize: Int = 1400) -> String? {
        #if canImport(UIKit) && canImport(ImageIO)
        guard let cgImage = downsampledCGImage(from: data, maxPixelSize: maxPixelSize) else {
            return nil
        }
        let image = UIImage(cgImage: cgImage)
        guard let jpeg = image.jpegData(compressionQuality: 0.78) else {
            return nil
        }
        let filename = "\(UUID().uuidString).jpg"
        let url = fileURL(for: filename)
        do {
            try jpeg.write(to: url, options: .atomic)
            return filename
        } catch {
            return nil
        }
        #else
        return nil
        #endif
    }

    public static func deletePhoto(filename: String?) {
        guard let filename, !filename.isEmpty else { return }
        try? FileManager.default.removeItem(at: fileURL(for: filename))
    }

    #if canImport(UIKit) && canImport(ImageIO)
    /// 供列表/对比卡片按显示尺寸降采样加载缩略图（避免直接全尺寸解码）
    public static func loadThumbnail(for filename: String?, maxPixelSize: Int = 360) -> UIImage? {
        guard let filename, !filename.isEmpty else { return nil }
        let url = fileURL(for: filename)
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions as CFDictionary) else {
            return nil
        }
        let thumbOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }

    private static func downsampledCGImage(from data: Data, maxPixelSize: Int) -> CGImage? {
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions as CFDictionary) else {
            return nil
        }
        let thumbOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions as CFDictionary)
    }
    #endif
}
