// SPDX-License-Identifier: AGPL-3.0-or-later
import SwiftUI

/// 根级呈现路由。
///
/// 之前「录屏结束回 App 点进编辑器没反应、必须切一次别的页面才生效」的根因是：
/// TabView 上挂着 onboarding 的 fullScreenCover、录制 tab 内部又挂着 review 的
/// fullScreenCover，而 `onBroadcastFinished` 还会同时改 selectedTab。多个呈现请求
/// 与 tab 切换挤在同一帧时，挂在 tab 内容视图上的 cover 会被吞掉，但 @State 已经
/// 置位，直到视图重建（切 tab 回来）才被"兑现"。
///
/// 现在整个 App 只有 PostShotApp 的**一个** `fullScreenCover(item:)`，所有请求
/// 只写本协调器；呈现层级由根视图直接管理，与 tab 切换、scenePhase、导航栈是否
/// 就绪完全解耦。每次 present 都生成新的 UUID，保证是确定的一次呈现。
struct AppPresentationRoute: Identifiable {
    enum Kind {
        case onboarding
        case review
    }

    let id = UUID()
    let kind: Kind
    let token: Int
}

@MainActor
final class AppPresentationCoordinator: ObservableObject {
    // 必须可写：fullScreenCover(item:) 在用户下滑关闭时会把绑定置 nil。
    @Published var route: AppPresentationRoute?

    func presentReview(token: Int) {
        // 每次都是新 UUID，fullScreenCover(item:) 一定能观察到身份变化；
        // 不做「先清空再赋值」，避免同一更新周期内 dismiss + present 互相抵消。
        route = AppPresentationRoute(kind: .review, token: token)
    }

    func presentOnboardingIfNeeded() {
        guard route == nil else { return }
        route = AppPresentationRoute(kind: .onboarding, token: 0)
    }

    func dismiss() {
        route = nil
    }
}
