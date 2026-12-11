// SPDX-License-Identifier: AGPL-3.0-or-later
import SwiftUI

/// 根级覆盖层协调器：**完全由自己的状态驱动，不使用任何 SwiftUI 呈现 Binding**。
///
/// 之前两版都挂在 `fullScreenCover` 上（先是 `item:`，后是 `isPresented:` + onDismiss 排队）。
/// 只要用 cover，SwiftUI 就会在 dismiss 时把绑定写回 false / nil，而这个写回的时机由
/// SwiftUI 内部事务决定，我们无法控制：
///   - `item:` 版：返回时写回 nil 会把紧接着写入的新 route 覆盖 → 稳定失败；
///   - `isPresented:` 版：onDismiss 里下一 run loop 置 true，若 SwiftUI 写回稍晚发生，
///     就会把 true 再冲成 false → 时有时无。
/// 两个写者抢同一个状态，必然是概率性结果，加延迟/排队都只是挪动竞态窗口。
///
/// 现在改为根级 ZStack 覆盖层：显示/隐藏只由本类的 Bool 决定，关闭按钮直接调
/// `dismissReview()`，SwiftUI 不再持有任何可写回的绑定。时序 100% 确定。
@MainActor
final class AppPresentationCoordinator: ObservableObject {
    @Published private(set) var isShowingReview = false
    @Published private(set) var isShowingOnboarding = false
    @Published private(set) var reviewToken = 0

    /// 直接进入拼接页。Bool 幂等：已显示时重复调用不会产生二次呈现或被吞掉。
    func presentReview(token: Int) {
        reviewToken = token
        isShowingReview = true
    }

    func dismissReview() {
        isShowingReview = false
    }

    func presentOnboardingIfNeeded() {
        guard !isShowingReview, !isShowingOnboarding else { return }
        isShowingOnboarding = true
    }

    func finishOnboarding() {
        isShowingOnboarding = false
    }
}
