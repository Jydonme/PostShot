// SPDX-License-Identifier: AGPL-3.0-or-later
import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// 「截图加壳」tab：从相册选一张截图，套上可选的设备外壳后预览、保存或分享。
struct ShellStudioView: View {
    @StateObject private var vm = ShellStudioViewModel()
    @State private var showDevicePicker = false
    @State private var showFullscreenPreview = false
    @State private var showFrameImporter = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    previewCard
                    if vm.sourceImage != nil { controlsCard }
                    actionButtons
                    noteCard
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("截图加壳")
            .toolbar {
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button { showFrameImporter = true } label: {
                        Image(systemName: "square.dashed").foregroundStyle(.primary)
                    }
                    .accessibilityLabel("导入机壳 PNG")
                    if vm.sourceImage != nil {
                        Button {
                            showFullscreenPreview = false
                            vm.clearSelection()
                        } label: {
                            Image(systemName: "trash").foregroundStyle(.primary)
                        }
                        .accessibilityLabel("清除所选图片")
                    }
                    PhotosPicker(selection: $vm.pickerItem, matching: .images, photoLibrary: .shared()) {
                        Image(systemName: "plus").foregroundStyle(.primary)
                    }
                    .accessibilityLabel("从相册选图")
                }
            }
            .sheet(isPresented: $showDevicePicker) {
                DeviceShellPickerSheet(selection: $vm.shell)
            }
            .sheet(isPresented: $vm.isShowingShare) {
                if let url = vm.shareURL { ShareSheet(items: [url]) }
            }
            .fullScreenCover(isPresented: $showFullscreenPreview) {
                if let image = vm.renderedImage {
                    ShellFullscreenPreview(image: image) { showFullscreenPreview = false }
                }
            }
            .fileImporter(isPresented: $showFrameImporter,
                          allowedContentTypes: [.png],
                          allowsMultipleSelection: false) { result in
                switch result {
                case .success(let urls):
                    // fileImporter 的 success 总是 [URL]，即使 allowsMultipleSelection: false。
                    if let url = urls.first { vm.importCustomFrame(from: url) }
                case .failure(let error):
                    vm.reportImportError(error)
                }
            }
            .overlay(alignment: .top) {
                if let message = vm.toastMessage {
                    AppleToastBanner(message: message,
                                     systemImage: vm.toastIsError ? "exclamationmark.circle.fill" : "checkmark.circle.fill",
                                     tint: vm.toastIsError ? .orange : DesignTokens.success)
                        .padding(.top, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .allowsHitTesting(false)
                }
            }
            // 用 onChange 显式驱动，绝不在 @Published 的 didSet 里触发渲染：
            // SwiftUI 会在 body 重算时向 Picker / Binding 回写同值，didSet 无条件触发，
            // 与 render() 发布的 isRendering 形成主线程无限循环 → 选图后整页卡死。
            .onChange(of: vm.pickerItem) { _ in vm.loadPickedItem() }
            .onChange(of: vm.shell) { _ in vm.requestRender() }
            .onChange(of: vm.finish) { _ in vm.requestRender() }
            .onChange(of: vm.fitMode) { _ in vm.requestRender() }
        }
    }

    // MARK: - Preview

    private var previewCard: some View {
        ZStack {
            Color(.secondarySystemGroupedBackground)
            if vm.isLoading || vm.isRendering {
                ProgressView(vm.isLoading ? "正在读取图片…" : "正在生成外壳…")
            } else if let image = vm.renderedImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding(14)
                    .contentShape(Rectangle())
                    .onTapGesture { showFullscreenPreview = true }
            } else {
                AppleEmptyStateView(
                    systemImage: "iphone",
                    title: "选择一张截图",
                    subtitle: "从相册挑选图片，再挑选设备外壳，即可生成带壳截图。"
                )
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 380)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.cardCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DesignTokens.cardCornerRadius, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
        )
        .overlay(alignment: .bottomTrailing) {
            if let image = vm.renderedImage {
                Text("\(image.cgImage?.width ?? 0) × \(image.cgImage?.height ?? 0) px")
                    .font(.caption2.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(12)
            }
        }
        .overlay(alignment: .topTrailing) {
            if vm.renderedImage != nil {
                Button {
                    showFullscreenPreview = true
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                        .padding(8)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .accessibilityLabel("全屏预览")
                .padding(10)
            }
        }
    }

    // MARK: - Controls

    private var controlsCard: some View {
        VStack(spacing: 18) {
            HStack(spacing: 10) {
                PhotosPicker(selection: $vm.pickerItem, matching: .images, photoLibrary: .shared()) {
                    Label("重新选图", systemImage: "photo.on.rectangle.angled")
                }
                .buttonStyle(AppleSecondaryButtonStyle())

                Button {
                    showFullscreenPreview = false
                    vm.clearSelection()
                } label: {
                    Label("清除图片", systemImage: "trash")
                }
                .buttonStyle(AppleSecondaryButtonStyle())
            }

            VStack(alignment: .leading, spacing: 8) {
                sectionLabel("设备外壳")
                Button {
                    showDevicePicker = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: vm.shell.family == .modernPad || vm.shell.family == .homeButtonPad
                              ? "ipad" : "iphone")
                            .font(.title3)
                            .foregroundStyle(.primary)
                            .frame(width: 38, height: 38)
                            .background(DesignTokens.inkSubtle, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(vm.shell.name).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                            Text("\(DeviceShellCatalog.all.count) 款 iPhone / iPad 可选")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                    .padding(12)
                    .appleCard(cornerRadius: 16)
                }
                .buttonStyle(AppleCardPressButtonStyle())
            }

            VStack(alignment: .leading, spacing: 8) {
                sectionLabel("机身颜色")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(DeviceShellCatalog.ShellFinish.allCases) { finish in
                            Button {
                                vm.finish = finish
                            } label: {
                                VStack(spacing: 6) {
                                    Circle()
                                        .fill(Color(finish.swatch))
                                        .frame(width: 34, height: 34)
                                        .overlay(Circle().strokeBorder(Color.primary.opacity(0.12), lineWidth: 1))
                                        .overlay {
                                            if vm.finish == finish {
                                                Image(systemName: "checkmark")
                                                    .font(.caption.bold())
                                                    .foregroundStyle(.white)
                                                    .shadow(radius: 1)
                                            }
                                        }
                                    Text(finish.title).font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                sectionLabel("机壳资源")
                HStack(spacing: 10) {
                    Label(vm.customFrame == nil ? "内置自绘机壳" : "已导入机壳 PNG",
                          systemImage: vm.customFrame == nil ? "square.dashed" : "checkmark.seal")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    if vm.customFrame != nil {
                        Button("恢复内置") { vm.clearCustomFrame() }
                            .font(.caption.weight(.medium))
                            .buttonStyle(.plain)
                    }
                    Button("导入 PNG") { showFrameImporter = true }
                        .font(.caption.weight(.medium))
                        .buttonStyle(.plain)
                }
                Text("导入带透明屏幕挖空区的机壳 PNG，会自动识别屏幕区域（可从 Apple Design Resources 获取官方机壳后自行导入）。")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 8) {
                sectionLabel("截图适配")
                Picker("截图适配", selection: $vm.fitMode) {
                    ForEach(DeviceShellRenderer.FitMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
        .padding(16)
        .appleCard()
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
    }

    // MARK: - Actions

    private var actionButtons: some View {
        VStack(spacing: 10) {
            Button {
                Task { await vm.saveToPhotos() }
            } label: {
                Label("保存到相册", systemImage: "square.and.arrow.down")
            }
            .buttonStyle(ApplePrimaryButtonStyle())
            .disabled(vm.renderedImage == nil)

            Button {
                vm.prepareShare()
            } label: {
                Label("分享加壳截图", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(AppleSecondaryButtonStyle())
            .disabled(vm.renderedImage == nil)
        }
    }

    private var noteCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("关于外壳").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            Text("机壳引擎 v4：内置机壳为自绘位图（带透明屏幕挖空区），也可导入官方机壳 PNG；截图贴进挖空区后输出紧贴机身的纯白底图，不加装饰背景。「长图完整」纵向拉伸机壳中段以保留整张长截图，「只取一屏」使用标准比例机壳。解码与合成均在后台完成，全部处理在本机进行。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .appleCard(cornerRadius: 16)
    }
}

// MARK: - Device picker sheet

private struct DeviceShellPickerSheet: View {
    @Binding var selection: DeviceShell
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var filtered: [DeviceShellGroup] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return DeviceShellCatalog.groups }
        return DeviceShellCatalog.groups.compactMap { group in
            let hits = group.devices.filter { $0.name.localizedCaseInsensitiveContains(trimmed) }
            return hits.isEmpty ? nil : DeviceShellGroup(title: group.title, devices: hits)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if filtered.isEmpty {
                    Text("没有匹配的机型").foregroundStyle(.secondary)
                } else {
                    ForEach(filtered) { group in
                        Section(group.title) {
                            ForEach(group.devices) { device in
                                Button {
                                    selection = device
                                    dismiss()
                                } label: {
                                    HStack {
                                        Text(device.name).foregroundStyle(.primary)
                                        Spacer()
                                        if selection == device {
                                            Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $query, prompt: "搜索机型，如 iPhone 15 / iPad Pro")
            .navigationTitle("设备外壳")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Fullscreen preview

/// 全屏查看加壳结果：黑底 + 捏合/双击缩放，单击或点关闭按钮退出。
private struct ShellFullscreenPreview: View {
    let image: UIImage
    let onClose: () -> Void

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.ignoresSafeArea()

            ZoomableScrollView(zoomedScale: 3.0, onSingleTap: onClose) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
            }
            .ignoresSafeArea()

            HStack {
                GlassCircleButton(systemImage: "xmark", accessibilityLabel: "关闭") {
                    onClose()
                }
                Spacer()
                Text("单击关闭 · 双击放大")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.75))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial, in: Capsule())
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - View model

@MainActor
final class ShellStudioViewModel: ObservableObject {
    // 全部 @Published 都不带 didSet 副作用；渲染由 View 的 onChange 显式驱动。
    @Published var pickerItem: PhotosPickerItem?
    @Published private(set) var sourceImage: UIImage?
    @Published private(set) var renderedImage: UIImage?
    @Published private(set) var isLoading = false
    @Published private(set) var isRendering = false
    @Published private(set) var customFrame: DeviceShellRenderer.CustomDeviceFrame?

    @Published var shell: DeviceShell = DeviceShellCatalog.defaultShell
    @Published var finish: DeviceShellCatalog.ShellFinish = .graphite
    @Published var fitMode: DeviceShellRenderer.FitMode = .stretch

    @Published var toastMessage: String?
    @Published var toastIsError = false
    @Published var isShowingShare = false
    @Published var shareURL: URL?

    private var toastTask: Task<Void, Never>?
    /// 每次渲染自增，用于丢弃过期的后台结果。
    private var renderGeneration = 0
    /// 参数指纹：同参数不重复合成，任何误触发都不会形成无限循环。
    private var lastRenderKey: RenderKey?

    private struct RenderKey: Equatable {
        let shellName: String
        let finishTitle: String
        let fitMode: String
        let frameID: UUID?
        let imageWidth: Int
        let imageHeight: Int
    }

    func loadPickedItem() {
        let item = pickerItem
        Task { @MainActor [weak self] in
            await self?.consumePickedItem(item)
        }
    }

    private func consumePickedItem(_ item: PhotosPickerItem?) async {
        guard let item else {
            sourceImage = nil
            renderedImage = nil
            isLoading = false
            isRendering = false
            lastRenderKey = nil
            renderGeneration &+= 1
            return
        }
        isLoading = true
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                isLoading = false
                showToast("无法读取所选图片", isError: true)
                return
            }
            // 解码/下采样放后台，不在主线程构造大图。
            let cg = await Task.detached(priority: .userInitiated) {
                DeviceShellRenderer.decode(data: data)
            }.value
            guard let cg else {
                isLoading = false
                showToast("无法解码所选图片", isError: true)
                return
            }
            sourceImage = UIImage(cgImage: cg)
            isLoading = false
            requestRender()
        } catch {
            isLoading = false
            showToast("读取图片失败：\(error.localizedDescription)", isError: true)
        }
    }

    /// 后台合成：主线程只发任务、收结果。同参数直接返回，杜绝重复渲染。
    func requestRender() {
        guard let cg = sourceImage?.cgImage else {
            renderedImage = nil
            isRendering = false
            lastRenderKey = nil
            return
        }
        let key = RenderKey(shellName: shell.name, finishTitle: finish.title,
                            fitMode: fitMode.rawValue, frameID: customFrame?.id,
                            imageWidth: cg.width, imageHeight: cg.height)
        guard key != lastRenderKey else { return }
        lastRenderKey = key
        renderGeneration &+= 1
        let generation = renderGeneration
        isRendering = true
        let options = DeviceShellRenderer.Options(
            shell: shell, finish: finish, fitMode: fitMode, customFrame: customFrame
        )
        Task.detached(priority: .userInitiated) { [weak self] in
            let result = DeviceShellRenderer.render(screenshot: cg, options: options)
            await MainActor.run { [weak self] in
                guard let self, self.renderGeneration == generation else { return }
                self.renderedImage = result.map(UIImage.init(cgImage:))
                self.isRendering = false
                if result == nil {
                    self.showToast("图片尺寸过大或外壳生成失败，请换一张图片重试", isError: true)
                }
            }
        }
    }

    /// 从文件 App 导入带透明屏幕挖空区的机壳 PNG（相册选图会丢失 alpha 通道，所以走 fileImporter）。
    func importCustomFrame(from url: URL) {
        Task.detached(priority: .userInitiated) { [weak self] in
            // fileImporter 给的是安全作用域 URL，必须先申请访问权才能读取。
            let didStart = url.startAccessingSecurityScopedResource()
            defer { if didStart { url.stopAccessingSecurityScopedResource() } }
            let data = try? Data(contentsOf: url)
            let frame = data.flatMap { DeviceShellRenderer.makeCustomFrame(from: $0) }
            await MainActor.run { [weak self] in
                guard let self else { return }
                guard let frame else {
                    self.showToast("未识别到透明屏幕挖空区，请使用带透明屏幕区的机壳 PNG", isError: true)
                    return
                }
                self.customFrame = frame
                self.showToast("已载入自定义机壳")
                self.requestRender()
            }
        }
    }

    func reportImportError(_ error: Error) {
        showToast("导入失败：\(error.localizedDescription)", isError: true)
    }

    func clearCustomFrame() {
        customFrame = nil
        showToast("已恢复内置机壳")
        requestRender()
    }

    /// 清空当前所选图片与渲染结果；不必再挑一张别的图来顶掉旧的。
    func clearSelection() {
        pickerItem = nil
        sourceImage = nil
        renderedImage = nil
        isLoading = false
        isRendering = false
        lastRenderKey = nil
        renderGeneration &+= 1
        shareURL = nil
        isShowingShare = false
    }

    func saveToPhotos() async {
        guard let cg = renderedImage?.cgImage else { return }
        do {
            _ = try await PhotoSaver.save(cg)
            showToast("已保存到相册")
        } catch {
            showToast("保存失败：\(error.localizedDescription)", isError: true)
        }
    }

    func prepareShare() {
        guard let cg = renderedImage?.cgImage else { return }
        do {
            let data = try ImageExporter.export(cg, as: .png)
            shareURL = try ImageExporter.writeTemporaryFile(data, fileExtension: "png")
            isShowingShare = true
        } catch {
            showToast("分享失败：\(error.localizedDescription)", isError: true)
        }
    }

    private func showToast(_ message: String, isError: Bool = false) {
        toastTask?.cancel()
        toastIsError = isError
        withAnimation(AppleMotion.snappy) { toastMessage = message }
        toastTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(AppleMotion.gentle) { self?.toastMessage = nil }
        }
    }
}
