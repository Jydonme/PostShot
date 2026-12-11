// SPDX-License-Identifier: AGPL-3.0-or-later
import CoreGraphics
import Foundation
import UIKit

/// 把用户截图合成进程序化绘制的设备外壳。
///
/// 全部使用系统框架（CoreGraphics / UIKit），无第三方依赖、无外部图片素材。
/// 输出是 RGB、不透明的 CGImage，可直接交给 `PhotoSaver` / `ImageExporter`。
enum DeviceShellRenderer {

    enum FitMode: String, CaseIterable, Identifiable {
        case fill, fit
        var id: String { rawValue }
        var title: String { self == .fill ? "裁切填满屏幕" : "完整显示（留黑边）" }
    }

    struct Options {
        var shell: DeviceShell
        var finish: DeviceShellCatalog.ShellFinish
        var backdrop: DeviceShellCatalog.ShellBackdrop
        var fitMode: FitMode
    }

    static func render(screenshot: CGImage, options: Options) -> CGImage? {
        let imgW = CGFloat(screenshot.width)
        let imgH = CGFloat(screenshot.height)
        guard imgW > 0, imgH > 0 else { return nil }

        let family = options.shell.family
        // 以截图原始宽度为屏幕宽度，保证内容不被放大模糊。
        let screenW = imgW
        let screenH = screenW / options.shell.aspectRatio
        let side = screenW * family.sideBezelRatio
        let vertical = family.verticalBezelOfHeight > 0
            ? screenH * family.verticalBezelOfHeight
            : screenW * family.verticalBezelRatio
        let deviceW = screenW + side * 2
        let deviceH = screenH + vertical * 2
        let padding = max(deviceW, deviceH) * 0.085
        let canvas = CGSize(width: deviceW + padding * 2, height: deviceH + padding * 2)
        guard canvas.width > 0, canvas.height > 0,
              canvas.width < 16000, canvas.height < 16000 else { return nil }

        let deviceRect = CGRect(x: padding, y: padding, width: deviceW, height: deviceH)
        let screenRect = CGRect(x: padding + side, y: padding + vertical,
                                width: screenW, height: screenH)
        let deviceCorner = deviceW * family.cornerRatio
        let screenCorner = max(2, deviceCorner - side * 0.75)

        let format = UIGraphicsImageRendererFormat()
        format.opaque = true
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: canvas, format: format).image { context in
            let cg = context.cgContext
            drawBackdrop(cg, canvas: canvas, backdrop: options.backdrop)

            // 接触投影
            cg.saveGState()
            cg.setShadow(offset: CGSize(width: 0, height: deviceH * 0.018),
                         blur: deviceW * 0.055,
                         color: UIColor.black.withAlphaComponent(options.backdrop.isDark ? 0.55 : 0.28).cgColor)
            UIColor.black.setFill()
            cg.addPath(UIBezierPath(roundedRect: deviceRect, cornerRadius: deviceCorner).cgPath)
            cg.fillPath()
            cg.restoreGState()

            drawFrame(cg, rect: deviceRect, corner: deviceCorner, finish: options.finish)
            drawScreenBezel(cg, rect: screenRect, corner: screenCorner, inset: side * 0.16)
            drawScreenshot(cg, screenshot: screenshot, in: screenRect,
                           corner: screenCorner, fitMode: options.fitMode)
            drawTopFeature(cg, family: family, screen: screenRect)
            if family.hasHomeButton {
                drawHomeButton(cg, screen: screenRect, device: deviceRect,
                               bottomBand: vertical, finish: options.finish)
            }
            drawSideButtons(cg, family: family, device: deviceRect, screen: screenRect,
                            side: side, finish: options.finish)
            drawRimHighlight(cg, rect: deviceRect, corner: deviceCorner, side: side)
        }
        return image.cgImage
    }

    // MARK: - Drawing steps

    private static func drawBackdrop(
        _ cg: CGContext, canvas: CGSize, backdrop: DeviceShellCatalog.ShellBackdrop
    ) {
        let rect = CGRect(origin: .zero, size: canvas)
        let colors = backdrop.colors
        let cfColors = colors.map(\.cgColor) as CFArray
        if colors.count > 1,
           let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                    colors: cfColors, locations: [0, 1]) {
            cg.drawLinearGradient(gradient,
                                  start: CGPoint(x: 0, y: 0),
                                  end: CGPoint(x: canvas.width * 0.35, y: canvas.height),
                                  options: [])
        } else {
            cg.setFillColor(colors[0].cgColor)
            cg.fill(rect)
        }
    }

    private static func drawFrame(
        _ cg: CGContext, rect: CGRect, corner: CGFloat,
        finish: DeviceShellCatalog.ShellFinish
    ) {
        cg.saveGState()
        cg.addPath(UIBezierPath(roundedRect: rect, cornerRadius: corner).cgPath)
        cg.clip()
        let colors = [finish.frameTop.cgColor, finish.frameBottom.cgColor] as CFArray
        if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                     colors: colors, locations: [0, 1]) {
            cg.drawLinearGradient(gradient,
                                  start: CGPoint(x: rect.minX, y: rect.minY),
                                  end: CGPoint(x: rect.maxX, y: rect.maxY),
                                  options: [])
        } else {
            cg.setFillColor(finish.frameBottom.cgColor)
            cg.fill(rect)
        }
        cg.restoreGState()
    }

    private static func drawScreenBezel(
        _ cg: CGContext, rect: CGRect, corner: CGFloat, inset: CGFloat
    ) {
        let outer = rect.insetBy(dx: -inset, dy: -inset)
        UIColor(white: 0.035, alpha: 1).setFill()
        cg.addPath(UIBezierPath(roundedRect: outer,
                                cornerRadius: corner + inset * 0.6).cgPath)
        cg.fillPath()
    }

    private static func drawScreenshot(
        _ cg: CGContext, screenshot: CGImage, in rect: CGRect,
        corner: CGFloat, fitMode: FitMode
    ) {
        cg.saveGState()
        cg.addPath(UIBezierPath(roundedRect: rect, cornerRadius: corner).cgPath)
        cg.clip()
        if fitMode == .fit {
            UIColor.black.setFill()
            cg.fill(rect)
        }
        let iw = CGFloat(screenshot.width), ih = CGFloat(screenshot.height)
        let scale = fitMode == .fill
            ? max(rect.width / iw, rect.height / ih)
            : min(rect.width / iw, rect.height / ih)
        let w = iw * scale, h = ih * scale
        let target = CGRect(x: rect.midX - w / 2, y: rect.midY - h / 2, width: w, height: h)
        // UIImage.draw(in:) handles CGImage's flipped coordinate system for us.
        UIImage(cgImage: screenshot).draw(in: target)
        cg.restoreGState()
    }

    private static func drawTopFeature(
        _ cg: CGContext, family: DeviceShellFamily, screen: CGRect
    ) {
        switch family.topFeature {
        case .none:
            break
        case .notch:
            let w = screen.width * 0.46, h = screen.height * 0.037
            let r = CGRect(x: screen.midX - w / 2, y: screen.minY, width: w, height: h)
            UIColor.black.setFill()
            cg.addPath(UIBezierPath(roundedRect: r,
                                    byRoundingCorners: [.bottomLeft, .bottomRight],
                                    cornerRadii: CGSize(width: h * 0.4, height: h * 0.4)).cgPath)
            cg.fillPath()
        case .island:
            let w = screen.width * 0.31, h = screen.height * 0.026
            let r = CGRect(x: screen.midX - w / 2,
                           y: screen.minY + screen.height * 0.011,
                           width: w, height: h)
            UIColor.black.setFill()
            cg.addPath(UIBezierPath(roundedRect: r, cornerRadius: h / 2).cgPath)
            cg.fillPath()
        }
    }

    private static func drawHomeButton(
        _ cg: CGContext, screen: CGRect, device: CGRect,
        bottomBand: CGFloat, finish: DeviceShellCatalog.ShellFinish
    ) {
        let d = min(screen.width * 0.085, bottomBand * 0.52)
        guard d > 2 else { return }
        let r = CGRect(x: device.midX - d / 2,
                       y: screen.maxY + (bottomBand - d) / 2,
                       width: d, height: d)
        finish.frameBottom.withAlphaComponent(0.9).setFill()
        cg.addEllipse(in: r)
        cg.fillPath()
        cg.setStrokeColor(UIColor.white.withAlphaComponent(0.22).cgColor)
        cg.setLineWidth(max(1, d * 0.035))
        cg.addEllipse(in: r.insetBy(dx: d * 0.02, dy: d * 0.02))
        cg.strokePath()
    }

    private static func drawSideButtons(
        _ cg: CGContext, family: DeviceShellFamily, device: CGRect, screen: CGRect,
        side: CGFloat, finish: DeviceShellCatalog.ShellFinish
    ) {
        guard family == .islandPhone || family == .notchPhone || family == .modernPad else { return }
        let w = max(1.5, side * 0.34)
        finish.rail.setFill()
        // 左侧：静音开关 + 两段音量键
        let lx = device.minX - w * 0.35
        let baseY = screen.minY + screen.height * 0.16
        cg.fill(CGRect(x: lx, y: baseY, width: w, height: screen.height * 0.045))
        cg.fill(CGRect(x: lx, y: baseY + screen.height * 0.075, width: w, height: screen.height * 0.085))
        cg.fill(CGRect(x: lx, y: baseY + screen.height * 0.175, width: w, height: screen.height * 0.085))
        // 右侧：电源键
        cg.fill(CGRect(x: device.maxX - w * 0.65,
                       y: screen.minY + screen.height * 0.13,
                       width: w, height: screen.height * 0.10))
    }

    private static func drawRimHighlight(
        _ cg: CGContext, rect: CGRect, corner: CGFloat, side: CGFloat
    ) {
        let inset = max(1, side * 0.14)
        cg.setStrokeColor(UIColor.white.withAlphaComponent(0.26).cgColor)
        cg.setLineWidth(max(1, side * 0.07))
        cg.addPath(UIBezierPath(roundedRect: rect.insetBy(dx: inset, dy: inset),
                                cornerRadius: corner - inset * 0.5).cgPath)
        cg.strokePath()
    }
}
