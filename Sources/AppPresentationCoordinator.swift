// SPDX-License-Identifier: AGPL-3.0-or-later
import SwiftUI

/// 根级呈现协调器（全 App 唯一的 fullScreenCover）。
///
/// 之前用 `fullScreenCover(item: $route)`：用户在拼接页点「返回」时，SwiftUI 会异步把
/// item 绑定写回 nil；紧接着点「进入编辑器拼接」写入的新 route 会被这次写回覆盖，
/// cover 不再呈现，界面就停在录制页的帧素材网格上——这正是「返回后再点只看到帧、
/// 必须切一次别的页面才生效」的真正原因。自动打开那次是首次呈现、没有 dismiss 写回
/// 竞态，所以它一直是正常的。
///
/// 现在改为 Bool 驱动 + `onDismiss` 回调里排队下一次呈现：dismiss 动画彻底结束后
/// （在下一个 run loop）才把 isPresented 置回 true，与 SwiftUI 的写回完全错开。
@MainActor
final class AppPresentationCoordinator: ObservableObject {
    enum CoverKind {
        case onboarding
        case review
    }

    /// fullScreenCover(isPresented:) 的绑定；用户关闭 cover 时 SwiftUI 会写回 false。
    @Published var showCover = false
    @Published private(set) var coverKind: CoverKind = .review
    @Published private(set) var reviewToken = 0

    /// cover 仍在屏幕上时收到的呈现请求，等 dismiss 完成后兑现。
    private var pending: (kind: CoverKind, token: Int)?

    func presentReview(token: Int) {
        if showCover {
            pending = (.review, token)
            return
        }
        present(.review, token: token)
    }

    func presentOnboardingIfNeeded() {
        guard !showCover, pending == nil else { return }
        present(.onboarding, token: 0)
    }

    /// 关闭引导页用；cover 的 dismiss 由 SwiftUI 触发 onDismiss。
    func finishOnboarding() {
        showCover = false
    }

    /// fullScreenCover 的 onDismiss：此时 dismiss 动画已结束、SwiftUI 写回已完成。
    func didDismiss() {
        let next = pending
        pending = nil
        showCover = false
        guard let next else { return }
        // 下一个 run loop 再呈现，彻底避开同一更新周期内的 dismiss/present 抵消。
        Task { @MainActor [weak self] in
            self?.present(next.kind, token: next.token)
        }
    }

    private func present(_ kind: CoverKind, token: Int) {
        coverKind = kind
        reviewToken = token
        showCover = true
    }
}
