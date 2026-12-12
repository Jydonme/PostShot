// SPDX-License-Identifier: AGPL-3.0-or-later
import CoreGraphics
import ImageIO
import Foundation
import UIKit

/// 把截图合成进**真实机壳位图**。
///
/// 参考 Enlay（框住了）的思路：内置拟真机壳资源、自动匹配机型、透明底不加装饰背景。
/// 资源来自 fastlane/frameit-frames 的 `latest` 目录（Meta device frameset，fastlane
/// 公开托管），PNG 带透明屏幕挖空区。v12 起机壳始终保持标准比例，不再随截图拉长。
///
/// 流程：透明底 → 截图完整画入屏幕区 → 按机壳 alpha **逐像素让位**（只在屏幕挖空区内保留、
/// 边缘渐隐）→ 等比缩放机壳叠在最上层。机壳之外保持全透明，导出 PNG 时保留 alpha。
///
/// 本文件全部是纯 CoreGraphics 函数，不接触 UIKit 绘制 API
/// （UIGraphicsImageRenderer / UIImage.draw / resizableImage 在后台任务会拖死主线程），
/// 由 ShellStudioViewModel 放到后台任务调用，主线程只接收结果。
enum DeviceShellRenderer {

    enum FitMode: String, CaseIterable, Identifiable {
        /// 只取一屏：使用标准比例机壳，截图居中缩放铺满（aspect fill）。
        /// v12 起移除「长图完整」——纵向拉伸机壳会让边框与机身比例失真，不再提供该选项。
        case oneScreen

        var id: String { rawValue }
        var title: String { "只取一屏" }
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

    // MARK: - 录屏加壳用资源（只生成一次，逐帧复用）

    /// 视频合成需要一张固定尺寸的机壳位图和一张同尺寸的「挖空区遮罩」，
    /// 每帧只替换屏幕区内容，因此不能走 render()（它按截图宽度动态缩放画布）。
    struct VideoFrameSheet {
        /// 缩放后的机壳 PNG（挖空区透明、机身不透明）
        let shell: CGImage
        /// RGB 恒 0、alpha = 挖空区保留系数的遮罩（挖空区内 255，机壳实体/机身外 0）
        let mask: CGImage
        /// 输出画布尺寸（偶数，H.264 要求）
        let size: CGSize
        /// 屏幕挖空区，左上原点、画布像素坐标
        let screenRect: CGRect
    }

    /// 后台：按目标宽度把内置/自定义机壳缩放成视频画布，并派生挖空区遮罩。
    /// 遮罩沿用 makeCoverage 的边界 flood fill，保证机身外四角不被误当作屏幕区。
    static func makeVideoFrameSheet(shell: DeviceShell,
                                    customFrame: CustomDeviceFrame?,
                                    targetWidth: CGFloat = 1080) -> VideoFrameSheet? {
        let base: FrameSheet
        if let custom = customFrame {
            base = FrameSheet(image: custom.image, screenRect: custom.screenRect)
        } else if let builtIn = loadBuiltInFrame(resourceName: shell.resourceName) {
            base = builtIn
        } else {
            return nil
        }
        let sw = CGFloat(base.image.width), sh = CGFloat(base.image.height)
        let k = min(1, targetWidth / sw)
        var width = Int((sw * k).rounded()), height = Int((sh * k).rounded())
        width -= width % 2
        height -= height % 2
        guard width > 16, height > 16 else { return nil }
        guard let ctx = CGContext(data: nil, width: width, height: height,
                                  bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        // 与 render() 同一套 identity-CTM 绘制路径：整张机壳铺满画布，方向不再二次换算。
        ctx.draw(base.image, in: CGRect(x: 0, y: 0, width: CGFloat(width), height: CGFloat(height)))
        guard let shellImage = ctx.makeImage() else { return nil }
        let coverage = makeCoverage(from: ctx, width: width, height: height)
        guard coverage.count >= width * height,
              let maskCtx = CGContext(data: nil, width: width, height: height,
                                      bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let maskData = maskCtx.data else { return nil }
        let pixels = maskData.assumingMemoryBound(to: UInt8.self)
        let bpr = maskCtx.bytesPerRow
        // coverage 的行序与 CGContext(data:) 的左下第一行一致，直接写入 maskCtx.data 即天然对齐。
        for y in 0..<height {
            for x in 0..<width {
                let i = y * bpr + x * 4
                pixels[i] = 0
                pixels[i + 1] = 0
                pixels[i + 2] = 0
                pixels[i + 3] = coverage[y * width + x]
            }
        }
        guard let maskImage = maskCtx.makeImage() else { return nil }
        let kx = CGFloat(width) / sw, ky = CGFloat(height) / sh
        let rect = CGRect(x: base.screenRect.minX * kx, y: base.screenRect.minY * ky,
                          width: base.screenRect.width * kx,
                          height: base.screenRect.height * ky)
        return VideoFrameSheet(shell: shellImage, mask: maskImage,
                               size: CGSize(width: width, height: height), screenRect: rect)
    }

    /// 后台：合成。返回**带 alpha 通道**的 CGImage，机壳轮廓之外全透明。
    /// ImageExporter 的 PNG 分支与 PhotoSaver 都走 `UIImage.pngData()`，会原样保留透明度。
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
        // v12：只保留标准比例机壳，机壳中段不再随截图高度纵向拉伸。
        let targetScreenH = holeScreenH
        let stretchAmount: CGFloat = 0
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
        // 截图不再用「估算圆角半径」裁剪：真机壳屏幕圆角半径约 100+px，
        // 旧版 screenCorner 只有 frameW*0.035 ≈ 50px，直角截图会溢出挖空区圆角，
        // 四角因此出现方块与白楔形。改用机壳 alpha 反相遮罩逐像素裁剪。

        // 3) 与 joshluongo/frameme 的 CompositeImage.create 同构：
        //    `CGContext(data:)` 用**默认（identity）CTM**，不做 translate/scale 翻转，
        //    透明底 → 截图完整画入 → 按机壳 alpha 让位 → 机壳整图，最后 makeImage()。frameme 是已验证可用的带壳截图实现，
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
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        // CGContext(data: nil) 的缓冲区已清零为全透明，**绝不再填白底**。
        // 旧版 noneSkipLast（无 alpha 通道）+ 白色 fill 有两宗罪：
        //   ① 机壳四角之外变成白方块/白背景；
        //   ② 机壳 PNG 的透明像素被 source-over 合成到白底，圆角边缘发白、无法融合。

        // 先生成拉伸机壳及其「截图保留系数」缓冲，两者来自同一份像素，天然对齐。
        guard let stretched = makeStretchedFrame(sheet: sheet, k: k,
                                                 stretchAmount: stretchAmount, hole: hole)
        else { return nil }

        // v9 曾用 ctx.clip(to:mask:) + CGImage(maskWidth:) 做裁剪，装机后屏幕内容几乎全被裁掉，
        // 只剩机壳细轮廓与底部一小条颜色 —— 该 API 的 sample 语义（值大=可绘制还是被裁掉）
        // 与 rect 映射方向不能靠推理定死。v10 改用**确定性的像素级让位**，不依赖任何 mask API。
        // 屏幕区先铺黑底，避免截图比例不同时露出透明缝；随后居中缩放铺满（aspect fill），
        // 修掉旧版「1:1 不缩放导致留白/错位」。最终只有屏幕挖空区内的像素会被保留。
        ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        ctx.fill(flipped(screenRect))
        let scale = max(screenRect.width / imgW, screenRect.height / imgH)
        let w = imgW * scale, h = imgH * scale
        let r = CGRect(x: screenRect.midX - w / 2,
                       y: screenRect.midY - h / 2,
                       width: w, height: h)
        ctx.draw(screenshot, in: flipped(r))
        applyFrameCoverage(to: ctx, canvas: canvas, padding: padding,
                           screenClip: flipped(screenRect),
                           frameSize: (stretched.frame.width, stretched.frame.height),
                           coverage: stretched.coverage)

        // 机壳与截图走同一个 ctx.draw 路径，方向必然一致；透明画布保留机壳外的 alpha。
        ctx.draw(stretched.frame, in: flipped(deviceRect))
        return ctx.makeImage()
    }

    /// 像素级「让位」：截图只在屏幕挖空区内保留，且按机壳 alpha 渐隐；
    /// 机壳实体（边框、灵动岛、圆角外侧）与**机身外的透明区**一律清成透明，稍后由机壳像素补上。
    ///
    /// 关键：`255 - 机壳 alpha` 在「屏幕挖空区」和「机身外背景」处都是 255，
    /// 必须用 `screenClip` 把后者排除，否则截图会溢出到机壳外面形成直角大方块。
    /// 全部用主画布 `ctx.data` 的行序（左下第一行），与 `makeCoverage` 的行序一致，无方向换算。
    private static func applyFrameCoverage(to ctx: CGContext, canvas: CGSize,
                                           padding: CGFloat, screenClip: CGRect,
                                           frameSize: (width: Int, height: Int),
                                           coverage: [UInt8]) {
        guard !coverage.isEmpty, coverage.count >= frameSize.width * frameSize.height,
              let base = ctx.data else { return }
        let pixels = base.assumingMemoryBound(to: UInt8.self)
        let bpr = ctx.bytesPerRow
        let ox = Int(padding.rounded()), oy = Int(padding.rounded())
        let cw = Int(canvas.width), ch = Int(canvas.height)
        for y in 0..<frameSize.height {
            let row = oy + y
            if row >= ch { break }
            let insideY = CGFloat(row) >= screenClip.minY && CGFloat(row) < screenClip.maxY
            let coverageRow = y * frameSize.width
            for x in 0..<frameSize.width {
                let col = ox + x
                if col >= cw { break }
                let inside = insideY
                    && CGFloat(col) >= screenClip.minX && CGFloat(col) < screenClip.maxX
                let keep = inside ? Int(coverage[coverageRow + x]) : 0
                let i = row * bpr + col * 4
                if keep == 0 {
                    pixels[i] = 0; pixels[i + 1] = 0; pixels[i + 2] = 0; pixels[i + 3] = 0
                } else if keep < 255 {
                    pixels[i]     = UInt8(Int(pixels[i])     * keep / 255)
                    pixels[i + 1] = UInt8(Int(pixels[i + 1]) * keep / 255)
                    pixels[i + 2] = UInt8(Int(pixels[i + 2]) * keep / 255)
                    pixels[i + 3] = UInt8(Int(pixels[i + 3]) * keep / 255)
                }
            }
        }
    }

    /// 把机壳 PNG 三段式纵向拉伸成一张独立 CGImage。
    ///
    /// 与 frameme 的 `clipImage` 同构：identity CTM + `clip(to:)` + `draw(整图)` + `makeImage()`，
    /// **不做任何 translate/scale**。靠 `ctx.draw(image, in: rect)` 的 rect 表达
    /// 「图像源 y(0 在图像顶部) → 目标 Y」的仿射映射：`Y = rect.maxY - y * rect.height/sh`。
    /// 三段各自解出 rect，即可得到上/下 cap 原样、中段拉伸的整张机壳。
    /// 同时由同一份位图像素派生「截图保留系数」缓冲（`255 - 机壳 alpha`），供 render 让位合成。
    private static func makeStretchedFrame(sheet: FrameSheet, k: CGFloat,
                                           stretchAmount: CGFloat, hole: CGRect)
        -> (frame: CGImage, coverage: [UInt8])? {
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
        guard let frame = ctx.makeImage() else { return nil }
        return (frame, makeCoverage(from: ctx, width: frameW, height: frameH))
    }

    /// 生成「截图保留系数」缓冲：`255 - 机壳 alpha`（屏幕区 255、机壳实体 0、边缘渐变）。
    ///
    /// 行序**保持 `CGContext(data:)` 的左下第一行**，与主画布 `ctx.data` 完全一致，
    /// 不做任何翻转、不构造 CGImage mask —— v9 的 `makeScreenMask` 正是栽在
    /// mask 的 sample 语义与 rect 映射方向上。这里只做同序像素数组的搬运。
    ///
    /// v11 关键修复：机壳 PNG 的「屏幕挖空区」与「机身外四角透明背景」alpha 都是 0，
    /// 光靠 `255 - alpha` 无法区分，四角会溢出直角截图方块（用户 #16 实测）。
    /// 屏幕挖空区被边框**包围**、不与图像边界连通；机身外透明区则与边界连通。
    /// 因此从四条边界做一次 flood fill，把与边界连通的透明区全部置 0。
    /// 该区域只占几万像素，栈内存可忽略；灵动岛是被挖空区包围的不透明孤岛，不受影响。
    private static func makeCoverage(from ctx: CGContext, width: Int, height: Int) -> [UInt8] {
        guard let base = ctx.data else { return [] }
        let pixels = base.assumingMemoryBound(to: UInt8.self)
        let bpr = ctx.bytesPerRow
        var out = [UInt8](repeating: 0, count: width * height)
        for y in 0..<height {
            for x in 0..<width {
                out[y * width + x] = 255 &- pixels[y * bpr + x * 4 + 3]
            }
        }
        // out[i] >= 231 ⇔ 机壳 alpha <= 24（近纯透明）；置 0 同时充当 visited 标记。
        var stack: [Int] = []
        stack.reserveCapacity(min(width * height, 1 << 18))
        func pushIfClear(_ x: Int, _ y: Int) {
            guard x >= 0, x < width, y >= 0, y < height else { return }
            let i = y * width + x
            if out[i] >= 231 { out[i] = 0; stack.append(i) }
        }
        for x in 0..<width { pushIfClear(x, 0); pushIfClear(x, height - 1) }
        for y in 0..<height { pushIfClear(0, y); pushIfClear(width - 1, y) }
        while let i = stack.popLast() {
            let x = i % width, y = i / width
            if x > 0 { pushIfClear(x - 1, y) }
            if x + 1 < width { pushIfClear(x + 1, y) }
            if y > 0 { pushIfClear(x, y - 1) }
            if y + 1 < height { pushIfClear(x, y + 1) }
        }
        return out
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
