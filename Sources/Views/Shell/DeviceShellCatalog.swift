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

/// 一款内置机壳：展示名严格取自素材源文件名，resourceName 对应 bundle 内的 PNG。
/// 不再有「逻辑点数 / 宽高比 / 自绘参数」等推测值——屏幕区由 PNG 的透明挖空区实测得出。
struct DeviceShell: Identifiable, Hashable {
    let name: String
    let resourceName: String
    let family: DeviceShellFamily

    var id: String { resourceName }

    // 显式实现，避免依赖编译器的默认合成。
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
    /// 由 fastlane 公开托管）。展示名 = 源文件名去掉 "Apple " 前缀与 ".png" 后缀，可逐一核验。
    /// 本机壳清单不含任何虚构型号；「iPhone 18」等未有公开机壳资源的型号不列入。
    private static func group(_ title: String, _ family: DeviceShellFamily,
                              _ entries: [(String, String)]) -> DeviceShellGroup {
        DeviceShellGroup(
            title: title,
            devices: entries.map { DeviceShell(name: $0.0, resourceName: $0.1, family: family) }
        )
    }

    static let groups: [DeviceShellGroup] = [
        group("iPhone 17 系列", .modernPhone, [
            ("iPhone 17 Black",                 "frame_iphone17_black"),
            ("iPhone 17 Sage",                  "frame_iphone17_sage"),
            ("iPhone 17 Mist Blue",             "frame_iphone17_mistblue"),
            ("iPhone 17 Pro Cosmic Orange",     "frame_iphone17pro_orange"),
            ("iPhone 17 Pro Deep Blue",         "frame_iphone17pro_blue"),
            ("iPhone 17 Pro Max Silver",        "frame_iphone17promax_silver"),
        ]),
        group("iPhone 16 系列", .modernPhone, [
            ("iPhone 16 Black",                       "frame_iphone16_black"),
            ("iPhone 16 Pro Natural Titanium",        "frame_iphone16pro_natural"),
            ("iPhone 16 Pro Max Desert Titanium",     "frame_iphone16promax_desert"),
        ]),
        group("iPhone Duo", .duo, [
            ("iPhone Duo Inner Night Sky",     "frame_duo_inner_night"),
            ("iPhone Duo Inner Star White",    "frame_duo_inner_white"),
            ("iPhone Duo Outer Night Sky",     "frame_duo_outer_night"),
            ("iPhone Duo Outer Star White",    "frame_duo_outer_white"),
        ]),
        group("iPad", .pad, [
            ("iPad Pro 13-inch (M5) Silver",       "frame_ipadpro_m5_silver"),
            ("iPad Pro 13-inch (M5) Black",        "frame_ipadpro_m5_black"),
            ("iPad Air 2020 Sky Blue Portrait",    "frame_ipadair_skyblue"),
            ("iPad Mini (2019) Space Gray",        "frame_ipadmini_spacegray"),
        ]),
        group("经典 iPhone", .classicPhone, [
            ("iPhone X Space Gray",                "frame_iphonex_spacegray"),
            ("iPhone SE (2nd generation) Black",   "frame_iphonese_black"),
        ]),
    ]

    static let all: [DeviceShell] = groups.flatMap(\.devices)

    static let defaultShell: DeviceShell = groups[0].devices[0]
}
