// SPDX-License-Identifier: AGPL-3.0-or-later
import CoreGraphics
import Foundation
import UIKit

/// 设备外壳形态族。外壳为「程序化矢量绘制的示意外观」，不是 Apple 官方设备渲染图：
/// 型号名用于选择对应形态族与屏幕宽高比，边框/圆角/刘海/侧键按族参数化绘制。
enum DeviceShellFamily: String, CaseIterable, Identifiable {
    case islandPhone
    case foldablePhone
    case notchPhone
    case homeButtonPhone
    case modernPad
    case homeButtonPad

    var id: String { rawValue }

    var title: String {
        switch self {
        case .islandPhone:     return "iPhone · 灵动岛"
        case .foldablePhone:   return "iPhone Duo · 折叠宽屏"
        case .notchPhone:      return "iPhone · 刘海全面屏"
        case .homeButtonPhone: return "iPhone · Home 键"
        case .modernPad:       return "iPad · 全面屏"
        case .homeButtonPad:   return "iPad · Home 键"
        }
    }

    /// 屏幕四周边框：全面屏为等宽窄边框；Home 键机型保留明显的额头与下巴。
    var sideBezelRatio: CGFloat {
        switch self {
        case .islandPhone, .notchPhone: return 0.032
        case .foldablePhone:            return 0.036
        case .homeButtonPhone:          return 0.045
        case .modernPad:                return 0.028
        case .homeButtonPad:            return 0.052
        }
    }

    /// 上下边框相对屏幕宽度的比例（Home 键机型按屏幕高度另算，见 verticalBezel）。
    var verticalBezelRatio: CGFloat {
        switch self {
        case .islandPhone, .notchPhone: return 0.032
        case .foldablePhone:            return 0.036
        case .modernPad:                return 0.028
        default:                        return 0
        }
    }

    var verticalBezelOfHeight: CGFloat {
        switch self {
        case .homeButtonPhone: return 0.115
        case .homeButtonPad:   return 0.075
        default:               return 0
        }
    }

    /// 机身圆角相对机身宽度的比例。
    var cornerRatio: CGFloat {
        switch self {
        case .islandPhone, .notchPhone: return 0.155
        case .foldablePhone:            return 0.09
        case .homeButtonPhone:          return 0.105
        case .modernPad:                return 0.045
        case .homeButtonPad:            return 0.035
        }
    }

    var hasHomeButton: Bool { self == .homeButtonPhone || self == .homeButtonPad }

    enum TopFeature { case none, notch, island }
    var topFeature: TopFeature {
        switch self {
        case .islandPhone, .foldablePhone: return .island
        case .notchPhone:                  return .notch
        default:           return .none
        }
    }
}

/// 单个可选机型。`logicalPoints` 是公开常见的逻辑点数近似值，**只用于确定屏幕宽高比**，
/// 不代表硬件规格；同代外形相近的型号会共用同一组比例。
struct DeviceShell: Identifiable, Hashable {
    var id: String { name }
    let name: String
    let family: DeviceShellFamily
    let logicalPoints: CGSize

    var aspectRatio: CGFloat { logicalPoints.width / logicalPoints.height }

    // 显式实现，避免依赖 CoreGraphics 值类型的 Hashable 可用性。
    func hash(into hasher: inout Hasher) { hasher.combine(name) }
    static func == (lhs: DeviceShell, rhs: DeviceShell) -> Bool { lhs.name == rhs.name }
}

struct DeviceShellGroup: Identifiable {
    var id: String { title }
    let title: String
    let devices: [DeviceShell]
}

enum DeviceShellCatalog {
    private static func group(
        _ family: DeviceShellFamily, _ entries: [(String, CGFloat, CGFloat)]
    ) -> DeviceShellGroup {
        DeviceShellGroup(
            title: family.title,
            devices: entries.map {
                DeviceShell(name: $0.0, family: family,
                            logicalPoints: CGSize(width: $0.1, height: $0.2))
            }
        )
    }

    static let groups: [DeviceShellGroup] = [
        group(.islandPhone, [
            ("iPhone 14 Pro", 393, 852), ("iPhone 14 Pro Max", 430, 932),
            ("iPhone 15", 393, 852), ("iPhone 15 Plus", 430, 932),
            ("iPhone 15 Pro", 393, 852), ("iPhone 15 Pro Max", 430, 932),
            ("iPhone 16", 393, 852), ("iPhone 16 Plus", 430, 932),
            ("iPhone 16 Pro", 402, 874), ("iPhone 16 Pro Max", 440, 956),
            ("iPhone 17", 402, 874), ("iPhone 17 Pro", 402, 874),
            ("iPhone 17 Pro Max", 440, 956), ("iPhone Air", 402, 874),
            // 18 系列沿用同代近似比例，仅决定屏幕宽高比，不声称硬件规格。
            ("iPhone 18", 402, 874), ("iPhone 18 Pro", 402, 874),
            ("iPhone 18 Pro Max", 440, 956), ("iPhone 18 Air", 402, 874),
        ]),
        group(.foldablePhone, [
            // 折叠内屏示意比例（偏宽），按「示意外观」绘制，不代表硬件规格。
            ("iPhone Duo", 840, 1080), ("iPhone Duo Pro", 880, 1140),
        ]),
        group(.notchPhone, [
            ("iPhone X", 375, 812), ("iPhone XS", 375, 812),
            ("iPhone XS Max", 414, 896), ("iPhone XR", 414, 896),
            ("iPhone 11", 414, 896), ("iPhone 11 Pro", 375, 812),
            ("iPhone 11 Pro Max", 414, 896),
            ("iPhone 12", 390, 844), ("iPhone 12 mini", 375, 812),
            ("iPhone 12 Pro", 390, 844), ("iPhone 12 Pro Max", 428, 926),
            ("iPhone 13", 390, 844), ("iPhone 13 mini", 375, 812),
            ("iPhone 13 Pro", 390, 844), ("iPhone 13 Pro Max", 428, 926),
            ("iPhone 14", 390, 844), ("iPhone 14 Plus", 428, 926),
        ]),
        group(.homeButtonPhone, [
            ("iPhone SE (1st)", 320, 568),
            ("iPhone 6 / 6s", 375, 667), ("iPhone 7 / 8", 375, 667),
            ("iPhone 6 / 6s / 7 / 8 Plus", 414, 736),
            ("iPhone SE (2nd)", 375, 667), ("iPhone SE (3rd)", 375, 667),
        ]),
        group(.modernPad, [
            ("iPad Pro 11-inch (2018+)", 834, 1194),
            ("iPad Pro 12.9-inch (2018+)", 1024, 1366),
            ("iPad Pro 13-inch (M4)", 1032, 1376),
            ("iPad Air (4th / 5th)", 820, 1180),
            ("iPad Air 11-inch (M2 / M3)", 820, 1180),
            ("iPad Air 13-inch (M2 / M3)", 1024, 1366),
            ("iPad mini (6th / 7th)", 744, 1133),
            ("iPad (10th / 11th)", 820, 1180),
        ]),
        group(.homeButtonPad, [
            ("iPad (5th – 9th)", 768, 1024),
            ("iPad mini (1st – 5th)", 768, 1024),
            ("iPad Air (1st – 3rd)", 768, 1024),
            ("iPad Pro 9.7-inch", 768, 1024),
            ("iPad Pro 10.5-inch", 834, 1112),
            ("iPad Pro 12.9-inch (1st / 2nd)", 1024, 1366),
        ]),
    ]

    static let all: [DeviceShell] = groups.flatMap(\.devices)

    static let defaultShell: DeviceShell = groups[0].devices[0]

    /// 机身配色：给出边框渐变的两端与侧键颜色。
    enum ShellFinish: String, CaseIterable, Identifiable {
        case graphite, silver, gold, blue, black

        var id: String { rawValue }

        var title: String {
            switch self {
            case .graphite: return "石墨"
            case .silver:   return "银色"
            case .gold:     return "金色"
            case .blue:     return "蓝色"
            case .black:    return "深空黑"
            }
        }

        var swatch: UIColor { frameTop }

        var frameTop: UIColor {
            switch self {
            case .graphite: return UIColor(white: 0.43, alpha: 1)
            case .silver:   return UIColor(white: 0.90, alpha: 1)
            case .gold:     return UIColor(red: 0.90, green: 0.79, blue: 0.62, alpha: 1)
            case .blue:     return UIColor(red: 0.35, green: 0.47, blue: 0.63, alpha: 1)
            case .black:    return UIColor(white: 0.16, alpha: 1)
            }
        }

        var frameBottom: UIColor {
            switch self {
            case .graphite: return UIColor(white: 0.22, alpha: 1)
            case .silver:   return UIColor(white: 0.66, alpha: 1)
            case .gold:     return UIColor(red: 0.68, green: 0.55, blue: 0.38, alpha: 1)
            case .blue:     return UIColor(red: 0.19, green: 0.29, blue: 0.44, alpha: 1)
            case .black:    return UIColor(white: 0.06, alpha: 1)
            }
        }

        var rail: UIColor {
            switch self {
            case .silver, .gold: return UIColor(white: 0.55, alpha: 1)
            default:             return frameBottom
            }
        }
    }

    /// 输出固定为「紧贴机身的纯白不透明底」：加壳只加设备外壳，不提供渐变/深色等装饰背景，
    /// 也不加投影与大幅留白（借鉴 frames-cli / frameit 的纯机壳输出思路）。
    /// 不透明可避免保存到相册后出现黑底。
}
