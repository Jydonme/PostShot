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

/// 一款内置机壳：展示名为「官方中文机型名 + 官方中文颜色名」，
/// swatchRGB 取自该机壳 PNG 边框像素的中位色，用于列表里的实心圆色点。
/// 屏幕区由权威元数据给出，不用任何推测值。
struct DeviceShell: Identifiable, Hashable {
    let name: String
    let resourceName: String
    let family: DeviceShellFamily
    let swatchRGB: UInt32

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
    /// fastlane 公开托管）。机型与颜色按 Apple 中国大陆官网发布时的官方中文命名，
    /// 几何元数据来自 RayrenSX/iPhoneMirror `config/apple-device-frames.json`（同一批素材），
    /// 少数无元数据的素材用 PNG 像素实测确定屏幕区。不含虚构型号。
    private static func group(_ title: String, _ family: DeviceShellFamily,
                              _ entries: [(String, String, UInt32)]) -> DeviceShellGroup {
        DeviceShellGroup(
            title: title,
            devices: entries.map { DeviceShell(name: $0.0, resourceName: $0.1,
                                               family: family, swatchRGB: $0.2) }
        )
    }

    static let groups: [DeviceShellGroup] = [
        group("iPhone 17 系列", .modernPhone, [
            ("iPhone 17 黑色", "frame_iphone17black", 0x575859),
            ("iPhone 17 薰衣草紫色", "frame_iphone17lavender", 0xABA2B7),
            ("iPhone 17 青雾蓝色", "frame_iphone17mistblue", 0x8A98B1),
            ("iPhone 17 鼠尾草绿色", "frame_iphone17sage", 0xB7C4AE),
            ("iPhone 17 白色", "frame_iphone17white", 0xA7A6A5),
            ("iPhone 17 Pro 星宇橙色", "frame_iphone17procosmicorange", 0xEF8F5A),
            ("iPhone 17 Pro 深蓝色", "frame_iphone17prodeepblue", 0x4C5366),
            ("iPhone 17 Pro 银色", "frame_iphone17prosilver", 0xB4B4B3),
            ("iPhone 17 Pro Max 星宇橙色", "frame_iphone17promaxcosmicorange", 0xEE8A55),
            ("iPhone 17 Pro Max 深蓝色", "frame_iphone17promaxdeepblue", 0x494F62),
            ("iPhone 17 Pro Max 银色", "frame_iphone17promaxsilver", 0xAFAFAF),
        ]),
        group("iPhone 18 系列", .modernPhone, [
            ("iPhone 18 Pro 勃艮第酒红色", "frame_iphone18proburgundy", 0x533238),
            ("iPhone 18 Pro 黑色", "frame_iphone18problack", 0x282628),
            ("iPhone 18 Pro 冰川蓝色", "frame_iphone18proglacier", 0xADBACC),
            ("iPhone 18 Pro Max 黑色", "frame_iphone18promaxblack", 0x252325),
            ("iPhone 18 Pro Max 勃艮第酒红色", "frame_iphone18promaxburgundy", 0x503035),
            ("iPhone 18 Pro Max 银色", "frame_iphone18promaxsilver", 0xB1B1B1),
            ("iPhone 18 Pro Max 冰川蓝色", "frame_iphone18promaxglacier", 0xACB8CB),
            ("iPhone 18 Pro 银色", "frame_iphone18prosilver", 0xB3B3B3),
        ]),
        group("iPhone 16 系列", .modernPhone, [
            ("iPhone 16 黑色", "frame_iphone16black", 0x3F4040),
            ("iPhone 16 粉色", "frame_iphone16pink", 0xF0BFC8),
            ("iPhone 16 深青色", "frame_iphone16teal", 0x557379),
            ("iPhone 16 群青色", "frame_iphone16ultramarine", 0x5866A4),
            ("iPhone 16 白色", "frame_iphone16white", 0xA1A2A2),
            ("iPhone 16 Plus 黑色", "frame_iphone16plusblack", 0x404041),
            ("iPhone 16 Plus 粉色", "frame_iphone16pluspink", 0xA55C8A),
            ("iPhone 16 Plus 深青色", "frame_iphone16plusteal", 0x57767B),
            ("iPhone 16 Plus 群青色", "frame_iphone16plusultramarine", 0x5969A5),
            ("iPhone 16 Plus 白色", "frame_iphone16pluswhite", 0xA5A6A6),
            ("iPhone 16 Pro 黑色钛金属", "frame_iphone16problacktitanium", 0x363636),
            ("iPhone 16 Pro 沙漠色钛金属", "frame_iphone16prodeserttitanium", 0x987F70),
            ("iPhone 16 Pro 原色钛金属", "frame_iphone16pronaturaltitanium", 0x8B857E),
            ("iPhone 16 Pro 白色钛金属", "frame_iphone16prowhitetitanium", 0x9C9997),
            ("iPhone 16 Pro Max 黑色钛金属", "frame_iphone16promaxblacktitanium", 0x323232),
            ("iPhone 16 Pro Max 沙漠色钛金属", "frame_iphone16promaxdeserttitanium", 0xC4A98E),
            ("iPhone 16 Pro Max 原色钛金属", "frame_iphone16promaxnaturaltitanium", 0xB9B2A5),
            ("iPhone 16 Pro Max 白色钛金属", "frame_iphone16promaxwhitetitanium", 0x989593),
        ]),
        group("iPhone 15 系列", .modernPhone, [
            ("iPhone 15 Plus 粉色", "frame_iphone15pluspink", 0xC8ABAD),
            ("iPhone 15 Plus 黑色", "frame_iphone15plusblack", 0x363637),
            ("iPhone 15 Plus 蓝色", "frame_iphone15plusblue", 0xAAB4BA),
            ("iPhone 15 Plus 绿色", "frame_iphone15plusgreen", 0xAAB3A4),
            ("iPhone 15 Plus 黄色", "frame_iphone15plusyellow", 0xC4BD9D),
            ("iPhone 15 粉色", "frame_iphone15pink", 0xCDAEB1),
            ("iPhone 15 蓝色", "frame_iphone15blue", 0xAEB9BE),
            ("iPhone 15 黄色", "frame_iphone15yellow", 0xC8C09F),
            ("iPhone 15 绿色", "frame_iphone15green", 0xADB7A7),
            ("iPhone 15 黑色", "frame_iphone15black", 0x3A3B3B),
            ("iPhone 15 Pro Max 原色钛金属", "frame_iphone15promaxnaturaltitanium", 0xA9A29A),
            ("iPhone 15 Pro Max 蓝色钛金属", "frame_iphone15promaxbluetitanium", 0x3F4954),
            ("iPhone 15 Pro Max 黑色钛金属", "frame_iphone15promaxblacktitanium", 0x414141),
            ("iPhone 15 Pro Max 白色钛金属", "frame_iphone15promaxwhitetitanium", 0xA7A5A0),
            ("iPhone 15 Pro 原色钛金属", "frame_iphone15pronaturaltitanium", 0xA9A29A),
            ("iPhone 15 Pro 白色钛金属", "frame_iphone15prowhitetitanium", 0xA9A6A1),
            ("iPhone 15 Pro 黑色钛金属", "frame_iphone15problacktitanium", 0x464748),
            ("iPhone 15 Pro 蓝色钛金属", "frame_iphone15probluetitanium", 0x464A59),
        ]),
        group("iPhone Air", .modernPhone, [
            ("iPhone Air 深空黑色", "frame_iphoneairspaceblack", 0x4E4D4D),
            ("iPhone Air 浅金色", "frame_iphoneairlightgold", 0xD9C9A8),
            ("iPhone Air 云白色", "frame_iphoneaircloudwhite", 0xF2F1EC),
            ("iPhone Air 天蓝色", "frame_iphoneairskyblue", 0x9FC4DC),
        ]),
        group("iPhone 14 系列", .modernPhone, [
            ("iPhone 14 蓝色", "frame_iphone14blue", 0x7B879C),
            ("iPhone 14 午夜色", "frame_iphone14midnight", 0x43464B),
            ("iPhone 14 紫色", "frame_iphone14purple", 0xAC9FB3),
            ("iPhone 14 红色", "frame_iphone14red", 0xD3273B),
            ("iPhone 14 星光色", "frame_iphone14starlight", 0xD0CAC6),
            ("iPhone 14 Plus 蓝色", "frame_iphone14plusblue", 0x7F8893),
            ("iPhone 14 Plus 午夜色", "frame_iphone14plusmidnight", 0x2E3338),
            ("iPhone 14 Plus 紫色", "frame_iphone14pluspurple", 0xAA9BB0),
            ("iPhone 14 Plus 红色", "frame_iphone14plusred", 0xD20128),
            ("iPhone 14 Plus 星光色", "frame_iphone14plusstarlight", 0xD2CDC6),
            ("iPhone 14 Pro 深空黑色", "frame_iphone14problack", 0x3D3D3D),
            ("iPhone 14 Pro 金色", "frame_iphone14progold", 0x9D8A62),
            ("iPhone 14 Pro 暗紫色", "frame_iphone14propurple", 0x5C4A60),
            ("iPhone 14 Pro 银色", "frame_iphone14prosilver", 0x878887),
            ("iPhone 14 Pro Max 深空黑色", "frame_iphone14promaxblack", 0x2E2E2E),
            ("iPhone 14 Pro Max 金色", "frame_iphone14promaxgold", 0xE8CEA8),
            ("iPhone 14 Pro Max 暗紫色", "frame_iphone14promaxpurple", 0x59495D),
            ("iPhone 14 Pro Max 银色", "frame_iphone14promaxsilver", 0x868786),
        ]),
        group("iPhone 13 系列", .modernPhone, [
            ("iPhone 13 蓝色", "frame_iphone13blue", 0x4B7CA7),
            ("iPhone 13 午夜色", "frame_iphone13midnight", 0x181D24),
            ("iPhone 13 粉色", "frame_iphone13pink", 0xD4AFB2),
            ("iPhone 13 红色", "frame_iphone13red", 0x9A1E1B),
            ("iPhone 13 星光色", "frame_iphone13starlight", 0xE1E2DE),
            ("iPhone 13 Mini 蓝色", "frame_iphone13miniblue", 0x4B7EA5),
            ("iPhone 13 Mini 午夜色", "frame_iphone13minimidnight", 0x181D23),
            ("iPhone 13 Mini 粉色", "frame_iphone13minipink", 0xD4B1B2),
            ("iPhone 13 Mini 红色", "frame_iphone13minired", 0x9B1E1B),
            ("iPhone 13 Mini 星光色", "frame_iphone13ministarlight", 0xDAD6D3),
            ("iPhone 13 Pro 金色", "frame_iphone13progold", 0xBFAC88),
            ("iPhone 13 Pro 石墨色", "frame_iphone13prographite", 0x4D4D4D),
            ("iPhone 13 Pro 远峰蓝色", "frame_iphone13prosierrablue", 0x667994),
            ("iPhone 13 Pro 银色", "frame_iphone13prosilver", 0xC0BFBC),
            ("iPhone 13 Pro Max 金色", "frame_iphone13promaxgold", 0xC1AE8A),
            ("iPhone 13 Pro Max 石墨色", "frame_iphone13promaxgraphite", 0x4E4E4D),
            ("iPhone 13 Pro Max 远峰蓝色", "frame_iphone13promaxsierrablue", 0x677B98),
            ("iPhone 13 Pro Max 银色", "frame_iphone13promaxsilver", 0xD8D7CE),
        ]),
        group("iPhone 12 系列", .modernPhone, [
            ("iPhone 12 黑色", "frame_iphone12black", 0x3A3A3D),
            ("iPhone 12 蓝色", "frame_iphone12blue", 0x263A5B),
            ("iPhone 12 绿色", "frame_iphone12green", 0x8EA38C),
            ("iPhone 12 红色", "frame_iphone12red", 0xBD3033),
            ("iPhone 12 白色", "frame_iphone12white", 0xB8B4AC),
            ("iPhone 12 Mini 黑色", "frame_iphone12miniblack", 0x3A3A3E),
            ("iPhone 12 Mini 蓝色", "frame_iphone12miniblue", 0x2C4161),
            ("iPhone 12 Mini 绿色", "frame_iphone12minigreen", 0x9CAD9A),
            ("iPhone 12 Mini 红色", "frame_iphone12minired", 0xCE3838),
            ("iPhone 12 Mini 白色", "frame_iphone12miniwhite", 0xB7B2AB),
            ("iPhone 12 Pro 金色", "frame_iphone12progold", 0xBEAA84),
            ("iPhone 12 Pro 石墨色", "frame_iphone12prographite", 0x3E3E3C),
            ("iPhone 12 Pro 海蓝色", "frame_iphone12propacificblue", 0x233847),
            ("iPhone 12 Pro 银色", "frame_iphone12prosilver", 0x9C9F98),
            ("iPhone 12 Pro Max 金色", "frame_iphone12promaxgold", 0xBDA681),
            ("iPhone 12 Pro Max 石墨色", "frame_iphone12promaxgraphite", 0x393934),
            ("iPhone 12 Pro Max 海蓝色", "frame_iphone12promaxpacificblue", 0x213644),
            ("iPhone 12 Pro Max 银色", "frame_iphone12promaxsilver", 0x989B94),
        ]),
        group("iPhone 11 系列", .modernPhone, [
            ("iPhone 11 黑色", "frame_iphone11black", 0x3E3C41),
            ("iPhone 11 绿色", "frame_iphone11green", 0xA6C3B3),
            ("iPhone 11 紫色", "frame_iphone11purple", 0xACA6BE),
            ("iPhone 11 红色", "frame_iphone11red", 0xC45359),
            ("iPhone 11 白色", "frame_iphone11white", 0xD1CEC2),
            ("iPhone 11 黄色", "frame_iphone11yellow", 0xDEC486),
            ("iPhone 11 Pro 金色", "frame_iphone11progold", 0xA78B7D),
            ("iPhone 11 Pro 午夜绿色", "frame_iphone11promidnightgreen", 0x586560),
            ("iPhone 11 Pro 银色", "frame_iphone11prosilver", 0xA6A6A6),
            ("iPhone 11 Pro 深空灰色", "frame_iphone11prospacegray", 0x7A7879),
            ("iPhone 11 Pro Max 金色", "frame_iphone11promaxgold", 0xA88A72),
            ("iPhone 11 Pro Max 午夜绿色", "frame_iphone11promaxmidnightgreen", 0x4F5D59),
            ("iPhone 11 Pro Max 银色", "frame_iphone11promaxsilver", 0xD8D9DB),
            ("iPhone 11 Pro Max 深空灰色", "frame_iphone11promaxspacegray", 0x5E5D5E),
        ]),
        group("iPhone X / XS / XR", .classicPhone, [
            ("iPhone X 银色", "frame_iphonexsilver", 0xA6A6A6),
            ("iPhone X 深空灰色", "frame_iphonexspacegray", 0x868486),
            ("iPhone XR 黑色", "frame_iphonexrspacegray", 0x3E3C41),
            ("iPhone XR 蓝色", "frame_iphonexrblue", 0x95B4D3),
            ("iPhone XR 珊瑚色", "frame_iphonexrcoral", 0xD28E87),
            ("iPhone XR 红色", "frame_iphonexrred", 0xC45359),
            ("iPhone XR 白色", "frame_iphonexrsilver", 0xCFCFCF),
            ("iPhone XR 黄色", "frame_iphonexryellow", 0xDCC399),
            ("iPhone XS 金色", "frame_iphonexsgold", 0xA78B7D),
            ("iPhone XS 银色", "frame_iphonexssilver", 0xA6A6A6),
            ("iPhone XS 深空灰色", "frame_iphonexsspacegray", 0x7A7879),
            ("iPhone XS Max 金色", "frame_iphonexsmaxgold", 0xA88A72),
            ("iPhone XS Max 银色", "frame_iphonexsmaxsilver", 0xD8D9DB),
            ("iPhone XS Max 深空灰色", "frame_iphonexsmaxspacegray", 0x5E5D5E),
        ]),
        group("iPhone 8 / 7 / 6s / SE", .classicPhone, [
            ("iPhone 6s 金色", "frame_iphone6sgold", 0xE8E1D0),
            ("iPhone 6s 玫瑰金色", "frame_iphone6srosegold", 0xE8D7D2),
            ("iPhone 6s 银色", "frame_iphone6ssilver", 0xE0E1E2),
            ("iPhone 6s 深空灰色", "frame_iphone6sspacegray", 0x626368),
            ("iPhone 6s Plus 金色", "frame_iphone6splusgold", 0xEAD0B7),
            ("iPhone 6s Plus 玫瑰金色", "frame_iphone6splusrosegold", 0xEAC0B9),
            ("iPhone 6s Plus 银色", "frame_iphone6splussilver", 0xD0D0D0),
            ("iPhone 6s Plus 深空灰色", "frame_iphone6splusspacegray", 0x6C6D72),
            ("iPhone 7 金色", "frame_iphone7gold", 0xE6DDCC),
            ("iPhone 7 亮黑色", "frame_iphone7jetblack", 0x151515),
            ("iPhone 7 黑色", "frame_iphone7matteblack", 0x3C3E41),
            ("iPhone 7 玫瑰金色", "frame_iphone7rosegold", 0xE6D3CD),
            ("iPhone 7 银色", "frame_iphone7silver", 0xDCDDDE),
            ("iPhone 7 Plus 金色", "frame_iphone7plusgold", 0xE6CAAF),
            ("iPhone 7 Plus 亮黑色", "frame_iphone7plusjetblack", 0x000000),
            ("iPhone 7 Plus 黑色", "frame_iphone7plusmatteblack", 0x3D3F43),
            ("iPhone 7 Plus 玫瑰金色", "frame_iphone7plusrosegold", 0xE6B8B1),
            ("iPhone 7 Plus 银色", "frame_iphone7plussilver", 0xC9C9CA),
            ("iPhone 8 金色", "frame_iphone8gold", 0xECDACD),
            ("iPhone 8 银色", "frame_iphone8silver", 0xDFDFE0),
            ("iPhone 8 深空灰色", "frame_iphone8spacegray", 0x545458),
            ("iPhone 8 Plus 金色", "frame_iphone8plusgold", 0xEBC6B2),
            ("iPhone 8 Plus 银色", "frame_iphone8plussilver", 0xD1D1D2),
            ("iPhone 8 Plus 深空灰色", "frame_iphone8plusspacegray", 0x545459),
            ("iPhone SE 金色", "frame_iphonesegold", 0xD6BFAA),
            ("iPhone SE 玫瑰金色", "frame_iphoneserosegold", 0xE2C2BC),
            ("iPhone SE 银色", "frame_iphonesesilver", 0xCDCED2),
            ("iPhone SE 深空灰色", "frame_iphonesespacegray", 0x8F9194),
            ("iPhone SE（第 2 代） 黑色", "frame_iphonese2ndgenerationblack", 0x3A3A3B),
            ("iPhone SE（第 2 代） 红色", "frame_iphonese2ndgenerationred", 0x97393D),
            ("iPhone SE（第 2 代） 白色", "frame_iphonese2ndgenerationwhite", 0xBCBDBE),
            ("iPhone SE（第 1 代） 银色", "frame_iphonesesilver5222a7", 0xCDCED2),
            ("iPhone SE（第 1 代） 玫瑰金色", "frame_iphoneserosegold1dfba0", 0xE2C2BC),
            ("iPhone SE（第 1 代） 深空灰色", "frame_iphonesespacegray6996fb", 0x8F9194),
            ("iPhone SE（第 1 代） 金色", "frame_iphonesegoldab718c", 0xD6BFAA),
        ]),
        group("iPhone 5c / 5s", .classicPhone, [
            ("iPhone 5c 蓝色", "frame_iphone5cblue", 0x45B8F3),
            ("iPhone 5c 绿色", "frame_iphone5cgreen", 0x91DC5F),
            ("iPhone 5c 粉色", "frame_iphone5cred", 0xFC706F),
            ("iPhone 5c 白色", "frame_iphone5cwhite", 0xE6E6E6),
            ("iPhone 5c 黄色", "frame_iphone5cyellow", 0xF9E75C),
            ("iPhone 5s 金色", "frame_iphone5sgold", 0xDDD6C6),
            ("iPhone 5s 银色", "frame_iphone5ssilver", 0xD5D6D5),
            ("iPhone 5s 深空灰色", "frame_iphone5sspacegray", 0x878789),
        ]),
        group("iPhone Duo", .duo, [
            ("iPhone Duo 内屏 午夜色", "frame_iphoneduoinnernightsky", 0x262E35),
            ("iPhone Duo 内屏 星光色", "frame_iphoneduoinnerstarwhite", 0xEDE5D7),
            ("iPhone Duo 外屏 午夜色", "frame_iphoneduoouternightsky", 0x2F3849),
            ("iPhone Duo 外屏 星光色", "frame_iphoneduoouterstarwhite", 0xEDE5D7),
        ]),
        group("iPad Pro", .pad, [
            ("iPad Pro 12.9 英寸（第 2 代） 金色", "frame_ipadprogold", 0xF5E9DC),
            ("iPad Pro 12.9 英寸（第 2 代） 银色", "frame_ipadprosilver", 0xE3E5E4),
            ("iPad Pro 12.9 英寸（第 2 代） 深空灰色", "frame_ipadprospacegray", 0x4C4C4D),
            ("iPad Pro 10.5 英寸 金色", "frame_ipadpro105inchgold", 0xF5E3D3),
            ("iPad Pro 10.5 英寸 银色", "frame_ipadpro105inchsilver", 0xD7D7D8),
            ("iPad Pro 10.5 英寸 深空灰色", "frame_ipadpro105inchspacegray", 0x76767B),
            ("iPad Pro 11 英寸 银色", "frame_ipadpro11inchsilver", 0xD8D9DB),
            ("iPad Pro 11 英寸 深空灰色", "frame_ipadpro11inchspacegray", 0x383838),
            ("iPad Pro 12.9 英寸（第 3 代） 银色", "frame_ipadpro129inch3rdgenerationsilver", 0xD8D9DB),
            ("iPad Pro 12.9 英寸（第 3 代） 深空灰色", "frame_ipadpro129inch3rdgenerationspacegray", 0x383838),
            ("iPad Pro 12.9 英寸（第 4 代） 银色", "frame_ipadpro129inch4thgenerationsilver", 0xD8D9DB),
            ("iPad Pro 12.9 英寸（第 4 代） 深空灰色", "frame_ipadpro129inch4thgenerationspacegray", 0x383838),
            ("13 英寸 iPad Pro (M5) 深空黑色", "frame_ipadpro13inchm5black", 0x242324),
            ("13 英寸 iPad Pro (M5) 银色", "frame_ipadpro13inchm5silver", 0xD8D9DB),
            ("11 英寸 iPad Pro (M5) 银色", "frame_ipadpro11inchm5silver", 0xD8D9DB),
            ("11 英寸 iPad Pro (M5) 深空黑色", "frame_ipadpro11inchm5spaceblack", 0x272627),
            ("iPad Pro 11 英寸（第 3 代） 银色", "frame_ipadpro11inch3rdgenerationsilver", 0xD8D9DB),
            ("11 英寸 iPad Pro (M4) 深空黑色", "frame_ipadpro11inchm4spaceblack", 0x222222),
            ("iPad Pro 11 英寸（第 3 代） 深空灰色", "frame_ipadpro11inch3rdgenerationspacegray", 0x383838),
            ("11 英寸 iPad Pro (M4) 银色", "frame_ipadpro11inchm4silver", 0xD8D9DB),
            ("13 英寸 iPad Pro (M4) 银色", "frame_ipadpro13inchm4silver", 0xD8D9DB),
            ("13 英寸 iPad Pro (M4) 深空黑色", "frame_ipadpro13inchm4spaceblack", 0x323033),
        ]),
        group("iPad Air", .pad, [
            ("iPad Air（第 3 代） 金色", "frame_ipadair2019gold", 0xF5E3D3),
            ("iPad Air（第 3 代） 银色", "frame_ipadair2019silver", 0xD7D7D8),
            ("iPad Air（第 3 代） 深空灰色", "frame_ipadair2019spacegray", 0x76767B),
            ("iPad Air 2 金色", "frame_ipadair2gold", 0xD6C5B2),
            ("iPad Air 2 银色", "frame_ipadair2silver", 0xC5C7C6),
            ("iPad Air 2 深空灰色", "frame_ipadair2spacegray", 0x56555A),
            ("iPad Air（第 4 代） 绿色", "frame_ipadair2020greenportrait", 0x2C2C2C),
            ("iPad Air（第 4 代） 玫瑰金色", "frame_ipadair2020rosegoldportrait", 0xE0B6A8),
            ("iPad Air（第 4 代） 银色", "frame_ipadair2020silverportrait", 0xD8D9DB),
            ("iPad Air（第 4 代） 天蓝色", "frame_ipadair2020skyblueportrait", 0x8FC5DD),
            ("iPad Air（第 4 代） 深空灰色", "frame_ipadair2020spacegrayportrait", 0x2C2C2C),
            ("11 英寸 iPad Air (M4) 深空灰色", "frame_ipadair11inchm4spacegray", 0x4B4A4B),
            ("13 英寸 iPad Air (M4) 深空灰色", "frame_ipadair13inchm4spacegray", 0x3C3B3C),
            ("11 英寸 iPad Air (M4) 紫色", "frame_ipadair11inchm4purple", 0x8E7E96),
            ("13 英寸 iPad Air (M4) 蓝色", "frame_ipadair13inchm4blue", 0x7A96B8),
            ("11 英寸 iPad Air (M4) 星光色", "frame_ipadair11inchm4starlight", 0xF0EDE4),
            ("13 英寸 iPad Air (M4) 星光色", "frame_ipadair13inchm4starlight", 0xF0EDE4),
            ("11 英寸 iPad Air (M4) 蓝色", "frame_ipadair11inchm4blue", 0x7A96B8),
            ("13 英寸 iPad Air (M4) 紫色", "frame_ipadair13inchm4purple", 0x8E7E96),
            ("iPad Air（第 5 代） 深空灰色", "frame_ipadair5thgenerationspacegray", 0x2B2A2B),
            ("11 英寸 iPad Air (M2) 蓝色", "frame_ipadair11inchm2blue", 0x7A96B8),
            ("11 英寸 iPad Air (M2) 深空灰色", "frame_ipadair11inchm2spacegray", 0x6B6B70),
            ("11 英寸 iPad Air (M2) 紫色", "frame_ipadair11inchm2purple", 0x8E7E96),
            ("13 英寸 iPad Air (M2) 紫色", "frame_ipadair13inchm2purple", 0x8E7E96),
            ("11 英寸 iPad Air (M2) 星光色", "frame_ipadair11inchm2starlight", 0xF0EDE4),
            ("13 英寸 iPad Air (M2) 深空灰色", "frame_ipadair13inchm2spacegray", 0x505151),
            ("13 英寸 iPad Air (M2) 星光色", "frame_ipadair13inchm2starlight", 0xF0EDE4),
            ("13 英寸 iPad Air (M2) 蓝色", "frame_ipadair13inchm2blue", 0x7A96B8),
        ]),
        group("iPad", .pad, [
            ("iPad（第 7 代） 金色", "frame_ipad102gold", 0xF9E3D3),
            ("iPad（第 7 代） 银色", "frame_ipad102silver", 0xD0D0D2),
            ("iPad（第 7 代） 深空灰色", "frame_ipad102spacegray", 0x88888F),
            ("iPad（第 10 代） 蓝色", "frame_ipad10thgenerationblue", 0x7A96B8),
            ("iPad（第 10 代） 黄色", "frame_ipad10thgenerationyellow", 0xEBE4C7),
            ("iPad（第 10 代） 粉色", "frame_ipad10thgenerationpink", 0xE6C8CA),
            ("iPad（第 10 代） 银色", "frame_ipad10thgenerationsilver", 0xD8D9DB),
        ]),
        group("iPad mini", .pad, [
            ("iPad mini（第 5 代） 金色", "frame_ipadmini2019gold", 0xFADECD),
            ("iPad mini（第 5 代） 银色", "frame_ipadmini2019silver", 0xF0F0F1),
            ("iPad mini（第 5 代） 深空灰色", "frame_ipadmini2019spacegray", 0x8C8D93),
            ("iPad mini 4 金色", "frame_ipadmini4gold", 0xD4C5A9),
            ("iPad mini 4 银色", "frame_ipadmini4silver", 0xC5C7C6),
            ("iPad mini 4 深空灰色", "frame_ipadmini4spacegray", 0x88888A),
            ("iPad mini (A20 Pro) 午夜色", "frame_ipadminia20promidnight", 0x3B4046),
            ("iPad mini (A20 Pro) 星光色", "frame_ipadminia20prostarlight", 0xF0EDE4),
            ("iPad mini (A17 Pro) 星光色", "frame_ipadminia17prostarlight", 0xF0EDE4),
            ("iPad mini（第 6 代） 星光色", "frame_ipadmini6thgenerationstarlight", 0xF0EDE4),
        ]),
    ]

    // MARK: - 分级目录（选壳页用）

    /// 一个「代」：同一批发售的机型 + 它们的全部官方配色。
    struct DeviceShellGeneration: Identifiable {
        var id: String { title }
        let title: String
        let devices: [DeviceShell]
    }

    /// 选壳页顶层大类：iPhone / iPad。
    struct DeviceShellCategory: Identifiable {
        enum Kind: String, CaseIterable, Identifiable {
            case iPhone = "iPhone"
            case iPad = "iPad"
            var id: String { rawValue }
            var symbolName: String { self == .iPhone ? "iphone" : "ipad" }
        }

        var id: String { kind.rawValue }
        let kind: Kind
        let generations: [DeviceShellGeneration]
        var title: String { kind.rawValue }
    }

    /// iPhone 代际：按发布年份由新到旧。同年发布的两条产品线合并为一代
    /// （iPhone 17 系列与 iPhone Air 同为 2025 年秋季）。
    /// 用展示名前缀匹配，避免动到 groups / screenRects 的原始条目顺序。
    private static let iPhoneGenerationSpecs: [(String, [String])] = [
        ("iPhone 18 系列", ["iPhone 18 "]),
        ("iPhone 17 系列 · iPhone Air", ["iPhone 17 ", "iPhone Air "]),
        ("iPhone 16 系列", ["iPhone 16 "]),
        ("iPhone 15 系列", ["iPhone 15 "]),
        ("iPhone 14 系列", ["iPhone 14 "]),
        ("iPhone 13 系列", ["iPhone 13 "]),
        ("iPhone 12 系列", ["iPhone 12 "]),
        ("iPhone 11 系列", ["iPhone 11 "]),
        ("iPhone X / XS / XR", ["iPhone X ", "iPhone XS", "iPhone XR"]),
        ("iPhone 8 / 7 / 6s / SE", ["iPhone 8 ", "iPhone 7 ", "iPhone 6s", "iPhone SE"]),
        ("iPhone 5c / 5s", ["iPhone 5c", "iPhone 5s"]),
        ("iPhone Duo（概念机型）", ["iPhone Duo"]),
    ]

    /// iPad 代际：先按产品线（Pro → Air → iPad → mini），产品线内按发布顺序由新到旧。
    /// 用 resourceName 子串精确匹配，覆盖面已按 67 款内置素材逐一核对。
    private static let iPadGenerationSpecs: [(String, [String])] = [
        ("iPad Pro · M5", ["ipadpro13inchm5", "ipadpro11inchm5"]),
        ("iPad Pro · M4", ["ipadpro11inchm4", "ipadpro13inchm4"]),
        ("iPad Pro 11 英寸（第 3 代）", ["ipadpro11inch3rdgeneration"]),
        ("iPad Pro 12.9 英寸（第 4 代）", ["ipadpro129inch4thgeneration"]),
        ("iPad Pro 12.9 英寸（第 3 代）/ 11 英寸", ["ipadpro129inch3rdgeneration", "ipadpro11inchsilver", "ipadpro11inchspacegray"]),
        ("iPad Pro 12.9 英寸（第 2 代）/ 10.5 英寸", ["ipadprogold", "ipadprosilver", "ipadprospacegray", "ipadpro105inch"]),
        ("iPad Air · M4", ["ipadair11inchm4", "ipadair13inchm4"]),
        ("iPad Air · M2", ["ipadair11inchm2", "ipadair13inchm2"]),
        ("iPad Air（第 5 代）", ["ipadair5thgeneration"]),
        ("iPad Air（第 4 代）", ["ipadair2020"]),
        ("iPad Air（第 3 代）", ["ipadair2019"]),
        ("iPad Air 2", ["ipadair2"]),
        ("iPad（第 10 代）", ["ipad10thgeneration"]),
        ("iPad（第 7 代）", ["ipad102"]),
        ("iPad mini · A20 Pro", ["ipadminia20pro"]),
        ("iPad mini · A17 Pro", ["ipadminia17pro"]),
        ("iPad mini（第 6 代）", ["ipadmini6thgeneration"]),
        ("iPad mini（第 5 代）", ["ipadmini2019"]),
        ("iPad mini 4", ["ipadmini4"]),
    ]

    /// 分级目录。规则未覆盖的条目统一落到「其他机型」，保证 255 款一款不丢、一款不重。
    static let categories: [DeviceShellCategory] = {
        let allDevices = groups.flatMap(\.devices)
        // 两大类先分流，避免 iPad 规则误吃到 iPhone 条目（反之亦然）。
        let phonePool = allDevices.filter { $0.family != .pad }
        let padPool = allDevices.filter { $0.family == .pad }
        func build(_ specs: [(String, [String])], from pool: [DeviceShell],
                   matches: (DeviceShell, String) -> Bool) -> [DeviceShellGeneration] {
            var used = Set<String>()
            var result: [DeviceShellGeneration] = []
            for (title, keys) in specs {
                let devices = pool.filter { device in
                    !used.contains(device.resourceName) && keys.contains { matches(device, $0) }
                }
                guard !devices.isEmpty else { continue }
                used.formUnion(devices.map(\.resourceName))
                result.append(DeviceShellGeneration(title: title, devices: devices))
            }
            let rest = pool.filter { !used.contains($0.resourceName) }
            if !rest.isEmpty {
                result.append(DeviceShellGeneration(title: "其他机型", devices: rest))
            }
            return result
        }
        return [
            DeviceShellCategory(kind: .iPhone,
                                generations: build(iPhoneGenerationSpecs, from: phonePool) { $0.name.hasPrefix($1) }),
            DeviceShellCategory(kind: .iPad,
                                generations: build(iPadGenerationSpecs, from: padPool) { $0.resourceName.contains($1) }),
        ]
    }()

    static let all: [DeviceShell] = groups.flatMap(\.devices)

    static let defaultShell: DeviceShell = groups[0].devices[0]

    /// 每款内置机壳的**权威屏幕区**（左上原点，单位 = 素材 PNG 像素）。
    /// 不用运行时 alpha 检测：真机壳 PNG 的屏幕区上方有灵动岛/听筒等不透明装饰，
    /// 「中心像素四向扩散 + 行采样」会在灵动岛那一行提前停下，把上边界判低约 145px。
    /// 数据来源：iPhoneMirror `apple-device-frames.json`（screenX/Y/Width/Height），
    /// 无元数据项由同批 PNG 的边界连通透明区实测得到，可逐款核验。
    static let screenRects: [String: CGRect] = [
        "frame_ipad102gold": CGRect(x: 96, y: 225, width: 1620, height: 2160),
        "frame_ipad102silver": CGRect(x: 96, y: 225, width: 1620, height: 2160),
        "frame_ipad102spacegray": CGRect(x: 96, y: 225, width: 1620, height: 2160),
        "frame_ipad10thgenerationblue": CGRect(x: 200, y: 200, width: 1640, height: 2360),
        "frame_ipad10thgenerationpink": CGRect(x: 200, y: 200, width: 1640, height: 2360),
        "frame_ipad10thgenerationsilver": CGRect(x: 200, y: 200, width: 1640, height: 2360),
        "frame_ipad10thgenerationyellow": CGRect(x: 200, y: 200, width: 1640, height: 2360),
        "frame_ipadair11inchm2blue": CGRect(x: 120, y: 120, width: 1640, height: 2360),
        "frame_ipadair11inchm2purple": CGRect(x: 120, y: 120, width: 1640, height: 2360),
        "frame_ipadair11inchm2spacegray": CGRect(x: 120, y: 120, width: 1640, height: 2360),
        "frame_ipadair11inchm2starlight": CGRect(x: 120, y: 120, width: 1640, height: 2360),
        "frame_ipadair11inchm4blue": CGRect(x: 130, y: 130, width: 1640, height: 2360),
        "frame_ipadair11inchm4purple": CGRect(x: 130, y: 130, width: 1640, height: 2360),
        "frame_ipadair11inchm4spacegray": CGRect(x: 130, y: 130, width: 1640, height: 2360),
        "frame_ipadair11inchm4starlight": CGRect(x: 130, y: 130, width: 1640, height: 2360),
        "frame_ipadair13inchm2blue": CGRect(x: 100, y: 100, width: 2048, height: 2732),
        "frame_ipadair13inchm2purple": CGRect(x: 100, y: 100, width: 2048, height: 2732),
        "frame_ipadair13inchm2spacegray": CGRect(x: 100, y: 100, width: 2048, height: 2732),
        "frame_ipadair13inchm2starlight": CGRect(x: 100, y: 100, width: 2048, height: 2732),
        "frame_ipadair13inchm4blue": CGRect(x: 126, y: 124, width: 2048, height: 2732),
        "frame_ipadair13inchm4purple": CGRect(x: 126, y: 124, width: 2048, height: 2732),
        "frame_ipadair13inchm4spacegray": CGRect(x: 126, y: 124, width: 2048, height: 2732),
        "frame_ipadair13inchm4starlight": CGRect(x: 126, y: 124, width: 2048, height: 2732),
        "frame_ipadair2019gold": CGRect(x: 73, y: 192, width: 1668, height: 2224),
        "frame_ipadair2019silver": CGRect(x: 73, y: 192, width: 1668, height: 2224),
        "frame_ipadair2019spacegray": CGRect(x: 73, y: 192, width: 1668, height: 2224),
        "frame_ipadair2020greenportrait": CGRect(x: 110, y: 114, width: 1640, height: 2360),
        "frame_ipadair2020rosegoldportrait": CGRect(x: 110, y: 114, width: 1640, height: 2360),
        "frame_ipadair2020silverportrait": CGRect(x: 110, y: 114, width: 1640, height: 2360),
        "frame_ipadair2020skyblueportrait": CGRect(x: 110, y: 114, width: 1640, height: 2360),
        "frame_ipadair2020spacegrayportrait": CGRect(x: 110, y: 114, width: 1640, height: 2360),
        "frame_ipadair2gold": CGRect(x: 112, y: 224, width: 1536, height: 2048),
        "frame_ipadair2silver": CGRect(x: 112, y: 224, width: 1536, height: 2048),
        "frame_ipadair2spacegray": CGRect(x: 111, y: 224, width: 1536, height: 2048),
        "frame_ipadair5thgenerationspacegray": CGRect(x: 141, y: 140, width: 1640, height: 2360),
        "frame_ipadmini2019gold": CGRect(x: 96, y: 279, width: 1536, height: 2048),
        "frame_ipadmini2019silver": CGRect(x: 96, y: 279, width: 1536, height: 2048),
        "frame_ipadmini2019spacegray": CGRect(x: 96, y: 279, width: 1536, height: 2048),
        "frame_ipadmini4gold": CGRect(x: 96, y: 278, width: 1536, height: 2048),
        "frame_ipadmini4silver": CGRect(x: 96, y: 278, width: 1536, height: 2048),
        "frame_ipadmini4spacegray": CGRect(x: 96, y: 278, width: 1536, height: 2048),
        "frame_ipadmini6thgenerationstarlight": CGRect(x: 146, y: 142, width: 1488, height: 2266),
        "frame_ipadminia17prostarlight": CGRect(x: 199, y: 200, width: 1489, height: 2266),
        "frame_ipadminia20promidnight": CGRect(x: 130, y: 130, width: 1512, height: 2316),
        "frame_ipadminia20prostarlight": CGRect(x: 130, y: 130, width: 1512, height: 2316),
        "frame_ipadpro105inchgold": CGRect(x: 73, y: 192, width: 1668, height: 2224),
        "frame_ipadpro105inchsilver": CGRect(x: 73, y: 192, width: 1668, height: 2224),
        "frame_ipadpro105inchspacegray": CGRect(x: 73, y: 192, width: 1668, height: 2224),
        "frame_ipadpro11inch3rdgenerationsilver": CGRect(x: 200, y: 200, width: 1668, height: 2388),
        "frame_ipadpro11inch3rdgenerationspacegray": CGRect(x: 200, y: 200, width: 1668, height: 2388),
        "frame_ipadpro11inchm4silver": CGRect(x: 99, y: 100, width: 1668, height: 2420),
        "frame_ipadpro11inchm4spaceblack": CGRect(x: 99, y: 100, width: 1668, height: 2420),
        "frame_ipadpro11inchm5silver": CGRect(x: 106, y: 110, width: 1668, height: 2420),
        "frame_ipadpro11inchm5spaceblack": CGRect(x: 106, y: 110, width: 1668, height: 2420),
        "frame_ipadpro11inchsilver": CGRect(x: 95, y: 100, width: 1668, height: 2388),
        "frame_ipadpro11inchspacegray": CGRect(x: 95, y: 100, width: 1668, height: 2388),
        "frame_ipadpro129inch3rdgenerationsilver": CGRect(x: 96, y: 102, width: 2048, height: 2732),
        "frame_ipadpro129inch3rdgenerationspacegray": CGRect(x: 96, y: 102, width: 2048, height: 2732),
        "frame_ipadpro129inch4thgenerationsilver": CGRect(x: 96, y: 102, width: 2048, height: 2732),
        "frame_ipadpro129inch4thgenerationspacegray": CGRect(x: 96, y: 102, width: 2048, height: 2732),
        "frame_ipadpro13inchm4silver": CGRect(x: 100, y: 100, width: 2064, height: 2752),
        "frame_ipadpro13inchm4spaceblack": CGRect(x: 100, y: 100, width: 2064, height: 2752),
        "frame_ipadpro13inchm5black": CGRect(x: 118, y: 124, width: 2064, height: 2752),
        "frame_ipadpro13inchm5silver": CGRect(x: 118, y: 124, width: 2064, height: 2752),
        "frame_ipadprogold": CGRect(x: 119, y: 216, width: 2048, height: 2732),
        "frame_ipadprosilver": CGRect(x: 119, y: 216, width: 2048, height: 2732),
        "frame_ipadprospacegray": CGRect(x: 119, y: 216, width: 2048, height: 2732),
        "frame_iphone11black": CGRect(x: 75, y: 71, width: 828, height: 1792),
        "frame_iphone11green": CGRect(x: 75, y: 71, width: 828, height: 1792),
        "frame_iphone11progold": CGRect(x: 85, y: 77, width: 1125, height: 2436),
        "frame_iphone11promaxgold": CGRect(x: 86, y: 78, width: 1242, height: 2688),
        "frame_iphone11promaxmidnightgreen": CGRect(x: 86, y: 78, width: 1242, height: 2688),
        "frame_iphone11promaxsilver": CGRect(x: 86, y: 78, width: 1242, height: 2688),
        "frame_iphone11promaxspacegray": CGRect(x: 86, y: 78, width: 1242, height: 2688),
        "frame_iphone11promidnightgreen": CGRect(x: 85, y: 77, width: 1125, height: 2436),
        "frame_iphone11prosilver": CGRect(x: 85, y: 77, width: 1125, height: 2436),
        "frame_iphone11prospacegray": CGRect(x: 85, y: 77, width: 1125, height: 2436),
        "frame_iphone11purple": CGRect(x: 75, y: 71, width: 828, height: 1792),
        "frame_iphone11red": CGRect(x: 75, y: 71, width: 828, height: 1792),
        "frame_iphone11white": CGRect(x: 75, y: 71, width: 828, height: 1792),
        "frame_iphone11yellow": CGRect(x: 75, y: 71, width: 828, height: 1792),
        "frame_iphone12black": CGRect(x: 72, y: 63, width: 1170, height: 2532),
        "frame_iphone12blue": CGRect(x: 72, y: 63, width: 1170, height: 2532),
        "frame_iphone12green": CGRect(x: 72, y: 63, width: 1170, height: 2532),
        "frame_iphone12miniblack": CGRect(x: 70, y: 59, width: 1080, height: 2340),
        "frame_iphone12miniblue": CGRect(x: 70, y: 59, width: 1080, height: 2340),
        "frame_iphone12minigreen": CGRect(x: 70, y: 59, width: 1080, height: 2340),
        "frame_iphone12minired": CGRect(x: 70, y: 59, width: 1080, height: 2340),
        "frame_iphone12miniwhite": CGRect(x: 70, y: 59, width: 1080, height: 2340),
        "frame_iphone12progold": CGRect(x: 72, y: 63, width: 1170, height: 2532),
        "frame_iphone12prographite": CGRect(x: 72, y: 63, width: 1170, height: 2532),
        "frame_iphone12promaxgold": CGRect(x: 74, y: 62, width: 1284, height: 2778),
        "frame_iphone12promaxgraphite": CGRect(x: 74, y: 62, width: 1284, height: 2778),
        "frame_iphone12promaxpacificblue": CGRect(x: 74, y: 62, width: 1284, height: 2778),
        "frame_iphone12promaxsilver": CGRect(x: 74, y: 62, width: 1284, height: 2778),
        "frame_iphone12propacificblue": CGRect(x: 72, y: 63, width: 1170, height: 2532),
        "frame_iphone12prosilver": CGRect(x: 72, y: 63, width: 1170, height: 2532),
        "frame_iphone12red": CGRect(x: 72, y: 63, width: 1170, height: 2532),
        "frame_iphone12white": CGRect(x: 72, y: 63, width: 1170, height: 2532),
        "frame_iphone13blue": CGRect(x: 72, y: 64, width: 1170, height: 2532),
        "frame_iphone13midnight": CGRect(x: 72, y: 64, width: 1170, height: 2532),
        "frame_iphone13miniblue": CGRect(x: 71, y: 63, width: 1080, height: 2340),
        "frame_iphone13minimidnight": CGRect(x: 74, y: 66, width: 1080, height: 2340),
        "frame_iphone13minipink": CGRect(x: 71, y: 63, width: 1080, height: 2340),
        "frame_iphone13minired": CGRect(x: 71, y: 63, width: 1080, height: 2340),
        "frame_iphone13ministarlight": CGRect(x: 71, y: 63, width: 1080, height: 2340),
        "frame_iphone13pink": CGRect(x: 72, y: 64, width: 1170, height: 2532),
        "frame_iphone13progold": CGRect(x: 74, y: 62, width: 1170, height: 2532),
        "frame_iphone13prographite": CGRect(x: 74, y: 62, width: 1170, height: 2532),
        "frame_iphone13promaxgold": CGRect(x: 75, y: 70, width: 1284, height: 2778),
        "frame_iphone13promaxgraphite": CGRect(x: 75, y: 69, width: 1284, height: 2778),
        "frame_iphone13promaxsierrablue": CGRect(x: 74, y: 69, width: 1284, height: 2778),
        "frame_iphone13promaxsilver": CGRect(x: 75, y: 69, width: 1284, height: 2778),
        "frame_iphone13prosierrablue": CGRect(x: 74, y: 62, width: 1170, height: 2532),
        "frame_iphone13prosilver": CGRect(x: 74, y: 63, width: 1170, height: 2532),
        "frame_iphone13red": CGRect(x: 72, y: 64, width: 1170, height: 2532),
        "frame_iphone13starlight": CGRect(x: 72, y: 64, width: 1170, height: 2532),
        "frame_iphone14blue": CGRect(x: 73, y: 60, width: 1172, height: 2534),
        "frame_iphone14midnight": CGRect(x: 73, y: 60, width: 1172, height: 2534),
        "frame_iphone14plusblue": CGRect(x: 73, y: 59, width: 1286, height: 2780),
        "frame_iphone14plusmidnight": CGRect(x: 73, y: 59, width: 1286, height: 2780),
        "frame_iphone14pluspurple": CGRect(x: 73, y: 59, width: 1286, height: 2780),
        "frame_iphone14plusred": CGRect(x: 73, y: 59, width: 1286, height: 2780),
        "frame_iphone14plusstarlight": CGRect(x: 73, y: 59, width: 1286, height: 2780),
        "frame_iphone14problack": CGRect(x: 67, y: 57, width: 1181, height: 2558),
        "frame_iphone14progold": CGRect(x: 67, y: 57, width: 1181, height: 2558),
        "frame_iphone14promaxblack": CGRect(x: 66, y: 54, width: 1292, height: 2798),
        "frame_iphone14promaxgold": CGRect(x: 66, y: 54, width: 1292, height: 2798),
        "frame_iphone14promaxpurple": CGRect(x: 66, y: 54, width: 1292, height: 2798),
        "frame_iphone14promaxsilver": CGRect(x: 66, y: 54, width: 1292, height: 2798),
        "frame_iphone14propurple": CGRect(x: 67, y: 57, width: 1181, height: 2558),
        "frame_iphone14prosilver": CGRect(x: 67, y: 57, width: 1181, height: 2558),
        "frame_iphone14purple": CGRect(x: 73, y: 60, width: 1172, height: 2534),
        "frame_iphone14red": CGRect(x: 73, y: 60, width: 1172, height: 2534),
        "frame_iphone14starlight": CGRect(x: 73, y: 60, width: 1172, height: 2534),
        "frame_iphone15black": CGRect(x: 120, y: 120, width: 1179, height: 2556),
        "frame_iphone15blue": CGRect(x: 120, y: 120, width: 1179, height: 2556),
        "frame_iphone15green": CGRect(x: 120, y: 120, width: 1179, height: 2556),
        "frame_iphone15pink": CGRect(x: 120, y: 120, width: 1179, height: 2556),
        "frame_iphone15plusblack": CGRect(x: 120, y: 120, width: 1290, height: 2796),
        "frame_iphone15plusblue": CGRect(x: 120, y: 120, width: 1290, height: 2796),
        "frame_iphone15plusgreen": CGRect(x: 120, y: 120, width: 1290, height: 2796),
        "frame_iphone15pluspink": CGRect(x: 120, y: 120, width: 1290, height: 2796),
        "frame_iphone15plusyellow": CGRect(x: 120, y: 120, width: 1290, height: 2796),
        "frame_iphone15problacktitanium": CGRect(x: 120, y: 120, width: 1179, height: 2556),
        "frame_iphone15probluetitanium": CGRect(x: 120, y: 120, width: 1179, height: 2556),
        "frame_iphone15promaxblacktitanium": CGRect(x: 120, y: 120, width: 1290, height: 2796),
        "frame_iphone15promaxbluetitanium": CGRect(x: 120, y: 120, width: 1290, height: 2796),
        "frame_iphone15promaxnaturaltitanium": CGRect(x: 120, y: 120, width: 1290, height: 2796),
        "frame_iphone15promaxwhitetitanium": CGRect(x: 120, y: 120, width: 1290, height: 2796),
        "frame_iphone15pronaturaltitanium": CGRect(x: 120, y: 120, width: 1179, height: 2556),
        "frame_iphone15prowhitetitanium": CGRect(x: 120, y: 120, width: 1179, height: 2556),
        "frame_iphone15yellow": CGRect(x: 120, y: 120, width: 1179, height: 2556),
        "frame_iphone16black": CGRect(x: 90, y: 90, width: 1179, height: 2556),
        "frame_iphone16pink": CGRect(x: 90, y: 90, width: 1179, height: 2556),
        "frame_iphone16plusblack": CGRect(x: 90, y: 87, width: 1290, height: 2796),
        "frame_iphone16pluspink": CGRect(x: 90, y: 87, width: 1290, height: 2796),
        "frame_iphone16plusteal": CGRect(x: 90, y: 87, width: 1290, height: 2796),
        "frame_iphone16plusultramarine": CGRect(x: 90, y: 87, width: 1290, height: 2796),
        "frame_iphone16pluswhite": CGRect(x: 90, y: 87, width: 1290, height: 2796),
        "frame_iphone16problacktitanium": CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone16prodeserttitanium": CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone16promaxblacktitanium": CGRect(x: 75, y: 66, width: 1320, height: 2868),
        "frame_iphone16promaxdeserttitanium": CGRect(x: 75, y: 66, width: 1320, height: 2868),
        "frame_iphone16promaxnaturaltitanium": CGRect(x: 75, y: 66, width: 1320, height: 2868),
        "frame_iphone16promaxwhitetitanium": CGRect(x: 75, y: 66, width: 1320, height: 2868),
        "frame_iphone16pronaturaltitanium": CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone16prowhitetitanium": CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone16teal": CGRect(x: 90, y: 90, width: 1179, height: 2556),
        "frame_iphone16ultramarine": CGRect(x: 90, y: 90, width: 1179, height: 2556),
        "frame_iphone16white": CGRect(x: 90, y: 90, width: 1179, height: 2556),
        "frame_iphone17black": CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone17lavender": CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone17mistblue": CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone17procosmicorange": CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone17prodeepblue": CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone17promaxcosmicorange": CGRect(x: 75, y: 66, width: 1320, height: 2868),
        "frame_iphone17promaxdeepblue": CGRect(x: 75, y: 66, width: 1320, height: 2868),
        "frame_iphone17promaxsilver": CGRect(x: 75, y: 66, width: 1320, height: 2868),
        "frame_iphone17prosilver": CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone17sage": CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone17white": CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone18problack": CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone18proburgundy": CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone18proglacier": CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone18promaxblack": CGRect(x: 75, y: 66, width: 1320, height: 2868),
        "frame_iphone18promaxburgundy": CGRect(x: 75, y: 66, width: 1320, height: 2868),
        "frame_iphone18promaxglacier": CGRect(x: 75, y: 66, width: 1320, height: 2868),
        "frame_iphone18promaxsilver": CGRect(x: 75, y: 66, width: 1320, height: 2868),
        "frame_iphone18prosilver": CGRect(x: 72, y: 69, width: 1206, height: 2622),
        "frame_iphone5cblue": CGRect(x: 67, y: 239, width: 640, height: 1136),
        "frame_iphone5cgreen": CGRect(x: 67, y: 239, width: 640, height: 1136),
        "frame_iphone5cred": CGRect(x: 67, y: 239, width: 640, height: 1136),
        "frame_iphone5cwhite": CGRect(x: 67, y: 239, width: 640, height: 1136),
        "frame_iphone5cyellow": CGRect(x: 67, y: 239, width: 640, height: 1136),
        "frame_iphone5sgold": CGRect(x: 64, y: 238, width: 640, height: 1136),
        "frame_iphone5ssilver": CGRect(x: 64, y: 238, width: 640, height: 1136),
        "frame_iphone5sspacegray": CGRect(x: 64, y: 238, width: 640, height: 1136),
        "frame_iphone6sgold": CGRect(x: 61, y: 228, width: 750, height: 1334),
        "frame_iphone6splusgold": CGRect(x: 102, y: 379, width: 1242, height: 2208),
        "frame_iphone6splusrosegold": CGRect(x: 102, y: 379, width: 1242, height: 2208),
        "frame_iphone6splussilver": CGRect(x: 102, y: 379, width: 1242, height: 2208),
        "frame_iphone6splusspacegray": CGRect(x: 102, y: 379, width: 1242, height: 2208),
        "frame_iphone6srosegold": CGRect(x: 61, y: 228, width: 750, height: 1334),
        "frame_iphone6ssilver": CGRect(x: 61, y: 228, width: 750, height: 1334),
        "frame_iphone6sspacegray": CGRect(x: 61, y: 228, width: 750, height: 1334),
        "frame_iphone7gold": CGRect(x: 61, y: 228, width: 750, height: 1334),
        "frame_iphone7jetblack": CGRect(x: 61, y: 228, width: 750, height: 1334),
        "frame_iphone7matteblack": CGRect(x: 61, y: 228, width: 750, height: 1334),
        "frame_iphone7plusgold": CGRect(x: 104, y: 380, width: 1242, height: 2208),
        "frame_iphone7plusjetblack": CGRect(x: 104, y: 380, width: 1242, height: 2208),
        "frame_iphone7plusmatteblack": CGRect(x: 104, y: 380, width: 1242, height: 2208),
        "frame_iphone7plusrosegold": CGRect(x: 104, y: 380, width: 1242, height: 2208),
        "frame_iphone7plussilver": CGRect(x: 104, y: 380, width: 1242, height: 2208),
        "frame_iphone7rosegold": CGRect(x: 61, y: 228, width: 750, height: 1334),
        "frame_iphone7silver": CGRect(x: 61, y: 228, width: 750, height: 1334),
        "frame_iphone8gold": CGRect(x: 61, y: 219, width: 750, height: 1334),
        "frame_iphone8plusgold": CGRect(x: 98, y: 335, width: 1242, height: 2208),
        "frame_iphone8plussilver": CGRect(x: 98, y: 335, width: 1242, height: 2208),
        "frame_iphone8plusspacegray": CGRect(x: 98, y: 335, width: 1242, height: 2208),
        "frame_iphone8silver": CGRect(x: 61, y: 219, width: 750, height: 1334),
        "frame_iphone8spacegray": CGRect(x: 61, y: 219, width: 750, height: 1334),
        "frame_iphoneaircloudwhite": CGRect(x: 100, y: 100, width: 1290, height: 2796),
        "frame_iphoneairlightgold": CGRect(x: 100, y: 100, width: 1290, height: 2796),
        "frame_iphoneairskyblue": CGRect(x: 100, y: 100, width: 1290, height: 2796),
        "frame_iphoneairspaceblack": CGRect(x: 100, y: 100, width: 1290, height: 2796),
        "frame_iphoneduoinnernightsky": CGRect(x: 120, y: 120, width: 2007, height: 2853),
        "frame_iphoneduoinnerstarwhite": CGRect(x: 120, y: 120, width: 2007, height: 2853),
        "frame_iphoneduoouternightsky": CGRect(x: 88, y: 80, width: 1398, height: 2034),
        "frame_iphoneduoouterstarwhite": CGRect(x: 88, y: 80, width: 1398, height: 2034),
        "frame_iphonese2ndgenerationblack": CGRect(x: 61, y: 219, width: 750, height: 1334),
        "frame_iphonese2ndgenerationred": CGRect(x: 61, y: 219, width: 750, height: 1334),
        "frame_iphonese2ndgenerationwhite": CGRect(x: 61, y: 219, width: 750, height: 1334),
        "frame_iphonesegold": CGRect(x: 64, y: 237, width: 640, height: 1136),
        "frame_iphonesegoldab718c": CGRect(x: 64, y: 237, width: 640, height: 1136),
        "frame_iphoneserosegold": CGRect(x: 64, y: 237, width: 640, height: 1136),
        "frame_iphoneserosegold1dfba0": CGRect(x: 64, y: 237, width: 640, height: 1136),
        "frame_iphonesesilver": CGRect(x: 64, y: 237, width: 640, height: 1136),
        "frame_iphonesesilver5222a7": CGRect(x: 64, y: 237, width: 640, height: 1136),
        "frame_iphonesespacegray": CGRect(x: 64, y: 237, width: 640, height: 1136),
        "frame_iphonesespacegray6996fb": CGRect(x: 64, y: 237, width: 640, height: 1136),
        "frame_iphonexrblue": CGRect(x: 75, y: 71, width: 828, height: 1792),
        "frame_iphonexrcoral": CGRect(x: 75, y: 71, width: 828, height: 1792),
        "frame_iphonexrred": CGRect(x: 75, y: 71, width: 828, height: 1792),
        "frame_iphonexrsilver": CGRect(x: 75, y: 71, width: 828, height: 1792),
        "frame_iphonexrspacegray": CGRect(x: 75, y: 71, width: 828, height: 1792),
        "frame_iphonexryellow": CGRect(x: 75, y: 71, width: 828, height: 1792),
        "frame_iphonexsgold": CGRect(x: 85, y: 77, width: 1125, height: 2436),
        "frame_iphonexsilver": CGRect(x: 85, y: 77, width: 1125, height: 2436),
        "frame_iphonexsmaxgold": CGRect(x: 86, y: 78, width: 1242, height: 2688),
        "frame_iphonexsmaxsilver": CGRect(x: 86, y: 78, width: 1242, height: 2688),
        "frame_iphonexsmaxspacegray": CGRect(x: 86, y: 78, width: 1242, height: 2688),
        "frame_iphonexspacegray": CGRect(x: 85, y: 77, width: 1125, height: 2436),
        "frame_iphonexssilver": CGRect(x: 85, y: 77, width: 1125, height: 2436),
        "frame_iphonexsspacegray": CGRect(x: 85, y: 77, width: 1125, height: 2436),
    ]
}
