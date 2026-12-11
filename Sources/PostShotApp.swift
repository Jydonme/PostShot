// SPDX-License-Identifier: AGPL-3.0-or-later
// PostShot 驿站截图 — 开源免费的 iOS 长截图拼接 App
// Copyright (C) 2026 PostShot contributors

import SwiftUI

@main
struct PostShotApp: App {
    @StateObject private var bridgeServer = FrameBridgeServer()
    @StateObject private var keepAlive    = AudioKeepAlive()
    @StateObject private var settings     = AppSettings()
    @StateObject private var presentation = AppPresentationCoordinator()
    // 录制是主入口：启动后默认停在「录制」页（tag 1），而不是「拼图」页。
    @State private var selectedTab = 1

    var body: some Scene {
        WindowGroup {
            TabView(selection: $selectedTab) {
                ContentView(selectedTab: $selectedTab)
                    .tabItem { Label("拼图", systemImage: "photo.on.rectangle.angled") }
                    .tag(0)
                CaptureView(server: bridgeServer)
                    .tabItem { Label("录制", systemImage: "record.circle") }
                    .tag(1)
                ShellStudioView()
                    .tabItem { Label("加壳", systemImage: "iphone") }
                    .tag(2)
            }
            .tint(DesignTokens.ink)
            .environmentObject(settings)
            .environmentObject(bridgeServer)
            .environmentObject(presentation)
            .onAppear(perform: appDidAppear)
            // 全 App 唯一的呈现锚点：TabView 内部不再挂任何 fullScreenCover。
            // Bool 驱动 + onDismiss 排队，避免 dismiss 写回把下一次 present 抵消。
            .fullScreenCover(isPresented: $presentation.showCover,
                             onDismiss: { presentation.didDismiss() }) {
                rootCover
            }
        }
    }

    @ViewBuilder
    private var rootCover: some View {
        switch presentation.coverKind {
        case .onboarding:
            OnboardingView { preferredTab in
                if let preferredTab {
                    selectedTab = preferredTab
                }
                presentation.finishOnboarding()
            }
            .environmentObject(settings)
        case .review:
            NavigationStack {
                CaptureReviewView(
                    store: bridgeServer.frameStore,
                    onCleanupRecordingCache: { bridgeServer.reset() }
                )
                .environmentObject(settings)
            }
        }
    }

    private func appDidAppear() {
        keepAlive.start()
        bridgeServer.onBroadcastStarted = {
            if selectedTab != 1 { selectedTab = 1 }
        }
        bridgeServer.onBroadcastReady = { [weak keepAlive, weak settings] in
            guard settings?.soundEnabled ?? true else { return }
            keepAlive?.playStartCue()
        }
        bridgeServer.onBroadcastFinished = {
            if selectedTab != 1 { selectedTab = 1 }
        }
        bridgeServer.start()

        if !settings.hasCompletedOnboarding {
            presentation.presentOnboardingIfNeeded()
        }
    }
}
