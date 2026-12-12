// SPDX-License-Identifier: AGPL-3.0-or-later
import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// 机壳配色实心圆：色值从对应机壳 PNG 的边框像素采样，与真机壳颜色一致。
private struct ShellSwatch: View {
    let shell: DeviceShell

    var body: some View {
        Circle()
            .fill(Color(red: Double((shell.swatchRGB >> 16) & 0xff) / 255,
                        green: Double((shell.swatchRGB >> 8) & 0xff) / 255,
                        blue: Double(shell.swatchRGB & 0xff) / 255))
            .frame(width: 14, height: 14)
            .overlay(Circle().strokeBorder(Color.primary.opacity(0.18), lineWidth: 0.5))
    }
}

/// 「截图加壳」tab：从相册选一张截图，套上可选的设备外壳后预览、保存或分享。
struct ShellStudioView: View {
    @StateObject private var vm = ShellStudioViewModel()
    @State private var showDevicePicker = false
    @State private var showFullscreenPreview = false
    @State private var showFrameImporter = false
    @State private var showRecentShells = false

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
                    // 原来这里挂的是「导入机壳 PNG」的 square.dashed，图标与功能毫无关联，
                    // 看起来像「最近项目」却又点不出历史记录。改成名副其实的历史记录入口。
                    Button { showRecentShells = true } label: {
                        Image(systemName: "clock.arrow.circlepath").foregroundStyle(.primary)
                    }
                    .accessibilityLabel("历史记录：最近使用的机壳")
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
            .sheet(isPresented: $showRecentShells) {
                RecentShellsSheet(vm: vm)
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
            .onChange(of: vm.shell) { newValue in
                vm.recordShellUse(newValue)
                vm.requestRender()
            }
            // v12：截图适配固定为「只取一屏」，不再暴露切换入口。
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
                // 整个空状态就是选图按钮：不必再去右上角找「+」。
                PhotosPicker(selection: $vm.pickerItem, matching: .images, photoLibrary: .shared()) {
                    AppleEmptyStateView(
                        systemImage: "iphone",
                        title: "选择一张截图",
                        subtitle: "点这里从相册挑一张截图，选好机型，直接套上真实机壳。"
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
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
                        Image(systemName: vm.shell.family.symbolName)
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
                        ShellSwatch(shell: vm.shell)
                        Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                    .padding(12)
                    .appleCard(cornerRadius: 16)
                }
                .buttonStyle(AppleCardPressButtonStyle())
            }

            VStack(alignment: .leading, spacing: 8) {
                sectionLabel("机壳资源")
                HStack(spacing: 10) {
                    Label(vm.customFrame == nil
                          ? "内置 \(DeviceShellCatalog.all.count) 款真实机壳" : "已导入自定义机壳 PNG",
                          systemImage: vm.customFrame == nil ? "checkmark.seal" : "square.dashed")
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
                Text("机壳 PNG 已随 App 内置，选机型即用，无需自行准备素材。也可导入带透明屏幕挖空区的自定义机壳。")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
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
            Text("机壳引擎 v13：内置 \(DeviceShellCatalog.all.count) 款真实机壳 PNG，覆盖 iPhone 5c 至 iPhone 18 Pro Max 及多代 iPad 的官方配色。本版按 iPhoneMirror 的 94 机型／309 配色权威全集做差集补全，新增 iPhone 18 Pro／Pro Max、iPhone 15 系列、iPhone Air、iPad Air（第 5 代、M2、M4）、iPad Pro（M4／M5）、iPad（第 10 代）、iPad mini（A17 Pro／A20 Pro）等机型；素材来自 Apple 官方 Bezel 磁盘映像与 appleframer.com、device-frames-media、fastlane/frameit-frames 的公开镜像，每款均以官方元数据 sha256 逐字节核验。机型与颜色名采用 Apple 中国大陆官网发布时的官方中文命名，颜色后附实心圆色点（取自机壳边框像素，浅色系回退到官方展示色）；屏幕区几何全部取自权威元数据。输出为**透明底 PNG**。截图完整画入后按机壳 alpha 逐像素让位，并从图像边界 flood fill 清除机身外四角透明背景；机壳保持标准比例，截图居中缩放铺满一屏。全屏预览为纯 SwiftUI 缩放。解码与合成均在后台完成，全部处理在本机进行。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .appleCard(cornerRadius: 16)
    }
}

// MARK: - Recent shells sheet

/// 「历史记录」：最近用过的机壳，点一条即可切回该机型。
/// 与右上角时钟图标一一对应，避免「图标像最近项目、点开却是文件导入」的歧义。
private struct RecentShellsSheet: View {
    @ObservedObject var vm: ShellStudioViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("最近使用") {
                    if vm.recentShells.isEmpty {
                        Text("还没有使用过的机壳").foregroundStyle(.secondary)
                    } else {
                        ForEach(vm.recentShells) { shell in
                            Button {
                                vm.shell = shell
                                dismiss()
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: shell.family.symbolName)
                                        .foregroundStyle(.secondary)
                                        .frame(width: 24)
                                    Text(shell.name).foregroundStyle(.primary)
                                    ShellSwatch(shell: shell)
                                    Spacer()
                                    if vm.shell == shell {
                                        Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                                    }
                                }
                            }
                        }
                    }
                }
                Section {
                    Text("需要自定义机壳时，可在页面下方「机壳资源」里点「导入 PNG」。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("历史记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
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
                                    HStack(spacing: 8) {
                                        Text(device.name).foregroundStyle(.primary)
                                        ShellSwatch(shell: device)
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
            .searchable(text: $query, prompt: "搜索机型，如 iPhone 14 / iPad Pro")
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

/// 全屏查看加壳结果：黑底 + 纯 SwiftUI 捏合缩放，单击或点关闭按钮退出。
///
/// 之前套用编辑器的 `ZoomableScrollView`（UIViewRepresentable + UIHostingController +
/// 约束布局）来显示 16 MB 的合成大图，点开后布局循环把主线程卡死；且
/// `.preferredColorScheme(.dark)` 会把整个 App 带进深色模式。
/// 这里改成纯 SwiftUI 的 `MagnificationGesture`，不再有 UIViewRepresentable 更新循环，
/// 也不改系统配色。
private struct ShellFullscreenPreview: View {
    let image: UIImage
    let onClose: () -> Void
    @State private var zoom: CGFloat = 1
    @GestureState private var pinch: CGFloat = 1

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.ignoresSafeArea()

            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .scaleEffect(zoom * pinch)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(
                    MagnificationGesture()
                        .updating($pinch) { value, state, _ in state = value }
                        .onEnded { value in zoom = min(6, max(1, zoom * value)) }
                )
                .onTapGesture { onClose() }
                .ignoresSafeArea()

            HStack {
                GlassCircleButton(systemImage: "xmark", accessibilityLabel: "关闭") {
                    onClose()
                }
                Spacer()
                Text("单击关闭 · 捏合放大")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.75))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial, in: Capsule())
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
        }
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
    /// v12：截图适配固定「只取一屏」，不再提供「长图完整」拉伸选项。
    let fitMode: DeviceShellRenderer.FitMode = .oneScreen

    /// 最近使用的机壳（最多 6 个），与工具栏「历史记录」入口一一对应。
    @Published private(set) var recentShells: [DeviceShell] = []
    private static let recentShellsKey = "postshot.recentShells.v1"

    init() {
        let names = UserDefaults.standard.stringArray(forKey: Self.recentShellsKey) ?? []
        recentShells = names.compactMap { name in
            DeviceShellCatalog.all.first { $0.resourceName == name }
        }
        // 默认机型也记一条，首次打开历史记录不会是空的。
        recordShellUse(shell)
    }

    func recordShellUse(_ shell: DeviceShell) {
        var names = [shell.resourceName]
        names += recentShells.filter { $0.resourceName != shell.resourceName }.map(\.resourceName)
        names = Array(names.prefix(6))
        UserDefaults.standard.set(names, forKey: Self.recentShellsKey)
        recentShells = names.compactMap { name in
            DeviceShellCatalog.all.first { $0.resourceName == name }
        }
    }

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
        let resourceName: String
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
        let key = RenderKey(resourceName: shell.resourceName,
                            fitMode: fitMode.rawValue, frameID: customFrame?.id,
                            imageWidth: cg.width, imageHeight: cg.height)
        guard key != lastRenderKey else { return }
        lastRenderKey = key
        renderGeneration &+= 1
        let generation = renderGeneration
        isRendering = true
        let options = DeviceShellRenderer.Options(
            shell: shell, fitMode: fitMode, customFrame: customFrame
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
