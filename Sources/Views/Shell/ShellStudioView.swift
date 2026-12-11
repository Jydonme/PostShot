// SPDX-License-Identifier: AGPL-3.0-or-later
import PhotosUI
import SwiftUI
import UIKit

/// 「截图加壳」tab：从相册选一张截图，套上可选的设备外壳后预览、保存或分享。
struct ShellStudioView: View {
    @StateObject private var vm = ShellStudioViewModel()
    @State private var showDevicePicker = false
    @State private var showFullscreenPreview = false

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
                sectionLabel("内容适配")
                Picker("内容适配", selection: $vm.fitMode) {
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
            Text("外壳为程序化矢量绘制的示意外观，按机型所属的形态族（灵动岛 / 折叠宽屏 / 刘海 / Home 键 / iPad）与屏幕比例生成，并非 Apple 官方设备渲染图。输出为紧贴机身的纯白底 PNG，不加装饰背景；全部处理在本机完成。")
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
    @Published var pickerItem: PhotosPickerItem? {
        didSet { Task { await loadPickedItem() } }
    }
    @Published private(set) var sourceImage: UIImage?
    @Published private(set) var renderedImage: UIImage?
    @Published private(set) var isLoading = false
    @Published private(set) var isRendering = false

    @Published var shell: DeviceShell = DeviceShellCatalog.defaultShell { didSet { render() } }
    @Published var finish: DeviceShellCatalog.ShellFinish = .graphite { didSet { render() } }
    @Published var fitMode: DeviceShellRenderer.FitMode = .fill { didSet { render() } }

    @Published var toastMessage: String?
    @Published var toastIsError = false
    @Published var isShowingShare = false
    @Published var shareURL: URL?

    private var toastTask: Task<Void, Never>?

    private func loadPickedItem() async {
        guard let item = pickerItem else {
            sourceImage = nil
            renderedImage = nil
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                showToast("无法读取所选图片", isError: true)
                return
            }
            sourceImage = image
            render()
        } catch {
            showToast("读取图片失败：\(error.localizedDescription)", isError: true)
        }
    }

    private func render() {
        guard let cg = sourceImage?.cgImage else {
            renderedImage = nil
            return
        }
        isRendering = true
        let options = DeviceShellRenderer.Options(
            shell: shell, finish: finish, fitMode: fitMode
        )
        let result = DeviceShellRenderer.render(screenshot: cg, options: options)
        renderedImage = result.map(UIImage.init(cgImage:))
        isRendering = false
        if result == nil { showToast("外壳生成失败，请换一张图片重试", isError: true) }
    }

    /// 清空当前所选图片与渲染结果；不必再挑一张别的图来顶掉旧的。
    func clearSelection() {
        pickerItem = nil
        sourceImage = nil
        renderedImage = nil
        isLoading = false
        isRendering = false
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
