// SPDX-License-Identifier: AGPL-3.0-or-later
import Foundation

/// 设备外壳分组。仅用于 UI 分组与图标；**不再参与任何绘制**。
/// 机壳外观完全由内置的真实机壳 PNG 决定（见 DeviceShellRenderer.loadBuiltInFrame）。
enum DeviceShellFamily: String, CaseIterable, Identifiable {
    case modernPhone
    case duo
    case classicPhone
    case pad

    var id: String { rawValue }

    var title: String {
        switch self {
        case .modernPhone:  return "iPhone（全面屏）"
        case .duo:          return "iPhone Duo"
        case .classicPhone: return "iPhone（经典）"
        case .pad:          return "iPad"
        }
    }

    var symbolName: String {
        switch self {
        case .modernPhone, .classicPhone, .duo: return "iphone"
        case .pad: return "ipad"
        }
    }
}

/// 一款内置机壳：展示名为「原型号 + 中文颜色」，resourceName 对应 bundle 内的 PNG。
/// 不再有「逻辑点数 / 宽高比 / 自绘参数」等推测值——屏幕区由权威元数据给出。
struct DeviceShell: Identifiable, Hashable {
    let name: String
    let resourceName: String
    let family: DeviceShellFamily

    var id: String { resourceName }

    func hash(into hasher: inout Hasher) { hasher.combine(resourceName) }
    static func == (lhs: DeviceShell, rhs: DeviceShell) -> Bool {
        lhs.resourceName == rhs.resourceName
    }
}

struct DeviceShellGroup: Identifiable {
    var id: String { title }
    let title: String
    let devices: [DeviceShell]
}

enum DeviceShellCatalog {
    /// 内置真实机壳 PNG 来源：fastlane/frameit-frames 的 `latest` 目录（Meta device frameset，
    /// 由 fastlane 公开托管），共 63 款；几何元数据来自 `latest/offsets.json` 与
    /// RayrenSX/iPhoneMirror `config/apple-device-frames.json`（同一批素材），逐款可核验。
    /// 不含任何虚构型号；素材源没有对应 bezel 的型号（如 iPhone 15 系列）不列入。
    private static func group(_ title: String, _ family: DeviceShellFamily,
                              _ entries: [(String, String)]) -> DeviceShellGroup {
        DeviceShellGroup(
            title: title,
            devices: entries.map { DeviceShell(name: $0.0, resourceName: $0.1, family: family) }
        )
    }

    static let groups: [DeviceShellGroup] = [
        group("iPhone 17 系列", .modernPhone, [
            ("iPhone 17 黑色", "frame_iphone17_black"),
            ("iPhone 17 鼠尾草绿色", "frame_iphone17_sage"),
            ("iPhone 17 雾蓝色", "frame_iphone17_mistblue"),
            ("iPhone 17 Pro 星宇橙色", "frame_iphone17pro_orange"),
            ("iPhone 17 Pro 深蓝色", "frame_iphone17pro_blue"),
            ("iPhone 17 Pro Max 银色", "frame_iphone17promax_silver"),
            ("iPhone 17 薰衣草紫色", "frame_iphone17lavender"),
            ("iPhone 17 Pro 银色", "frame_iphone17prosilver"),
            ("iPhone 17 Pro Max 星宇橙色", "frame_iphone17promaxcosmicorange"),
        ]),
        group("iPhone 16 系列", .modernPhone, [
            ("iPhone 16 黑色", "frame_iphone16_black"),
            ("iPhone 16 Pro 原色钛金属", "frame_iphone16pro_natural"),
            ("iPhone 16 Pro Max 沙漠色钛金属", "frame_iphone16promax_desert"),
            ("iPhone 16 粉色", "frame_iphone16pink"),
            ("iPhone 16 Plus 黑色", "frame_iphone16plusblack"),
            ("iPhone 16 Pro 黑色钛金属", "frame_iphone16problacktitanium"),
            ("iPhone 16 Pro Max 黑色钛金属", "frame_iphone16promaxblacktitanium"),
        ]),
        group("iPhone 14 系列", .modernPhone, [
            ("iPhone 14 午夜色", "frame_iphone14midnight"),
            ("iPhone 14 Plus 午夜色", "frame_iphone14plusmidnight"),
            ("iPhone 14 Pro 黑色", "frame_iphone14problack"),
            ("iPhone 14 Pro Max 黑色", "frame_iphone14promaxblack"),
        ]),
        group("iPhone 13 系列", .modernPhone, [
            ("iPhone 13 午夜色", "frame_iphone13midnight"),
            ("iPhone 13 Mini 午夜色", "frame_iphone13minimidnight"),
            ("iPhone 13 Pro 石墨色", "frame_iphone13prographite"),
            ("iPhone 13 Pro Max 石墨色", "frame_iphone13promaxgraphite"),
        ]),
        group("iPhone 12 系列", .modernPhone, [
            ("iPhone 12 黑色", "frame_iphone12black"),
            ("iPhone 12 Mini 黑色", "frame_iphone12miniblack"),
            ("iPhone 12 Pro 石墨色", "frame_iphone12prographite"),
            ("iPhone 12 Pro Max 石墨色", "frame_iphone12promaxgraphite"),
        ]),
        group("iPhone 11 系列", .modernPhone, [
            ("iPhone 11 黑色", "frame_iphone11black"),
            ("iPhone 11 Pro 午夜绿色", "frame_iphone11promidnightgreen"),
            ("iPhone 11 Pro Max 午夜绿色", "frame_iphone11promaxmidnightgreen"),
        ]),
        group("iPhone X / XS / XR", .classicPhone, [
            ("iPhone X 深空灰色", "frame_iphonex_spacegray"),
            ("iPhone X 银色", "frame_iphonexsilver"),
            ("iPhone XR Space Gray 黑色", "frame_iphonexrspacegray"),
            ("iPhone XS 深空灰色", "frame_iphonexsspacegray"),
            ("iPhone XS Max 深空灰色", "frame_iphonexsmaxspacegray"),
        ]),
        group("iPhone 8 / 7 / 6s / SE", .classicPhone, [
            ("iPhone SE（第 2 代）黑色", "frame_iphonese_black"),
            ("iPhone 6s 深空灰色", "frame_iphone6sspacegray"),
            ("iPhone 6s Plus 深空灰色", "frame_iphone6splusspacegray"),
            ("iPhone 7 亮黑色", "frame_iphone7jetblack"),
            ("iPhone 7 Plus 亮黑色", "frame_iphone7plusjetblack"),
            ("iPhone 8 深空灰色", "frame_iphone8spacegray"),
            ("iPhone 8 Plus 深空灰色", "frame_iphone8plusspacegray"),
            ("iPhone SE 深空灰色", "frame_iphonesespacegray"),
        ]),
        group("iPhone 5c / 5s", .classicPhone, [
            ("iPhone 5c 蓝色", "frame_iphone5cblue"),
            ("iPhone 5s 深空灰色", "frame_iphone5sspacegray"),
        ]),
        group("iPhone Duo", .duo, [
            ("iPhone Duo 内屏 午夜色", "frame_duo_inner_night"),
            ("iPhone Duo 内屏 星光色", "frame_duo_inner_white"),
            ("iPhone Duo 外屏 午夜色", "frame_duo_outer_night"),
            ("iPhone Duo 外屏 星光色", "frame_duo_outer_white"),
        ]),
        group("iPad Pro / Air / mini", .pad, [
            ("iPad Pro 13 英寸 (M5) 银色", "frame_ipadpro_m5_silver"),
            ("iPad Pro 13 英寸 (M5) 深空黑色", "frame_ipadpro_m5_black"),
            ("iPad Air 2020 天蓝色（竖屏）", "frame_ipadair_skyblue"),
            ("iPad mini (2019) 深空灰色", "frame_ipadmini_spacegray"),
            ("iPad 10.2 深空灰色", "frame_ipad102spacegray"),
            ("iPad Mini (2019) 金色", "frame_ipadmini2019gold"),
            ("iPad Pro (11-inch) 深空灰色", "frame_ipadpro11inchspacegray"),
            ("iPad Pro (12.9-inch) (4th generation) 深空灰色", "frame_ipadpro129inch4thgenerationspacegray"),
            ("iPad Pro 深空灰色", "frame_ipadprospacegray"),
            ("iPad Pro (10.5-inch) 深空灰色", "frame_ipadpro105inchspacegray"),
            ("iPad Air 2 深空灰色", "frame_ipadair2spacegray"),
            ("iPad Air (2019) 深空灰色", "frame_ipadair2019spacegray"),
            ("iPad Mini 4 深空灰色", "frame_ipadmini4spacegray"),
        ]),
    ]

    static let all: [DeviceShell] = groups.flatMap(\.devices)

    static let defaultShell: DeviceShell = groups[0].devices[0]

    /// 每款内置机壳的**权威屏幕区**（左上原点，单位 = 素材 PNG 像素）。
    /// 不用运行时 alpha 检测：真机壳 PNG 的屏幕区上方有灵动岛/听筒等不透明装饰，
    /// 「中心像素四向扩散 + 行采样」会在灵动岛那一行提前停下，把上边界判低约 145px。
    /// 数据来源：fastlane/frameit-frames `latest/offsets.json` 与
    /// RayrenSX/iPhoneMirror `config/apple-device-frames.json`（screenX/Y/Width/Height）。
    static let screenRects: [String: CGRect] = [
        "frame_iphone17_black":                        CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone17_sage":                         CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone17_mistblue":                     CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone17pro_orange":                    CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone17pro_blue":                      CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone17promax_silver":                 CGRect(x: 75, y: 66, width: 1320, height: 2868),
        "frame_iphone17lavender":                      CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone17prosilver":                     CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone17promaxcosmicorange":            CGRect(x: 75, y: 66, width: 1320, height: 2868),
        "frame_iphone16_black":                        CGRect(x: 90, y: 90, width: 1179, height: 2556),
        "frame_iphone16pro_natural":                   CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone16promax_desert":                 CGRect(x: 75, y: 66, width: 1320, height: 2868),
        "frame_iphone16pink":                          CGRect(x: 90, y: 90, width: 1179, height: 2556),
        "frame_iphone16plusblack":                     CGRect(x: 90, y: 87, width: 1290, height: 2796),
        "frame_iphone16problacktitanium":              CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone16promaxblacktitanium":           CGRect(x: 75, y: 66, width: 1320, height: 2868),
        "frame_iphone14midnight":                      CGRect(x: 73, y: 60, width: 1172, height: 2534),
        "frame_iphone14plusmidnight":                  CGRect(x: 73, y: 59, width: 1286, height: 2780),
        "frame_iphone14problack":                      CGRect(x: 67, y: 57, width: 1181, height: 2558),
        "frame_iphone14promaxblack":                   CGRect(x: 66, y: 54, width: 1292, height: 2798),
        "frame_iphone13midnight":                      CGRect(x: 72, y: 64, width: 1170, height: 2532),
        "frame_iphone13minimidnight":                  CGRect(x: 74, y: 66, width: 1080, height: 2340),
        "frame_iphone13prographite":                   CGRect(x: 74, y: 62, width: 1170, height: 2532),
        "frame_iphone13promaxgraphite":                CGRect(x: 75, y: 69, width: 1284, height: 2778),
        "frame_iphone12black":                         CGRect(x: 72, y: 63, width: 1170, height: 2532),
        "frame_iphone12miniblack":                     CGRect(x: 70, y: 59, width: 1080, height: 2340),
        "frame_iphone12prographite":                   CGRect(x: 72, y: 63, width: 1170, height: 2532),
        "frame_iphone12promaxgraphite":                CGRect(x: 74, y: 62, width: 1284, height: 2778),
        "frame_iphone11black":                         CGRect(x: 75, y: 71, width: 828, height: 1792),
        "frame_iphone11promidnightgreen":              CGRect(x: 85, y: 77, width: 1125, height: 2436),
        "frame_iphone11promaxmidnightgreen":           CGRect(x: 86, y: 78, width: 1242, height: 2688),
        "frame_iphonex_spacegray":                     CGRect(x: 85, y: 77, width: 1125, height: 2436),
        "frame_iphonexsilver":                         CGRect(x: 85, y: 77, width: 1125, height: 2436),
        "frame_iphonexrspacegray":                     CGRect(x: 75, y: 71, width: 828, height: 1792),
        "frame_iphonexsspacegray":                     CGRect(x: 85, y: 77, width: 1125, height: 2436),
        "frame_iphonexsmaxspacegray":                  CGRect(x: 86, y: 78, width: 1242, height: 2688),
        "frame_iphonese_black":                        CGRect(x: 61, y: 219, width: 750, height: 1334),
        "frame_iphone6sspacegray":                     CGRect(x: 61, y: 228, width: 750, height: 1334),
        "frame_iphone6splusspacegray":                 CGRect(x: 102, y: 379, width: 1242, height: 2208),
        "frame_iphone7jetblack":                       CGRect(x: 61, y: 228, width: 750, height: 1334),
        "frame_iphone7plusjetblack":                   CGRect(x: 104, y: 380, width: 1242, height: 2208),
        "frame_iphone8spacegray":                      CGRect(x: 61, y: 219, width: 750, height: 1334),
        "frame_iphone8plusspacegray":                  CGRect(x: 98, y: 335, width: 1242, height: 2208),
        "frame_iphonesespacegray":                     CGRect(x: 64, y: 237, width: 640, height: 1136),
        "frame_iphone5cblue":                          CGRect(x: 67, y: 239, width: 640, height: 1136),
        "frame_iphone5sspacegray":                     CGRect(x: 64, y: 238, width: 640, height: 1136),
        "frame_duo_inner_night":                       CGRect(x: 120, y: 120, width: 2007, height: 2853),
        "frame_duo_inner_white":                       CGRect(x: 120, y: 120, width: 2007, height: 2853),
        "frame_duo_outer_night":                       CGRect(x: 88, y: 80, width: 1398, height: 2034),
        "frame_duo_outer_white":                       CGRect(x: 88, y: 80, width: 1398, height: 2034),
        "frame_ipadpro_m5_silver":                     CGRect(x: 118, y: 124, width: 2064, height: 2752),
        "frame_ipadpro_m5_black":                      CGRect(x: 118, y: 124, width: 2064, height: 2752),
        "frame_ipadair_skyblue":                       CGRect(x: 110, y: 114, width: 1640, height: 2360),
        "frame_ipadmini_spacegray":                    CGRect(x: 96, y: 279, width: 1536, height: 2048),
        "frame_ipad102spacegray":                      CGRect(x: 96, y: 225, width: 1620, height: 2160),
        "frame_ipadmini2019gold":                      CGRect(x: 96, y: 279, width: 1536, height: 2048),
        "frame_ipadpro11inchspacegray":                CGRect(x: 95, y: 100, width: 1668, height: 2388),
        "frame_ipadpro129inch4thgenerationspacegray":  CGRect(x: 96, y: 102, width: 2048, height: 2732),
        "frame_ipadprospacegray":                      CGRect(x: 119, y: 216, width: 2048, height: 2732),
        "frame_ipadpro105inchspacegray":               CGRect(x: 73, y: 192, width: 1668, height: 2224),
        "frame_ipadair2spacegray":                     CGRect(x: 111, y: 224, width: 1536, height: 2048),
        "frame_ipadair2019spacegray":                  CGRect(x: 73, y: 192, width: 1668, height: 2224),
        "frame_ipadmini4spacegray":                    CGRect(x: 96, y: 278, width: 1536, height: 2048),
    ]
}
