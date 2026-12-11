// SPDX-License-Identifier: AGPL-3.0-or-later
import CoreGraphics
import ImageIO
import Foundation
import UIKit

/// 把截图合成进设备外壳。
///
/// 架构参考 fastlane/frameit-frames、appshot-studio：先有带透明「屏幕挖空区」的机壳
/// 位图，再把截图贴进挖空区下层，最后叠机壳；内置机壳与导入的 PNG 走同一条尺寸推导
/// 路径，机壳中段按截图高度做纵向拉伸以保留长截图。
///
/// 本文件全部是纯 CoreGraphics 函数，不接触 UIKit 的绘制 API（UIGraphicsImageRenderer /
/// UIImage.draw / resizableImage 在后台任务里会触发 UIKit 内部状态与缓存，可能拖死主线程），
/// 由 ShellStudioViewModel 放到后台任务调用，主线程只接收结果。
enum DeviceShellRenderer {

    enum FitMode: String, CaseIterable, Identifiable {
        /// 长截图完整保留，机壳中段纵向拉伸，灵动岛与上下边框保持原样。
        case stretch
        /// 只取顶部一屏，使用标准比例机壳。
        case oneScreen

        var id: String { rawValue }
        var title: String { self == .stretch ? "长图完整" : "只取一屏" }
    }

    struct Options {
        var shell: DeviceShell
        var finish: DeviceShellCatalog.ShellFinish
        var fitMode: FitMode
        /// 用户从文件导入的机壳 PNG（带透明挖空区）；nil 时用内置自绘机壳。
        var customFrame: CustomDeviceFrame?
    }

    /// 用户导入的机壳资源：位图 + 自动检测出的透明屏幕挖空区（位图坐标系，左上原点）。
    struct CustomDeviceFrame {
        let id = UUID()
        let image: CGImage
        let screenRect: CGRect
    }

    /// 输出画布总像素上限，避免极端尺寸触发 OOM。
    private static let maxCanvasPixels: CGFloat = 48_000_000

    // MARK: - Public, background-safe API

    /// 后台：从相册原始数据创建限尺寸的 CGImage，不把整图解码进内存。
    static func decode(data: Data, maxPixel: Int = 3200) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// 后台：检测导入 PNG 的透明屏幕挖空区。
    static func makeCustomFrame(from data: Data) -> CustomDeviceFrame? {
        let options: [CFString: Any] = [
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailFromImageAlways: true,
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

        // 1) 取机壳位图与其挖空区
        let sheet: FrameSheet
        if let custom = options.customFrame {
            sheet = FrameSheet(image: custom.image, screenRect: custom.screenRect)
        } else if let drawn = makeDrawnFrame(screenW: imgW, shell: options.shell,
                                             finish: options.finish) {
            sheet = drawn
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
        let sheetCorner = max(2, options.shell.family.cornerRatio * frameW - hole.minX * k * 0.75)
        let screenCorner = min(sheetCorner, min(screenRect.width, screenRect.height) * 0.25)

        // 3) 纯 CG 画布（左上原点）→ 白底 → 截图 → 三段式拉伸机壳
        guard let ctx = CGContext(data: nil, width: Int(canvas.width), height: Int(canvas.height),
                                  bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return nil }
        ctx.translateBy(x: 0, y: canvas.height)
        ctx.scaleBy(x: 1, y: -1)

        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(origin: .zero, size: canvas))

        ctx.saveGState()
        ctx.addPath(CGPath(roundedRect: screenRect, cornerWidth: screenCorner,
                           cornerHeight: screenCorner, transform: nil))
        ctx.clip()
        if options.fitMode == .oneScreen {
            ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
            ctx.fill(screenRect)
            let scale = max(screenRect.width / imgW, screenRect.height / imgH)
            let w = imgW * scale, h = imgH * scale
            ctx.draw(screenshot, in: CGRect(x: screenRect.midX - w / 2,
                                            y: screenRect.midY - h / 2,
                                            width: w, height: h))
        } else {
            // stretch：screenRect 已按截图高度推导，1:1 铺满，不裁不缩。
            ctx.draw(screenshot, in: screenRect)
        }
        ctx.restoreGState()

        drawStretchedFrame(ctx, sheet: sheet, deviceRect: deviceRect, k: k,
                           stretchAmount: stretchAmount, hole: hole)
        return ctx.makeImage()
    }

    /// 机壳中段纵向拉伸，上下 cap 原样；全部用 CGImage.cropping + CGContext.draw，
    /// 不依赖 UIImage.resizableImage（后者在后台线程会走 UIKit 图像缓存）。
    private static func drawStretchedFrame(
        _ ctx: CGContext, sheet: FrameSheet, deviceRect: CGRect,
        k: CGFloat, stretchAmount: CGFloat, hole: CGRect
    ) {
        let sw = CGFloat(sheet.image.width), sh = CGFloat(sheet.image.height)
        let topCap = min(sh * 0.45, hole.minY + hole.height * 0.075)
        let bottomCap = min(sh * 0.45, sh - hole.maxY + 2)
        let midH = max(1, sh - topCap - bottomCap)
        let topH = topCap * k
        let bottomH = bottomCap * k
        let midTargetH = midH * k + stretchAmount

        if topCap >= 1,
           let top = sheet.image.cropping(to: CGRect(x: 0, y: 0, width: sw, height: topCap)) {
            ctx.draw(top, in: CGRect(x: deviceRect.minX, y: deviceRect.minY,
                                     width: deviceRect.width, height: topH))
        }
        if let mid = sheet.image.cropping(to: CGRect(x: 0, y: topCap, width: sw, height: midH)) {
            ctx.draw(mid, in: CGRect(x: deviceRect.minX, y: deviceRect.minY + topH,
                                     width: deviceRect.width, height: midTargetH))
        }
        if bottomCap >= 1,
           let bottom = sheet.image.cropping(to: CGRect(x: 0, y: sh - bottomCap,
                                                        width: sw, height: bottomCap)) {
            ctx.draw(bottom, in: CGRect(x: deviceRect.minX, y: deviceRect.maxY - bottomH,
                                        width: deviceRect.width, height: bottomH))
        }
    }

    // MARK: - Frame sheet generation

    private struct FrameSheet {
        let image: CGImage
        let screenRect: CGRect
    }

    /// 生成「标准一屏」内置机壳位图：RGBA、屏幕区透明、其余为机身/边框/灵动岛/侧键。
    private static func makeDrawnFrame(
        screenW: CGFloat, shell: DeviceShell,
        finish: DeviceShellCatalog.ShellFinish
    ) -> FrameSheet? {
        let family = shell.family
        let screenH = screenW / max(shell.aspectRatio, 0.1)
        let side = screenW * family.sideBezelRatio
        let vertical = family.verticalBezelOfHeight > 0
            ? screenH * family.verticalBezelOfHeight
            : screenW * family.verticalBezelRatio
        let frameW = screenW + side * 2
        let frameH = screenH + vertical * 2
        guard frameW > 0, frameH > 0, frameW < 8000, frameH < 8000 else { return nil }

        let rect = CGRect(x: 0, y: 0, width: frameW, height: frameH)
        let screenRect = CGRect(x: side, y: vertical, width: screenW, height: screenH)
        let corner = frameW * family.cornerRatio
        let screenCorner = max(2, corner - side * 0.75)

        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(data: nil, width: Int(frameW), height: Int(frameH),
                                  bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        ctx.translateBy(x: 0, y: frameH)
        ctx.scaleBy(x: 1, y: -1)
        ctx.clear(rect)

        // 机身渐变
        ctx.saveGState()
        ctx.addPath(CGPath(roundedRect: rect, cornerWidth: corner,
                           cornerHeight: corner, transform: nil))
        ctx.clip()
        let colors = [finish.frameTop.cgColor, finish.frameBottom.cgColor] as CFArray
        if let gradient = CGGradient(colorsSpace: cs, colors: colors, locations: [0, 1]) {
            ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 0),
                                   end: CGPoint(x: frameW, y: frameH), options: [])
        } else {
            ctx.setFillColor(finish.frameBottom.cgColor)
            ctx.fill(rect)
        }
        ctx.restoreGState()

        // 屏幕黑边（挖空区外一圈）
        let bezelInset = side * 0.16
        ctx.setFillColor(CGColor(red: 0.035, green: 0.035, blue: 0.035, alpha: 1))
        ctx.addPath(CGPath(roundedRect: screenRect.insetBy(dx: -bezelInset, dy: -bezelInset),
                           cornerWidth: screenCorner + bezelInset * 0.6,
                           cornerHeight: screenCorner + bezelInset * 0.6, transform: nil))
        ctx.fillPath()

        // 挖空：屏幕区设为全透明
        ctx.saveGState()
        ctx.addPath(CGPath(roundedRect: screenRect, cornerWidth: screenCorner,
                           cornerHeight: screenCorner, transform: nil))
        ctx.clip()
        ctx.clear(screenRect.insetBy(dx: -1, dy: -1))
        ctx.restoreGState()

        // 顶部特征（灵动岛 / 刘海）
        let black = CGColor(red: 0, green: 0, blue: 0, alpha: 1)
        switch family.topFeature {
        case .island:
            let w = screenW * 0.31, h = screenH * 0.026
            ctx.setFillColor(black)
            let r = CGRect(x: screenRect.midX - w / 2,
                           y: screenRect.minY + screenH * 0.011, width: w, height: h)
            ctx.addPath(CGPath(roundedRect: r, cornerWidth: h / 2,
                               cornerHeight: h / 2, transform: nil))
            ctx.fillPath()
        case .notch:
            let w = screenW * 0.46, h = screenH * 0.037
            ctx.setFillColor(black)
            let r = CGRect(x: screenRect.midX - w / 2, y: screenRect.minY, width: w, height: h)
            ctx.addPath(CGPath(roundedRect: r, cornerWidth: h * 0.4,
                               cornerHeight: h * 0.4, transform: nil))
            ctx.fillPath()
        case .none:
            break
        }

        if family.hasHomeButton {
            let d = min(screenW * 0.085, vertical * 0.52)
            if d > 2 {
                let r = CGRect(x: rect.midX - d / 2,
                               y: screenRect.maxY + (vertical - d) / 2, width: d, height: d)
                ctx.setFillColor(finish.frameBottom.withAlphaComponent(0.9).cgColor)
                ctx.addPath(CGPath(ellipseIn: r, transform: nil))
                ctx.fillPath()
            }
        }

        if family == .islandPhone || family == .foldablePhone
            || family == .notchPhone || family == .modernPad {
            let w = max(1.5, side * 0.34)
            ctx.setFillColor(finish.rail.cgColor)
            let baseY = screenRect.minY + screenH * 0.16
            ctx.fill(CGRect(x: -w * 0.35, y: baseY, width: w, height: screenH * 0.045))
            ctx.fill(CGRect(x: -w * 0.35, y: baseY + screenH * 0.075, width: w, height: screenH * 0.085))
            ctx.fill(CGRect(x: -w * 0.35, y: baseY + screenH * 0.175, width: w, height: screenH * 0.085))
            ctx.fill(CGRect(x: frameW - w * 0.65, y: screenRect.minY + screenH * 0.13,
                            width: w, height: screenH * 0.10))
        }

        let inset = max(1, side * 0.14)
        ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.26))
        ctx.setLineWidth(max(1, side * 0.07))
        ctx.addPath(CGPath(roundedRect: rect.insetBy(dx: inset, dy: inset),
                           cornerWidth: max(0, corner - inset * 0.5),
                           cornerHeight: max(0, corner - inset * 0.5), transform: nil))
        ctx.strokePath()

        guard let cgImage = ctx.makeImage() else { return nil }
        return FrameSheet(image: cgImage, screenRect: screenRect)
    }

    // MARK: - Hole detection

    /// 从中心向外扩展，找 alpha 接近 0 的最大内接矩形（屏幕挖空区）。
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
            return checked > 0 && clear * 4 >= checked * 3
        }
        while top > 0, rowClear(top - 1) { top -= 1 }
        while bottom < h - 1, rowClear(bottom + 1) { bottom += 1 }
        let width = right - left + 1
        let height = bottom - top + 1
        guard CGFloat(width) < CGFloat(w) * 0.98,
              CGFloat(height) < CGFloat(h) * 0.98 else { return nil }
        let flippedY = CGFloat(h) - CGFloat(bottom) - 1
        return CGRect(x: CGFloat(left), y: flippedY,
                      width: CGFloat(width), height: CGFloat(height))
    }
}
