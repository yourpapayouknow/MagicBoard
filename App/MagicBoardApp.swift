// 展示并同步 MagicBoard 输入法设置
import MagicBoardShared
import Network
import SwiftUI
import UIKit
import UniformTypeIdentifiers

// 启动主应用
@main
struct MagicBoardApp: App {
    var body: some Scene {
        WindowGroup {
            MainView()
        }
    }
}

// 按MingCute原始网格显示应用图标
private struct MingCuteIcon: View {
    private let name: String

    init(_ name: String) {
        self.name = name
    }

    var body: some View {
        Image(name)
            .resizable()
            .scaledToFit()
            .frame(width: 24, height: 24)
    }
}

// 定义主应用页面
private enum Page: String, CaseIterable, Identifiable {
    case overview = "概览"
    case companion = "远程伴侣"
    case input = "中文输入"
    case dictionary = "自定义词典"
    case style = "外观与布局"
    case feedback = "按键体验"
    case test = "输入测试"
    case about = "关于"

    var id: String { rawValue }

    // 返回边栏导航图标
    var icon: String {
        switch self {
        case .overview: "classify"
        case .companion: "monitor"
        case .input: "translate"
        case .dictionary: "book_text"
        case .style: "settings_horizontal"
        case .feedback: "finger_tap"
        case .test: "keyboard"
        case .about: "information"
        }
    }
}

// 保存主应用展示的键盘状态
private struct HostStatus {
    let group: GroupState
    let report: KeyboardReport?
    let keyboardAdded: Bool

    // 判断键盘扩展是否刚刚运行过
    var reportFresh: Bool {
        guard let report else { return false }
        return Date().timeIntervalSince(report.lastSeen) < 120
    }

    // 读取系统与共享容器状态
    static func load() -> HostStatus {
        let keyboards = UserDefaults.standard.stringArray(forKey: "AppleKeyboards") ?? []
        let added = keyboards.contains { $0.contains("com.iwmei.magicboard.keyboard") }
        return HostStatus(group: SharedConfig.dgst(), report: SharedConfig.ldrpt(), keyboardAdded: added)
    }
}

// 展示自适应设置分栏
private struct MainView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var columns: NavigationSplitViewVisibility = .all
    @State private var page: Page? = .overview
    @State private var settings = SharedConfig.ldcfg()
    @AppStorage(SharedConfig.schemeKey, store: UserDefaults(suiteName: SharedConfig.groupID))
    private var activeScheme: ChineseScheme?
    @State private var status = HostStatus.load()

    init() {
        if CommandLine.arguments.contains("-page-companion") {
            _page = State(initialValue: .companion)
        }
        if CommandLine.arguments.contains("-companion-enabled") {
            var s = SharedConfig.ldcfg()
            s.companion.enabled = true
            s.companion.host = "10.1.1.2"
            SharedConfig.svcfg(s)
            _settings = State(initialValue: s)
        }
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $columns) {
            List(selection: $page) {
                Section {
                    ForEach(Page.allCases) { item in
                        Label {
                            Text(LocalizedStringKey(item.rawValue))
                        } icon: {
                            MingCuteIcon(item.icon)
                        }
                            .tag(item)
                    }
                }
            }
            .listStyle(.sidebar)
        } detail: {
            switch page ?? .overview {
            case .overview:
                OverviewView(
                    status: status,
                    chineseEnabled: settings.chineseEnabled,
                    companion: settings.companion,
                    onSelectCompanion: { page = .companion },
                    refresh: refresh
                )
            case .companion:
                CompanionView(companion: $settings.companion)
            case .input:
                InputView(
                    chineseEnabled: $settings.chineseEnabled,
                    scheme: activeScheme ?? settings.scheme,
                    order: $settings.schemeOrder
                )
            case .dictionary:
                DictionaryView(scheme: activeScheme ?? settings.scheme)
            case .style:
                StyleView(layout: $settings.layout, appearance: $settings.appearance)
            case .feedback:
                FeedbackView(
                    keySound: $settings.keySound,
                    simulatedHaptics: $settings.simulatedHaptics,
                    hapticIntensity: $settings.hapticIntensity,
                    letterSwipeUppercase: $settings.letterSwipeUppercase,
                    sticky: $settings.stickyModifiers,
                    mode: $settings.modifierMode,
                    fullAccess: status.report?.hasFullAccess == true
                )
            case .test:
                TestInputView()
            case .about:
                AboutView()
            }
        }
        .navigationSplitViewStyle(.balanced)
        .tint(settings.appearance.accent.swclr)
        .preferredColorScheme(settings.appearance.mode.scheme)
        .onChange(of: settings) { value in
            SharedConfig.svcfg(value, preservingScheme: true)
        }
        .onChange(of: scenePhase) { value in
            if value == .active { refresh() }
        }
    }

    // 刷新共享设置与键盘状态
    private func refresh() {
        settings = SharedConfig.ldcfg()
        status = HostStatus.load()
    }
}

// 展示页面通用滚动容器
private struct PageShell<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                content
            }
            .frame(maxWidth: 920, alignment: .leading)
            .padding(28)
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .background(Color(uiColor: .systemGroupedBackground))
    }
}

// 展示现代设置卡片
private struct SettingCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(LocalizedStringKey(title))
                .font(.headline)
            content
        }
        .padding(20)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color(uiColor: .separator).opacity(0.2), lineWidth: 0.5)
        }
        .shadow(color: .black.opacity(0.04), radius: 14, y: 6)
    }
}

// 展示启用概览
private struct OverviewView: View {
    let status: HostStatus
    let chineseEnabled: Bool
    let companion: CompanionConfig
    let onSelectCompanion: () -> Void
    let refresh: () -> Void

    var body: some View {
        PageShell {
            SetupCard(status: status, chineseEnabled: chineseEnabled, refresh: refresh)
            CompanionOverviewCard(companion: companion, onSelect: onSelectCompanion)
        }
    }
}

// 展示远程伴侣概览状态卡
private struct CompanionOverviewCard: View {
    let companion: CompanionConfig
    let onSelect: () -> Void

    var body: some View {
        SettingCard(title: "远程伴侣状态") {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label {
                        Text(LocalizedStringKey("启用伴侣模式"))
                            .font(.body.weight(.medium))
                    } icon: {
                        MingCuteIcon("monitor")
                            .foregroundStyle(companion.enabled ? .cyan : .secondary)
                    }
                    Spacer()
                    Text(LocalizedStringKey(companion.enabled ? "已启用" : "未启用"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(companion.enabled ? .green : .secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            (companion.enabled ? Color.green : Color.secondary).opacity(0.12),
                            in: Capsule()
                        )
                }

                if companion.enabled {
                    Divider()
                    VStack(alignment: .leading, spacing: 4) {
                        Text(LocalizedStringKey("目标"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("\(companion.host):\(String(companion.port)) (\(companion.targetOS.title))")
                            .font(.subheadline.weight(.medium))
                        LabeledContent("控制源") {
                            Text(LocalizedStringKey(companion.route.title))
                        }
                        .font(.subheadline)
                    }
                }

                Button(action: onSelect) {
                    HStack {
                        Text(LocalizedStringKey("远程伴侣配置"))
                        Spacer()
                        MingCuteIcon("right")
                    }
                    .font(.subheadline.weight(.medium))
                }
                .buttonStyle(.bordered)
            }
        }
    }
}

// 展示远程伴侣配置与测试页面
private struct CompanionView: View {
    @Binding var companion: CompanionConfig

    private enum TestState: Equatable {
        case idle
        case testing
        case success(latencyMs: Double, host: String, port: UInt16)
        case failure(reason: String)

        var isTesting: Bool {
            if case .testing = self { return true }
            return false
        }
    }

    @State private var testState: TestState = .idle

    var body: some View {
        PageShell {
            SettingCard(title: "远程伴侣配置") {
                VStack(alignment: .leading, spacing: 18) {
                    Toggle(isOn: $companion.enabled) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(LocalizedStringKey("启用伴侣模式"))
                                .font(.body.weight(.medium))
                            Text(LocalizedStringKey("启用后默认使用本机，关闭或更换目标将恢复本机。"))
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if companion.enabled {
                        Divider()

                        VStack(alignment: .leading, spacing: 6) {
                            Text("控制源")
                                .font(.subheadline.weight(.medium))
                            Picker("控制源", selection: $companion.route) {
                                ForEach(CompanionRoute.allCases, id: \.self) { route in
                                    Text(LocalizedStringKey(route.title)).tag(route)
                                }
                            }
                            .pickerStyle(.segmented)
                            .disabled(!companion.canRoute)
                            Text("远端键只转发特殊按键，远端全还会转发文字按键。选择将保留，请仅在可信网络上使用。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        // 目标系统预设选择器
                        VStack(alignment: .leading, spacing: 6) {
                            Text(LocalizedStringKey("目标系统预设"))
                                .font(.subheadline.weight(.medium))
                            Picker(LocalizedStringKey("目标系统预设"), selection: $companion.targetOS) {
                                Text(LocalizedStringKey("macOS")).tag(CompanionTargetOS.macOS)
                                Text(LocalizedStringKey("Windows")).tag(CompanionTargetOS.windows)
                            }
                            .pickerStyle(.segmented)
                            Text(LocalizedStringKey("macOS 预设使用 Command / Option 键映射；Windows 预设自动映射 Win / Alt 键。"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        // 被控端 IP / 域名输入框
                        VStack(alignment: .leading, spacing: 6) {
                            Text(LocalizedStringKey("被控端 IP / 域名"))
                                .font(.subheadline.weight(.medium))
                            TextField(LocalizedStringKey("例如 192.168.1.100、macbook.local 或 10.1.1.2"), text: $companion.host)
                                .textFieldStyle(.roundedBorder)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                                .keyboardType(.asciiCapable)
                            Text(LocalizedStringKey("支持 IPv4、IPv6、.local 局域网域名或 Tailscale 虚拟网 IP (100.x.y.z)。"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Divider()

                        // 端口输入框
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(LocalizedStringKey("端口"))
                                    .font(.subheadline.weight(.medium))
                                Spacer()
                                Button(LocalizedStringKey("恢复默认")) {
                                    companion.port = 52088
                                }
                                .font(.caption)
                                .buttonStyle(.borderless)
                            }
                            TextField("52088", value: $companion.port, format: .number.grouping(.never))
                                .textFieldStyle(.roundedBorder)
                                .keyboardType(.numberPad)
                            Text(LocalizedStringKey("默认 UDP 监听端口为 52088。"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Divider()

                        // 脉冲时长微调
                        Stepper(
                            value: $companion.pulseDurationMs,
                            in: 10...100,
                            step: 5
                        ) {
                            HStack {
                                Text(LocalizedStringKey("脉冲时长"))
                                    .font(.subheadline.weight(.medium))
                                Spacer()
                                Text("\(companion.pulseDurationMs) ms")
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            // 连接测试与权限引导卡片
            SettingCard(title: "连接测试与权限引导") {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        Button(action: tstconn) {
                            HStack(spacing: 8) {
                                MingCuteIcon("flash")
                                Text(LocalizedStringKey("发Ping测试"))
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(testState.isTesting || !companion.enabled)
                    }

                    testStatusView

                    Divider()

                    // 本地网络权限指引
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            MingCuteIcon("shield")
                                .foregroundStyle(.cyan)
                            Text(LocalizedStringKey("本地网络权限指引"))
                                .font(.subheadline.weight(.semibold))
                        }
                        Text(LocalizedStringKey("iOS 14+ 要求应用在访问局域网设备前必须获得用户授权。初次点击测试时系统将弹出授权提示；如被拒绝，可前往系统设置开启。"))
                            .font(.footnote)
                            .foregroundStyle(.secondary)

                        Button(action: openstg) {
                            HStack {
                                MingCuteIcon("settings_3")
                                Text(LocalizedStringKey("打开应用设置"))
                            }
                            .font(.subheadline)
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var testStatusView: some View {
        switch testState {
        case .idle:
            EmptyView()
        case .testing:
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                Text(LocalizedStringKey("正在测试连接与本地网络通信…"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        case .success(let latency, let host, let port):
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    MingCuteIcon("check_circle")
                        .foregroundStyle(.green)
                    Text("测试报文已发送，未验证对端接收")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.green)
                }
                Text("已向 \(host):\(port) 发出测试报文 · 耗时 \(String(format: "%.2f", latency)) ms")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.green.opacity(0.1), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        case .failure(let reason):
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    MingCuteIcon("warning")
                        .foregroundStyle(.orange)
                    Text("测试未完成")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.orange)
                }
                Text(reason)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    // 测试伴侣网络连接
    private func tstconn() {
        let hostStr = companion.host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !hostStr.isEmpty else {
            testState = .failure(reason: "主机地址不能为空")
            return
        }
        guard companion.port > 0 else {
            testState = .failure(reason: "端口号无效")
            return
        }

        testState = .testing
        let startTime = CACurrentMediaTime()
        let endpointHost = NWEndpoint.Host(hostStr)
        let endpointPort = NWEndpoint.Port(rawValue: companion.port) ?? NWEndpoint.Port(rawValue: 52088)!
        let params = NWParameters.udp
        params.serviceClass = .responsiveData

        final class TestContext: @unchecked Sendable {
            var isFinished = false
        }
        let context = TestContext()

        let conn = NWConnection(host: endpointHost, port: endpointPort, using: params)
        let queue = DispatchQueue(label: "com.magicboard.app.testping", qos: .userInitiated)

        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            guard !context.isFinished else { return }
            context.isFinished = true
            if case .testing = testState {
                testState = .failure(reason: "连接超时 (2.5 秒)，请检查对端服务是否已启动或防火墙是否放行")
                conn.cancel()
            }
        }

        conn.stateUpdateHandler = { newState in
            switch newState {
            case .ready:
                let seq = UInt32(Date().timeIntervalSince1970)
                let packet = CompanionPacket.synchrt(sequence: seq)
                conn.send(content: packet.enc(), completion: .contentProcessed { error in
                    let elapsed = (CACurrentMediaTime() - startTime) * 1000.0
                    DispatchQueue.main.async {
                        guard !context.isFinished else { return }
                        context.isFinished = true
                        if let error {
                            testState = .failure(reason: "发包失败: \(error.localizedDescription)")
                        } else {
                            testState = .success(latencyMs: elapsed, host: hostStr, port: companion.port)
                        }
                        conn.cancel()
                    }
                })
            case .failed(let error):
                DispatchQueue.main.async {
                    guard !context.isFinished else { return }
                    context.isFinished = true
                    let desc = error.localizedDescription
                    if desc.contains("Operation not permitted") || desc.contains("EPERM") {
                        testState = .failure(reason: "本地网络权限被系统拒绝，请在「系统设置」中允许 MagicBoard 访问本地网络")
                    } else {
                        testState = .failure(reason: "连接失败: \(desc)")
                    }
                    conn.cancel()
                }
            case .waiting(let error):
                _ = error
            default:
                break
            }
        }
        conn.start(queue: queue)
    }

    // 打开系统设置
    private func openstg() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

// 展示安装入口与状态
private struct SetupCard: View {
    let status: HostStatus
    let chineseEnabled: Bool
    let refresh: () -> Void

    private var added: Bool { status.keyboardAdded || status.reportFresh }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(alignment: .top, spacing: 16) {
                Text("初始化")
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .frame(height: 44, alignment: .topLeading)
                Spacer()
                Text("点击前往设置 →")
                    .foregroundStyle(.secondary)
                    .frame(height: 44, alignment: .center)
                Button(action: openKeyboardSettings) {
                    MingCuteIcon("external_link")
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityLabel("打开键盘设置")
                Button(action: refresh) {
                    MingCuteIcon("refresh_3")
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("刷新状态")
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                StatusTile("键盘", ready: added)
                StatusTile("完全访问", ready: status.report?.hasFullAccess == true)
                StatusTile("设置同步", ready: status.group.available)
                StatusTile("中文输入", ready: chineseEnabled && status.report?.engineReady == true)
            }
        }
        .padding(24)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(.cyan.opacity(0.2), lineWidth: 1)
        }
        .shadow(color: .cyan.opacity(0.08), radius: 22, y: 10)
    }

    // 直接打开系统键盘列表
    private func openKeyboardSettings() {
        guard let keyboard = URL(string: "App-Prefs:root=General&path=Keyboard/KEYBOARDS") else { return }
        UIApplication.shared.open(keyboard)
    }
}

// 展示紧凑状态卡
private struct StatusTile: View {
    let title: String
    let ready: Bool

    // 创建状态卡
    init(_ title: String, ready: Bool) {
        self.title = title
        self.ready = ready
    }

    var body: some View {
        HStack(spacing: 10) {
            Text(LocalizedStringKey(title))
                .font(.subheadline.weight(.medium))
            Spacer(minLength: 0)
            MingCuteIcon(ready ? "check_circle" : "close_circle")
                .foregroundStyle(ready ? .green : .red)
                .accessibilityLabel(Text(LocalizedStringKey(ready ? "已就绪" : "未就绪")))
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 48)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 13))
        .accessibilityElement(children: .combine)
    }
}

// 展示中文输入设置
private struct InputView: View {
    @Binding var chineseEnabled: Bool
    let scheme: ChineseScheme
    @Binding var order: [ChineseScheme]

    var body: some View {
        List {
            Section {
                Toggle("启用中文输入", isOn: $chineseEnabled)
            }
            Section {
                ForEach(order) { item in
                    Button {
                        SharedConfig.svscheme(item)
                    } label: {
                        HStack(spacing: 12) {
                            Text(LocalizedStringKey(item.title))
                                .fontWeight(scheme == item ? .semibold : .regular)
                            Spacer(minLength: 0)
                            if scheme == item {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color.accentColor)
                                    .accessibilityHidden(true)
                            }
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(scheme == item ? .isSelected : [])
                    .accessibilityIdentifier("scheme.\(item.rawValue)")
                    .moveDisabled(!chineseEnabled)
                }
                .onMove { source, destination in
                    guard chineseEnabled else { return }
                    order.move(fromOffsets: source, toOffset: destination)
                }
            } header: {
                Text("输入方案")
            } footer: {
                Text("轻点选择方案，拖动右侧手柄排序。在键盘左上角轻点方案名，即可按此顺序循环切换。")
            }
            .disabled(!chineseEnabled)

            Text("五笔 · 未来").foregroundStyle(.secondary)
        }
        .listStyle(.insetGrouped)
        .environment(\.editMode, .constant(chineseEnabled ? .active : .inactive))
        .frame(maxWidth: 976)
        .frame(maxWidth: .infinity)
        .background(Color(uiColor: .systemGroupedBackground))
    }
}

// 展示个人词典管理页面
private struct DictionaryView: View {
    let scheme: ChineseScheme
    @State private var dictionary: PersonalDictionary?
    @State private var terms: [PersonalTerm] = []
    @State private var text = ""
    @State private var code = ""
    @State private var weight = ""
    @State private var query = ""
    @State private var showImporter = false
    @State private var showClearConfirmation = false
    @State private var message: String?

    private var parsedWeight: Int? {
        weight.isEmpty ? 0 : Int(weight).flatMap { $0 >= 0 ? $0 : nil }
    }

    private var canAdd: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && parsedWeight != nil
    }

    var body: some View {
        PageShell {
            SettingCard(title: "添加常用词") {
                LabeledContent("当前方案") {
                    Text(LocalizedStringKey(scheme.title))
                }
                Divider()
                TextField("词条", text: $text)
                    .textFieldStyle(.roundedBorder)
                TextField("输入编码", text: $code)
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("权重（可选）", text: $weight)
                    .textFieldStyle(.roundedBorder)
                    .keyboardType(.numberPad)
                Button("添加") { add() }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canAdd)
            }

            SettingCard(title: "导入词典") {
                LabeledContent("导入到") {
                    Text(LocalizedStringKey(scheme.title))
                }
                Text("支持 UTF-8 Rime .dict.yaml 和制表符文本")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Button("选择词典文件") { showImporter = true }
                    .buttonStyle(.bordered)
            }

            SettingCard(title: "已保存词条") {
                TextField("搜索词条或编码", text: $query)
                    .textFieldStyle(.roundedBorder)
                if terms.isEmpty {
                    Text("暂无词条")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 60)
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(terms) { term in
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(term.text)
                                    HStack(spacing: 0) {
                                        Text(term.code)
                                        Text(" · ")
                                        Text(LocalizedStringKey(term.scheme.title))
                                        Text(" · \(term.weight)")
                                    }
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 0)
                                Button { remove(term) } label: {
                                    MingCuteIcon("delete")
                                }
                                .buttonStyle(.plain)
                                .foregroundStyle(.red)
                                .frame(width: 44, height: 44)
                                .accessibilityLabel("删除词条")
                            }
                            if term.id != terms.last?.id { Divider() }
                        }
                    }
                }
            }

            Button("清空学习记录", role: .destructive) {
                showClearConfirmation = true
            }
            .buttonStyle(.bordered)

            if let message {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .task { refresh() }
        .onChange(of: query) { _ in refresh() }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.plainText, .data]) { result in
            importFile(result)
        }
        .confirmationDialog("确认清空学习记录？", isPresented: $showClearConfirmation) {
            Button("清空", role: .destructive) { clearLearning() }
            Button("取消", role: .cancel) {}
        }
    }

    // 打开共享词典
    private func store() throws -> PersonalDictionary {
        if let dictionary { return dictionary }
        let opened = try PersonalDictionary()
        dictionary = opened
        return opened
    }

    // 刷新词条列表
    private func refresh() {
        do {
            terms = try store().terms(query: query)
        } catch {
            message = localized(error)
        }
    }

    // 添加当前词条
    private func add() {
        guard let parsedWeight else { return }
        do {
            try store().add(text: text, code: code, weight: parsedWeight, scheme: scheme)
            text = ""
            code = ""
            weight = ""
            message = String(localized: "词条已添加")
            refresh()
        } catch {
            message = localized(error)
        }
    }

    // 导入用户选择的词典
    private func importFile(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url, options: .mappedIfSafe)
            let count = try store().importData(data, scheme: scheme)
            message = String(format: String(localized: "已导入 %d 个词条"), count)
            refresh()
        } catch {
            message = localized(error)
        }
    }

    // 删除指定词条
    private func remove(_ term: PersonalTerm) {
        do {
            try store().delete(term.id)
            refresh()
        } catch {
            message = localized(error)
        }
    }

    // 清除候选学习次数
    private func clearLearning() {
        do {
            try store().clearLearning()
            message = String(localized: "学习记录已清空")
        } catch {
            message = localized(error)
        }
    }

    // 本地化词典操作错误
    private func localized(_ error: Error) -> String {
        guard let error = error as? PersonalDictionaryError else {
            return error.localizedDescription
        }
        switch error {
        case .unavailable:
            return String(localized: "共享词典不可用")
        case .invalidUTF8:
            return String(localized: "词典必须使用 UTF-8 编码")
        case let .invalidLine(line):
            return String(format: String(localized: "第 %d 行格式不正确"), line)
        case .invalidTerm:
            return String(localized: "词条、编码或权重不正确")
        case let .database(message):
            return String(format: String(localized: "词典数据库错误：%@"), message)
        }
    }
}

// 展示外观与布局设置
private struct StyleView: View {
    @Binding var layout: LayoutConfig
    @Binding var appearance: AppearanceConfig

    var body: some View {
        PageShell {
            KeyboardPreview(layout: layout, appearance: appearance)

            SettingCard(title: "外观") {
                Picker("模式", selection: $appearance.mode) {
                    ForEach(AppearanceMode.allCases) { item in
                        Text(LocalizedStringKey(item.title)).tag(item)
                    }
                }
                .pickerStyle(.segmented)

                ColorPicker("强调色", selection: color($appearance.accent), supportsOpacity: false)
                if appearance.mode == .custom {
                    Divider()
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                        ColorPicker("键盘", selection: color($appearance.board), supportsOpacity: false)
                        ColorPicker("按键", selection: color($appearance.key), supportsOpacity: false)
                        ColorPicker("文字", selection: color($appearance.text), supportsOpacity: false)
                    }
                }
            }

            SettingCard(title: "布局") {
                ValueSlider(title: "高度", value: $layout.height, range: LayoutConfig.heightRange, suffix: " pt")
                ValueSlider(title: "水平键距", value: $layout.horizontalGap, range: 3 ... 9, suffix: " pt")
                ValueSlider(title: "垂直键距", value: $layout.verticalGap, range: 4 ... 12, suffix: " pt")
                ValueSlider(title: "外边距", value: $layout.outerInset, range: 4 ... 16, suffix: " pt")
            }

            Button("恢复默认") {
                layout = .standard
                appearance = .standard
            }
            .buttonStyle(.bordered)
        }
    }

    // 转换共享颜色绑定
    private func color(_ source: Binding<ThemeColor>) -> Binding<Color> {
        Binding(
            get: { source.wrappedValue.swclr },
            set: { source.wrappedValue = ThemeColor($0) }
        )
    }
}

// 展示带数值的滑块
private struct ValueSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let suffix: String

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(LocalizedStringKey(title))
                Spacer()
                Text("\(value, specifier: "%.0f")\(suffix)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Slider(value: $value, in: range, step: 1)
        }
    }
}

// 保存预览解析后的动态键盘颜色
private struct PreviewPalette {
    let board: Color
    let ordinary: Color
    let function: Color
    let candidate: Color
    let text: Color
    let secondaryText: Color
    let border: Color
    let shadow: Color
    let accent: Color

    // 按扩展端规则解析当前外观模式
    init(appearance: AppearanceConfig, systemScheme: ColorScheme) {
        let dark = switch appearance.mode {
        case .dark: true
        case .light: false
        case .system, .custom: systemScheme == .dark
        }
        let traits = UITraitCollection(userInterfaceStyle: dark ? .dark : .light)
        let custom = appearance.mode == .custom
        board = custom
            ? appearance.board.swclr
            : Color(white: dark ? 0.11 : 0.78).opacity(dark ? 0.88 : 0.72)
        ordinary = custom ? appearance.key.swclr : Color(white: dark ? 0.39 : 0.99)
        function = custom ? appearance.board.swclr : Color(white: dark ? 0.25 : 0.67)
        candidate = custom
            ? appearance.key.swclr.opacity(0.82)
            : Color(uiColor: UIColor.secondarySystemFill.resolvedColor(with: traits))
        text = custom
            ? appearance.text.swclr
            : Color(uiColor: UIColor.label.resolvedColor(with: traits))
        secondaryText = custom
            ? appearance.text.swclr.opacity(0.65)
            : Color(uiColor: UIColor.secondaryLabel.resolvedColor(with: traits))
        border = Color.white.opacity(dark ? 0.10 : 0.42)
        shadow = Color.black.opacity(dark ? 0.88 : 0.52)
        accent = appearance.accent.swclr
    }
}

// 展示紧凑的实际键盘风格预览
private struct KeyboardPreview: View {
    @Environment(\.colorScheme) private var systemScheme
    let layout: LayoutConfig
    let appearance: AppearanceConfig

    var body: some View {
        let palette = PreviewPalette(appearance: appearance, systemScheme: systemScheme)
        let outerInset = CGFloat(layout.outerInset)
        let rowGap = CGFloat(layout.verticalGap)

        VStack(spacing: rowGap) {
            PreviewCandidateBar(palette: palette)
            PreviewSampleRow(layout: layout, palette: palette)
        }
        .padding(outerInset)
        .background(palette.board, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color(uiColor: .separator).opacity(0.24), lineWidth: 0.5)
        }
        .shadow(color: .black.opacity(0.08), radius: 12, y: 5)
    }
}

// 展示预览候选栏
private struct PreviewCandidateBar: View {
    let palette: PreviewPalette

    var body: some View {
        HStack(spacing: 8) {
            Text(verbatim: "nihao")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.secondaryText)
            Text(verbatim: "你好")
                .foregroundStyle(palette.accent)
            Text(verbatim: "你")
                .foregroundStyle(palette.text)
            Text(verbatim: "拟好")
                .foregroundStyle(palette.text)
            Spacer(minLength: 0)
        }
        .font(.subheadline.weight(.medium))
        .padding(.horizontal, 10)
        .frame(height: 36)
        .background(palette.candidate, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .clipped()
    }
}

// 展示预览示例键行
private struct PreviewSampleRow: View {
    let layout: LayoutConfig
    let palette: PreviewPalette

    var body: some View {
        let keyGap = CGFloat(layout.horizontalGap)

        GeometryReader { proxy in
            let unit = max(0, proxy.size.width - (keyGap * 4)) / 9.6

            HStack(spacing: keyGap) {
                PreviewKey("Esc", function: true, alignment: .bottomLeading, palette: palette)
                    .frame(width: unit * 1.2)
                PreviewKey("a", fontSize: 22, palette: palette)
                    .frame(width: unit)
                PreviewKey(symbol: "command", function: true, palette: palette)
                    .frame(width: unit)
                PreviewKey("space", palette: palette)
                    .frame(width: unit * 4)
                PreviewArrowKeys(gap: keyGap, palette: palette)
                    .frame(width: unit * 2.4)
            }
        }
        .frame(height: rowHeight)
    }

    private var rowHeight: CGFloat {
        let available = CGFloat(layout.height)
            - (CGFloat(layout.outerInset) * 2)
            - 44
            - (CGFloat(layout.verticalGap) * 6)
        return max(40, available / 6)
    }
}

// 展示预览方向键簇
private struct PreviewArrowKeys: View {
    let gap: CGFloat
    let palette: PreviewPalette

    var body: some View {
        HStack(spacing: max(2, gap / 2)) {
            PreviewKey(symbol: "arrowtriangle.left.fill", function: true, fontSize: 12, palette: palette)
            VStack(spacing: 3) {
                PreviewKey(symbol: "arrowtriangle.up.fill", function: true, fontSize: 12, palette: palette)
                PreviewKey(symbol: "arrowtriangle.down.fill", function: true, fontSize: 12, palette: palette)
            }
            PreviewKey(symbol: "arrowtriangle.right.fill", function: true, fontSize: 12, palette: palette)
        }
    }
}

// 展示预览中的单个键帽
private struct PreviewKey: View {
    let title: String
    let symbol: String?
    let function: Bool
    let alignment: Alignment
    let fontSize: CGFloat
    let palette: PreviewPalette

    // 创建紧凑预览键帽
    init(
        _ title: String = "",
        symbol: String? = nil,
        function: Bool = false,
        alignment: Alignment = .center,
        fontSize: CGFloat = 15,
        palette: PreviewPalette
    ) {
        self.title = title
        self.symbol = symbol
        self.function = function
        self.alignment = alignment
        self.fontSize = fontSize
        self.palette = palette
    }

    var body: some View {
        Group {
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: fontSize, weight: .regular))
            } else {
                Text(verbatim: title)
                    .font(.system(size: fontSize, weight: .medium))
                    .minimumScaleFactor(0.6)
            }
        }
        .foregroundStyle(palette.text)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
        .padding(5)
        .background {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(function ? palette.function : palette.ordinary)
                .shadow(color: palette.shadow, radius: 0.75, y: 1.75)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(palette.border, lineWidth: 0.5)
        }
    }
}
// 展示反馈与修饰键设置
private struct FeedbackView: View {
    @Binding var keySound: Bool
    @Binding var simulatedHaptics: Bool
    @Binding var hapticIntensity: Double
    @Binding var letterSwipeUppercase: Bool
    @Binding var sticky: Bool
    @Binding var mode: ModifierMode
    let fullAccess: Bool

    var body: some View {
        PageShell {
            SettingCard(title: "声音与触感") {
                Toggle("按键音", isOn: $keySound)
                Divider()
                Toggle("模拟触觉", isOn: $simulatedHaptics)
                if simulatedHaptics {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("触感强度")
                            Spacer()
                            Text("\(Int(hapticIntensity * 100))%")
                                .font(.footnote.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $hapticIntensity, in: 0.1 ... 1.0, step: 0.05)
                    }
                    .padding(.top, 4)

                    Text(LocalizedStringKey(fullAccess ? "依赖低音单元 请勿长时持续触发" : "需要允许完全访问"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            SettingCard(title: "输入手势") {
                Toggle("字母键下滑输入大写", isOn: $letterSwipeUppercase)
            }

            SettingCard(title: "修饰键") {
                Toggle("Sticky Modifier", isOn: $sticky)
                Divider()
                Picker("操作模式", selection: $mode) {
                    ForEach(ModifierMode.allCases) { item in
                        Text(LocalizedStringKey(item.title)).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                Text("混合：长按临时 · 单击一次 · 双击锁定")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// 提供系统文本框用于验证输入法
private struct TestInputView: View {
    @State private var text = ""

    var body: some View {
        PageShell {
            SettingCard(title: "试一试") {
                Text("长按地球键，选择 MagicBoard")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                ZStack(alignment: .topLeading) {
                    if text.isEmpty {
                        Text("在这里输入…")
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 15)
                            .padding(.vertical, 17)
                    }
                    TextEditor(text: $text)
                        .font(.title3)
                        .padding(10)
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 320)
                        .background(Color(uiColor: .secondarySystemGroupedBackground))
                        .opacity(text.isEmpty ? 0.98 : 1)
                }
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color(uiColor: .separator).opacity(0.35), lineWidth: 0.5)
                }
            }
        }
    }
}

// 展示版本与开源致谢
private struct AboutView: View {
    private let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    private let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"

    var body: some View {
        PageShell {
            SettingCard(title: "版本信息") {
                LabeledContent("版本", value: version)
                Divider()
                LabeledContent("构建号", value: build)
                Divider()
                LabeledContent("作者", value: "iwmei")
            }

            SettingCard(title: "致谢") {
                Text("感谢 Rime 输入法引擎、LibrimeKit 与开源社区。")
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// 转换共享主题颜色
private extension ThemeColor {
    var swclr: Color {
        Color(red: red, green: green, blue: blue, opacity: alpha)
    }

    // 从 SwiftUI 颜色创建共享颜色
    init(_ color: Color) {
        let resolved = UIColor(color)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        resolved.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        self.init(red: red, green: green, blue: blue, alpha: alpha)
    }
}

// 转换外观模式到系统色彩方案
private extension AppearanceMode {
    var scheme: ColorScheme? {
        switch self {
        case .system, .custom: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
