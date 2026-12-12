// SPDX-License-Identifier: AGPL-3.0-or-later
import CoreGraphics
import ImageIO
import Foundation
import UIKit

/// 把截图合成进**真实机壳位图**。
///
/// 参考 Enlay（框住了）的思路：内置拟真机壳资源、自动匹配机型、外框随截图比例
/// 变长变短、纯白/透明底不加装饰背景。资源来自 fastlane/frameit-frames 的
/// `latest` 目录（Meta device frameset，fastlane 公开托管），PNG 带透明屏幕挖空区。
///
/// 流程：白底 → 截图贴进挖空区（圆角裁剪）→ 三段式纵向拉伸机壳叠在最上层，
/// 机壳自带的灵动岛/听筒/边框高光会自然盖在截图上。内置机壳与用户导入的 PNG
/// 走同一条尺寸推导路径。
///
/// 本文件全部是纯 CoreGraphics 函数，不接触 UIKit 绘制 API
/// （UIGraphicsImageRenderer / UIImage.draw / resizableImage 在后台任务会拖死主线程），
/// 由 ShellStudioViewModel 放到后台任务调用，主线程只接收结果。
enum DeviceShellRenderer {

    enum FitMode: String, CaseIterable, Identifiable {
        /// 长截图完整保留，机壳中段纵向拉伸，上下边框与灵动岛保持原样。
        case stretch
        /// 只取一屏，使用标准比例机壳（截图居中缩放裁切）。
        case oneScreen

        var id: String { rawValue }
        var title: String { self == .stretch ? "长图完整" : "只取一屏" }
    }

    struct Options {
        var shell: DeviceShell
        var fitMode: FitMode
        /// 用户从文件导入的机壳 PNG（带透明挖空区）；nil 时用内置真机壳。
        var customFrame: CustomDeviceFrame?
    }

    /// 用户导入的机壳资源：位图 + 自动检测出的透明屏幕挖空区（左上原点）。
    struct CustomDeviceFrame {
        let id = UUID()
        let image: CGImage
        let screenRect: CGRect
    }

    /// 输出画布总像素上限，避免极端尺寸触发 OOM。
    private static let maxCanvasPixels: CGFloat = 48_000_000

    // MARK: - Public, background-safe API

    /// 后台：从相册原始数据创建限尺寸的 CGImage，不把整图解码进内存。
    /// 上限放宽到 8192 长边，保证长截图不被下采样成糊图。
    ///
    /// `kCGImageSourceCreateThumbnailWithTransform` 必须为 true：ImageIO 的缩略图默认
    /// **不应用** EXIF/TIFF orientation，而相册里带 orientation（如 3 = 旋转 180°）的图片
    /// 在相册中由 UIKit 摆正，纯 CG 路径直接 `ctx.draw` 这些原始像素就会得到旋转 180° 的结果。
    /// 该选项把方向变换烘焙进缩略图像素，使截图与内置机壳 PNG（无 orientation）走同一套
    /// 无歧义的绘制坐标系。缺了它是「真机壳正立、屏幕内容整体倒置」的根因。
    static func decode(data: Data, maxPixel: Int = 8192) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// 后台：按资源名加载内置真机壳 PNG。
    ///
    /// 屏幕区**优先用 `DeviceShellCatalog.screenRects` 的权威元数据**：来自素材源
    /// `latest/offsets.json` 与 iPhoneMirror `apple-device-frames.json`（同批素材），
    /// 与 Apple 官方屏幕分辨率一致。运行时 alpha 检测会被灵动岛/听筒干扰，把上边界
    /// 判低约 145px，导致凭空拉伸机壳、截图下移、底部露白（v7 的「底部问题」）。
    /// 仅当元数据缺失时才回退到检测，保证用户导入 PNG 仍可用。
    static func loadBuiltInFrame(resourceName: String) -> FrameSheet? {
        // XcodeGen 可能把资源扁平复制到 bundle 根，也可能保留目录层级，逐一兜底。
        let candidates = [
            Bundle.main.url(forResource: resourceName, withExtension: "png"),
            Bundle.main.url(forResource: resourceName, withExtension: "png",
                            subdirectory: "Resources/DeviceFrames"),
            Bundle.main.url(forResource: resourceName, withExtension: "png",
                            subdirectory: "DeviceFrames"),
        ]
        guard let url = candidates.compactMap({ $0 }).first,
              let data = try? Data(contentsOf: url),
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(
                source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
        else { return nil }
        let hole: CGRect
        if let known = DeviceShellCatalog.screenRects[resourceName] {
            hole = known
        } else if let detected = detectScreenHole(in: image) {
            hole = detected
        } else {
            return nil
        }
        guard hole.width > 8, hole.height > 8,
              hole.minX >= 0, hole.minY >= 0,
              hole.maxX <= CGFloat(image.width), hole.maxY <= CGFloat(image.height)
        else { return nil }
        return FrameSheet(image: image, screenRect: hole)
    }

    /// 后台：检测导入 PNG 的透明屏幕挖空区。
    static func makeCustomFrame(from data: Data) -> CustomDeviceFrame? {
        let options: [CFString: Any] = [
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 2048,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let hole = detectScreenHole(in: image), hole.width > 8, hole.height > 8 else { return nil }
        return CustomDeviceFrame(image: image, screenRect: hole)
    }

    /// 后台：合成。返回不透明 RGB 的 CGImage，可直接交给 PhotoSaver / ImageExporter。
    static func render(screenshot: CGImage, options: Options) -> CGImage? {
        let imgW = CGFloat(screenshot.width)
        let imgH = CGFloat(screenshot.height)
        guard imgW > 0, imgH > 0 else { return nil }

        // 1) 取机壳位图与其透明挖空区（内置真机壳 or 用户导入）
        let sheet: FrameSheet
        if let custom = options.customFrame {
            sheet = FrameSheet(image: custom.image, screenRect: custom.screenRect)
        } else if let builtIn = loadBuiltInFrame(resourceName: options.shell.resourceName) {
            sheet = builtIn
        } else {
            return nil
        }
        let hole = sheet.screenRect
        guard hole.width > 0, hole.height > 0 else { return nil }

        // 2) 统一尺寸推导：把机壳按「挖空区宽度 = 截图宽度」缩放
        let k = imgW / hole.width
        let holeScreenH = hole.height * k
        let targetScreenH = options.fitMode == .stretch ? max(imgH, holeScreenH) : holeScreenH
        let stretchAmount = max(0, targetScreenH - holeScreenH)
        let frameW = CGFloat(sheet.image.width) * k
        let frameH = CGFloat(sheet.image.height) * k + stretchAmount
        let padding = max(frameW, frameH) * 0.012
        let canvas = CGSize(width: frameW + padding * 2, height: frameH + padding * 2)
        guard canvas.width > 0, canvas.height > 0,
              canvas.width < 16000, canvas.height < 16000,
              canvas.width * canvas.height <= maxCanvasPixels else { return nil }

        let deviceRect = CGRect(x: padding, y: padding, width: frameW, height: frameH)
        let screenRect = CGRect(x: padding + hole.minX * k,
                                y: padding + hole.minY * k,
                                width: imgW, height: targetScreenH)
        // 截图裁剪圆角：只需不越过真壳自身的圆角屏幕区；机壳的圆角、灵动岛由 PNG 负责。
        let screenCorner = min(max(2, frameW * 0.035),
                               min(screenRect.width, screenRect.height) * 0.12)

        // 3) 与 joshluongo/frameme 的 CompositeImage.create 同构：
        //    `CGContext(data:)` 用**默认（identity）CTM**，不做 translate/scale 翻转，
        //    白底 → 截图 → 机壳整图，最后 makeImage()。frameme 是已验证可用的带壳截图实现，
        //    它从不翻转 CTM；我们此前多翻了一次，又在 detectScreenHole 里翻回左上原点，
        //    两套坐标系反复换算，正是「机壳正立、屏幕内容倒置」反复修不好的根源。
        //    所有逻辑坐标仍是左上原点，只在绘制前统一换算成左下原点。
        let H = canvas.height
        func flipped(_ r: CGRect) -> CGRect {
            CGRect(x: r.minX, y: H - r.maxY, width: r.width, height: r.height)
        }
        guard let ctx = CGContext(data: nil, width: Int(canvas.width), height: Int(canvas.height),
                                  bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return nil }

        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(origin: .zero, size: canvas))

        ctx.saveGState()
        ctx.addPath(CGPath(roundedRect: flipped(screenRect), cornerWidth: screenCorner,
                           cornerHeight: screenCorner, transform: nil))
        ctx.clip()
        if options.fitMode == .oneScreen {
            ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
            ctx.fill(flipped(screenRect))
            // 居中缩放铺满（aspect fill），修掉旧版「1:1 不缩放导致留白/错位」。
            let scale = max(screenRect.width / imgW, screenRect.height / imgH)
            let w = imgW * scale, h = imgH * scale
            let r = CGRect(x: screenRect.midX - w / 2,
                           y: screenRect.midY - h / 2,
                           width: w, height: h)
            ctx.draw(screenshot, in: flipped(r))
        } else {
            // stretch：screenRect.width 已等于 imgW，按宽度等比绘制，绝不纵向拉伸。
            // targetScreenH = max(imgH, holeScreenH)：当截图比标准屏幕区矮时，
            // 下方由白底承接留白，而不是把整张图拉长造成文字挤压变形。
            let scale = screenRect.width / imgW
            let r = CGRect(x: screenRect.minX, y: screenRect.minY,
                           width: screenRect.width, height: imgH * scale)
            ctx.draw(screenshot, in: flipped(r))
        }
        ctx.restoreGState()

        // 先把机壳三段式拉伸成一张独立 CGImage，再像 frameme 的 clipImage 那样
        // 用同一个 ctx.draw 叠到主画布上：两张图走完全相同的绘制路径，方向必然一致。
        if let stretched = makeStretchedFrame(sheet: sheet, k: k,
                                              stretchAmount: stretchAmount, hole: hole) {
            ctx.draw(stretched, in: flipped(deviceRect))
        }
        return ctx.makeImage()
    }

    /// 把机壳 PNG 三段式纵向拉伸成一张独立 CGImage。
    ///
    /// 与 frameme 的 `clipImage` 同构：identity CTM + `clip(to:)` + `draw(整图)` + `makeImage()`，
    /// **不做任何 translate/scale**。靠 `ctx.draw(image, in: rect)` 的 rect 表达
    /// 「图像源 y(0 在图像顶部) → 目标 Y」的仿射映射：`Y = rect.maxY - y * rect.height/sh`。
    /// 三段各自解出 rect，即可得到上/下 cap 原样、中段拉伸的整张机壳。
    private static func makeStretchedFrame(sheet: FrameSheet, k: CGFloat,
                                           stretchAmount: CGFloat, hole: CGRect) -> CGImage? {
        let sw = CGFloat(sheet.image.width), sh = CGFloat(sheet.image.height)
        let topCap = min(sh * 0.45, hole.minY + hole.height * 0.075)
        let bottomCap = min(sh * 0.45, sh - hole.maxY + 2)
        let midH = max(1, sh - topCap - bottomCap)
        let topH = topCap * k
        let bottomH = bottomCap * k
        let midTargetH = midH * k + stretchAmount
        let frameW = max(1, Int((sw * k).rounded()))
        let frameH = max(1, Int((sh * k + stretchAmount).rounded()))
        guard let ctx = CGContext(data: nil, width: frameW, height: frameH,
                                  bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        let W = CGFloat(frameW), FH = CGFloat(frameH)

        // 三段裁剪区（左下原点，从下到上）：bottom + mid + top = FH
        let bottomClip = CGRect(x: 0, y: 0, width: W, height: bottomH)
        let midClip = CGRect(x: 0, y: bottomH, width: W, height: midTargetH)
        let topClip = CGRect(x: 0, y: bottomH + midTargetH, width: W, height: topH)

        // ① 上段：源 y∈[0, topCap] → Y∈[FH-topH, FH]，映射 Y = FH - y*k。
        drawBand(ctx, sheet.image, clip: topClip,
                 rect: CGRect(x: 0, y: FH - sh * k, width: W, height: sh * k))

        // ② 中段：源 y∈[topCap, topCap+midH] → Y∈[bottomH, bottomH+midTargetH]。
        let midSlope = midTargetH / midH
        let midRectH = sh * midSlope
        let midMaxY = bottomH + (topCap + midH) * midSlope
        drawBand(ctx, sheet.image, clip: midClip,
                 rect: CGRect(x: 0, y: midMaxY - midRectH, width: W, height: midRectH))

        // ③ 下段：源 y∈[sh-bottomCap, sh] → Y∈[0, bottomH]，映射 Y = (sh-y)*k。
        drawBand(ctx, sheet.image, clip: bottomClip,
                 rect: CGRect(x: 0, y: 0, width: W, height: sh * k))
        return ctx.makeImage()
    }

    private static func drawBand(_ ctx: CGContext, _ image: CGImage,
                                 clip: CGRect, rect: CGRect) {
        guard clip.width > 0, clip.height > 0, rect.width > 0, rect.height > 0 else { return }
        ctx.saveGState()
        ctx.clip(to: clip)
        ctx.draw(image, in: rect)
        ctx.restoreGState()
    }

    // MARK: - Frame sheet

    struct FrameSheet {
        let image: CGImage
        /// 透明屏幕挖空区，左上原点（与 CGImage.cropping 坐标一致）。
        let screenRect: CGRect
    }

    // MARK: - Hole detection

    /// 从中心向外扩展，找 alpha 接近 0 的最大内接矩形（屏幕挖空区）。
    /// 与 ipekdk/frameme 的「中心像素四向扩散」同思路，额外用行采样避开灵动岛/听筒
    /// 等屏幕内的不透明装饰，否则会把挖空区上边界判低。
    ///
    /// 注意：绘制到 `CGContext(data:)` 后其位图原点在左下，所以最终 y 需翻转成左上原点。
    private static func detectScreenHole(in image: CGImage) -> CGRect? {
        let w = image.width, h = image.height
        guard w > 16, h > 16 else { return nil }
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let data = ctx.data else { return nil }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: CGFloat(w), height: CGFloat(h)))
        let pixels = data.assumingMemoryBound(to: UInt8.self)
        let bpr = ctx.bytesPerRow
        func isClear(_ x: Int, _ y: Int) -> Bool {
            pixels[y * bpr + x * 4 + 3] < 12
        }
        let cx = w / 2, cy = h / 2
        guard isClear(cx, cy) else { return nil }

        var left = cx, right = cx, top = cy, bottom = cy
        while left > 0, isClear(left - 1, cy) { left -= 1 }
        while right < w - 1, isClear(right + 1, cy) { right += 1 }
        func rowClear(_ y: Int) -> Bool {
            let step = max(1, (right - left) / 64)
            var checked = 0, clear = 0
            var x = left
            while x <= right {
                checked += 1
                if isClear(x, y) { clear += 1 }
                x += step
            }
            // 阈值放到 2/3（原 3/4）：灵动岛/听筒约占屏幕宽度 30%，
            // 原阈值会在那一行提前停止，把屏幕上边界判低约 145px。
            // 采样范围已限定在 left...right（屏幕区内），边框不会进入统计。
            return checked > 0 && clear * 3 >= checked * 2
        }
        while top > 0, rowClear(top - 1) { top -= 1 }
        while bottom < h - 1, rowClear(bottom + 1) { bottom += 1 }
        let width = right - left + 1
        let height = bottom - top + 1
        guard CGFloat(width) < CGFloat(w) * 0.98,
              CGFloat(height) < CGFloat(h) * 0.98 else { return nil }
        // 左下原点 → 左上原点
        let flippedY = CGFloat(h) - CGFloat(bottom) - 1
        return CGRect(x: CGFloat(left), y: flippedY,
                      width: CGFloat(width), height: CGFloat(height))
    }
}
