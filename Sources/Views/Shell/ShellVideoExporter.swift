// SPDX-License-Identifier: AGPL-3.0-or-later
import AVFoundation
import CoreImage
import CoreTransferable
import Foundation
import PhotosUI
import UniformTypeIdentifiers

/// 从相册选录屏：PhotosPicker 的 Transferable 用 FileRepresentation 拿到**文件 URL**，
/// 而不是把整段视频 loadTransferable(type: Data.self) 读进内存。
struct ShellVideoTransferable: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let dest = FileManager.default.temporaryDirectory
                .appendingPathComponent("PostShot-Source-\(UUID().uuidString).\(ext)")
            try? FileManager.default.removeItem(at: dest)
            try FileManager.default.copyItem(at: received.file, to: dest)
            return Self(url: dest)
        }
    }
}

/// 「录屏加壳」：把相册里的录屏逐帧合成进真实机壳，导出 MP4。
///
/// 走 AVFoundation 自定义合成器（AVVideoCompositing）+ AVAssetExportSession：
/// 解码、音视频时间轴、音轨保留、H.264 编码全由系统负责，我们只在每一帧用 Core Image
/// 把画面铺进机壳屏幕挖空区、按机壳 alpha 遮罩裁掉圆角外的部分，再叠上机壳位图。
/// 不使用 AVVideoCompositionCoreAnimationTool —— 它在导出时 CALayer 坐标系与 UIView
/// 相反（需 geometryFlipped 处理），容易重演 v6/v7 的「画面整体倒置」。
enum ShellVideoExporter {

    enum ExportError: Error, LocalizedError {
        case noVideoTrack
        case cannotCreateSession
        case exportFailed
        case compositingFailed

        var errorDescription: String? {
            switch self {
            case .noVideoTrack:         return "所选文件里没有可用的视频轨道"
            case .cannotCreateSession:  return "无法创建视频导出会话"
            case .exportFailed:         return "带壳视频导出失败"
            case .compositingFailed:    return "视频帧合成失败"
            }
        }
    }

    /// 一次导出全程复用的静态资源（CI 坐标系：左下原点）。
    struct Assets {
        let shell: CIImage
        let mask: CIImage
        let canvas: CGRect
        let screenRect: CGRect
        let size: CGSize
    }

    static func makeAssets(sheet: DeviceShellRenderer.VideoFrameSheet) -> Assets {
        let height = sheet.size.height
        let r = sheet.screenRect
        // CGImage / CGContext 是左上原点，CIImage 是左下原点，这里只做一次换算。
        let ciScreen = CGRect(x: r.minX, y: height - r.maxY,
                              width: r.width, height: r.height)
        return Assets(shell: CIImage(cgImage: sheet.shell),
                      mask: CIImage(cgImage: sheet.mask),
                      canvas: CGRect(x: 0, y: 0, width: sheet.size.width, height: height),
                      screenRect: ciScreen,
                      size: sheet.size)
    }

    /// 导出到临时目录的 MP4，进度回调在主线程给出 0...1。
    static func export(sourceURL: URL, assets: Assets,
                       onProgress: @escaping (Double) -> Void) async throws -> URL {
        let asset = AVURLAsset(url: sourceURL)
        guard let track = asset.tracks(withMediaType: .video).first else {
            throw ExportError.noVideoTrack
        }
        let duration = try await asset.load(.duration)
        let composition = AVMutableVideoComposition()
        composition.customVideoCompositorClass = ShellVideoCompositor.self
        composition.renderSize = assets.size
        let fps = track.nominalFrameRate > 1 ? Int(track.nominalFrameRate.rounded()) : 30
        composition.frameDuration = CMTime(value: 1, timescale: Int32(min(60, max(15, fps))))
        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = CMTimeRange(start: .zero, duration: duration)
        instruction.layerInstructions = [AVMutableVideoCompositionLayerInstruction(assetTrack: track)]
        composition.instructions = [instruction]

        guard let session = AVAssetExportSession(asset: asset,
                                                 presetName: AVAssetExportPresetHighestQuality) else {
            throw ExportError.cannotCreateSession
        }
        session.videoComposition = composition
        // AVFoundation 实例化合成器后可通过 customVideoCompositor 取回，直接注入配置，
        // 不需要全局单例，多个导出之间也不会串配置。
        (session.customVideoCompositor as? ShellVideoCompositor)?
            .configure(assets, orientation: exifOrientation(for: track.preferredTransform))

        let output = FileManager.default.temporaryDirectory
            .appendingPathComponent("PostShot-Framed-\(UUID().uuidString).mp4")
        session.outputURL = output
        session.outputFileType = .mp4
        session.shouldOptimizeForNetworkUse = true

        let poll = Task.detached(priority: .utility) {
            while !Task.isCancelled {
                let value = Double(session.progress)
                await MainActor.run { onProgress(value) }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }
        defer { poll.cancel() }

        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<URL, Error>) in
            session.exportAsynchronously {
                switch session.status {
                case .completed:
                    continuation.resume(returning: output)
                case .failed, .cancelled:
                    continuation.resume(throwing: session.error ?? ExportError.exportFailed)
                default:
                    continuation.resume(throwing: ExportError.exportFailed)
                }
            }
        }
    }

    /// 把 AVAssetTrack.preferredTransform 映射成 CIImage 的 EXIF 方向值。
    /// iOS 屏幕录制通常是 identity(1)；四种标准旋转也都覆盖，避免横屏素材倒着放。
    private static func exifOrientation(for transform: CGAffineTransform) -> Int32 {
        let degrees = Int(round(atan2(Double(transform.b), Double(transform.a)) * 180 / .pi))
        switch ((degrees % 360) + 360) % 360 {
        case 90:  return 6   // right: 需顺时针 90°
        case 180: return 3   // down
        case 270: return 8   // left: 需逆时针 90°
        default:  return 1   // up
        }
    }
}

/// 逐帧合成器。CIImage 全程在同一坐标系里完成：缩放铺满 → 按挖空区遮罩裁剪 → 机壳叠在最上层。
@objc(PostShotShellVideoCompositor)
final class ShellVideoCompositor: NSObject, AVVideoCompositing, @unchecked Sendable {

    var sourcePixelBufferAttributes: [String: any Sendable]? {
        [kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA)]
    }
    var requiredPixelBufferAttributesForRenderContext: [String: any Sendable] {
        [kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA)]
    }

    private let lock = NSLock()
    private var assets: ShellVideoExporter.Assets?
    private var orientation: Int32 = 1
    private let ciContext = CIContext(options: [.workingColorSpace: CGColorSpaceCreateDeviceRGB()])

    func configure(_ assets: ShellVideoExporter.Assets, orientation: Int32) {
        lock.lock()
        defer { lock.unlock() }
        self.assets = assets
        self.orientation = orientation
    }

    private func snapshot() -> (ShellVideoExporter.Assets, Int32)? {
        lock.lock()
        defer { lock.unlock() }
        guard let assets else { return nil }
        return (assets, orientation)
    }

    func renderContextChanged(_ newRenderContext: AVVideoCompositionRenderContext) {
        // 只通过 request.renderContext 取像素缓冲，不额外持有上下文。
    }

    func startRequest(_ request: AVAsynchronousVideoCompositionRequest) {
        guard let (assets, orientation) = snapshot(),
              let trackID = request.sourceTrackIDs.first?.int32Value,
              let buffer = request.sourceFrame(byTrackID: trackID) else {
            request.finish(with: ShellVideoExporter.ExportError.compositingFailed)
            return
        }

        var frame = CIImage(cvPixelBuffer: buffer)
        if orientation != 1 { frame = frame.oriented(forExifOrientation: orientation) }
        let extent = frame.extent
        guard extent.width > 0, extent.height > 0 else {
            request.finish(with: ShellVideoExporter.ExportError.compositingFailed)
            return
        }

        // 与静态截图一致：居中 aspect fill 铺满一屏，机壳保持标准比例。
        let scale = max(assets.screenRect.width / extent.width,
                        assets.screenRect.height / extent.height)
        var fitted = frame.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        fitted = fitted.transformed(by: CGAffineTransform(
            translationX: assets.screenRect.midX - fitted.extent.midX,
            y: assets.screenRect.midY - fitted.extent.midY))
        fitted = fitted.cropped(to: assets.screenRect)

        // 挖空区遮罩：只保留机壳屏幕内的画面，圆角外侧与机身外四角一律透明。
        let clear = CIImage(color: CIColor(red: 0, green: 0, blue: 0, alpha: 0))
            .cropped(to: assets.canvas)
        let masked = fitted.applyingFilter("CIBlendWithAlphaMask", parameters: [
            kCIInputBackgroundImageKey: clear,
            kCIInputMaskImageKey: assets.mask,
        ]).cropped(to: assets.canvas)
        let final = assets.shell.composited(over: masked).cropped(to: assets.canvas)

        guard let output = request.renderContext.newPixelBuffer() else {
            request.finish(with: ShellVideoExporter.ExportError.compositingFailed)
            return
        }
        ciContext.render(final, to: output, bounds: assets.canvas,
                         colorSpace: CGColorSpaceCreateDeviceRGB())
        request.finish(withComposedVideoFrame: output)
    }

    func cancelAllPendingVideoCompositionRequests() {
        // 合成是同步完成的，没有挂起的任务需要取消。
    }
}
