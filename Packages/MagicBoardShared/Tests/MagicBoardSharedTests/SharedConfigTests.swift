// 验证共享主题与诊断逻辑
@testable import MagicBoardShared
import Foundation
import XCTest

// 测试共享配置
final class SharedConfigTests: XCTestCase {
    // 创建隔离偏好容器
    private func mkdefs() -> (UserDefaults, String) {
        let name = "MagicBoardTests.\(UUID().uuidString)"
        return (UserDefaults(suiteName: name)!, name)
    }

    // 验证完整设置默认值
    func testcfgdflt() {
        let (defaults, name) = mkdefs()
        defer { defaults.removePersistentDomain(forName: name) }

        let settings = SharedConfig.ldcfg(defaults: defaults)

        XCTAssertEqual(settings, .standard)
        XCTAssertFalse(settings.letterSwipeUppercase)
    }

    // 验证完整设置往返
    func testcfgrndtrp() {
        let (defaults, name) = mkdefs()
        defer { defaults.removePersistentDomain(forName: name) }
        var settings = BoardSettings.standard
        settings.chineseEnabled = false
        settings.scheme = .microsoft
        settings.layout = LayoutConfig(height: 372, horizontalGap: 5, verticalGap: 8, outerInset: 11)
        settings.appearance = AppearanceConfig(
            mode: .custom,
            accent: ThemeColor(red: 0.4, green: 0.2, blue: 0.8),
            board: ThemeColor(red: 0.1, green: 0.12, blue: 0.16),
            key: ThemeColor(red: 0.22, green: 0.24, blue: 0.3),
            text: ThemeColor(red: 0.95, green: 0.96, blue: 1)
        )
        settings.keySound = false
        settings.simulatedHaptics = true
        settings.hapticIntensity = 0.85
        settings.letterSwipeUppercase = true
        settings.stickyModifiers = false
        settings.modifierMode = .toggle
        settings.companion = CompanionConfig(
            enabled: true,
            host: "192.168.1.188",
            port: 52099,
            workMode: .fullKeyboard,
            targetOS: .windows,
            pulseDurationMs: 30
        )

        SharedConfig.svcfg(settings, defaults: defaults)

        XCTAssertEqual(SharedConfig.ldcfg(defaults: defaults), settings)
        XCTAssertEqual(SharedConfig.ldthm(defaults: defaults).primary, settings.appearance.accent)
    }

    // 旧配置默认七项顺序，缺失或损坏的排序不应重置原有选择和其他设置。
    func testSchemeOrderMigration() throws {
        let (defaults, name) = mkdefs()
        defer { defaults.removePersistentDomain(forName: name) }
        let old = BoardSettings(scheme: .naturalCode, keySound: false)
        let data = try JSONEncoder().encode(old)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        for order in [nil, [] as [String], "invalid"] as [Any?] {
            object["schemeOrder"] = order
            defaults.set(try JSONSerialization.data(withJSONObject: object), forKey: "magicboard.settings.v1")
            XCTAssertEqual(SharedConfig.ldcfg(defaults: defaults), old)
        }
        object["schemeOrder"] = ["naturalCode", "retired", "naturalCode", "microsoft"]
        defaults.set(try JSONSerialization.data(withJSONObject: object), forKey: "magicboard.settings.v1")
        let settings = SharedConfig.ldcfg(defaults: defaults)
        XCTAssertEqual(settings.schemeOrder, [.naturalCode, .microsoft, .fullPinyin, .intelligentABC, .xiaohe, .pinyinJiajia, .sitong])
        XCTAssertEqual(settings.scheme, .naturalCode)
        XCTAssertEqual(settings.nextScheme, .microsoft)
    }

    // 重排不改变选中的方案；从任意当前位置按顺序循环一轮，重读仍能衔接。
    func testSchemeCycleAndRoundTrip() {
        let (defaults, name) = mkdefs()
        defer { defaults.removePersistentDomain(forName: name) }
        let order: [ChineseScheme] = [.xiaohe, .naturalCode, .microsoft, .sitong, .intelligentABC, .pinyinJiajia, .fullPinyin]
        let initial = BoardSettings(scheme: .naturalCode, schemeOrder: order)
        SharedConfig.svcfg(initial, defaults: defaults)
        var settings = SharedConfig.ldcfg(defaults: defaults)
        XCTAssertEqual(settings, initial)
        for expected in order.dropFirst(2) + order.prefix(2) {
            SharedConfig.svscheme(settings.nextScheme, defaults: defaults)
            settings = SharedConfig.ldcfg(defaults: defaults)
            XCTAssertEqual(settings.scheme, expected)
            XCTAssertEqual(settings.schemeOrder, order)
        }
        XCTAssertEqual(settings, initial)
    }

    // 键盘只改当前方案，App 仍能基于旧快照安全地调整排序或其他设置。
    func testKeyboardSchemeAndAppSettingsAreIndependent() {
        let (defaults, name) = mkdefs()
        defer { defaults.removePersistentDomain(forName: name) }
        var app = BoardSettings(scheme: .naturalCode)
        SharedConfig.svcfg(app, defaults: defaults)
        let original = defaults.data(forKey: "magicboard.settings.v1")
        SharedConfig.svscheme(.microsoft, defaults: defaults)
        XCTAssertEqual(defaults.data(forKey: "magicboard.settings.v1"), original)
        app.schemeOrder.reverse()
        app.layout.height = 500
        SharedConfig.svcfg(app, preservingScheme: true, defaults: defaults)
        app.scheme = .microsoft
        XCTAssertEqual(SharedConfig.ldcfg(defaults: defaults), app)
        defaults.set("unknown", forKey: SharedConfig.schemeKey)
        XCTAssertEqual(SharedConfig.ldcfg(defaults: defaults), app)
    }

    // 验证伴侣配置默认值
    func testcompaniondflt() {
        let config = CompanionConfig.standard
        XCTAssertFalse(config.enabled)
        XCTAssertEqual(config.host, "127.0.0.1")
        XCTAssertEqual(config.port, 52088)
        XCTAssertEqual(config.workMode, .onlyFunctions)
        XCTAssertEqual(config.targetOS, .macOS)
        XCTAssertEqual(config.pulseDurationMs, 20)
    }

    // 验证伴侣会话路由默认使用本机
    func testcprtdflt() {
        let route = CompanionRoute.local

        XCTAssertFalse(route.sendsSpecial)
        XCTAssertFalse(route.sendsText)
    }

    // 验证伴侣会话路由的按键分流范围
    func testcprtscope() {
        XCTAssertTrue(CompanionRoute.remoteKeys.sendsSpecial)
        XCTAssertFalse(CompanionRoute.remoteKeys.sendsText)
        XCTAssertTrue(CompanionRoute.remoteFull.sendsSpecial)
        XCTAssertTrue(CompanionRoute.remoteFull.sendsText)
    }

    // 验证伴侣会话路由按三态循环
    func testcprtnxt() {
        var route = CompanionRoute.local

        route.nxt(enabled: true)
        XCTAssertEqual(route, .remoteKeys)
        route.nxt(enabled: true)
        XCTAssertEqual(route, .remoteFull)
        route.nxt(enabled: true)
        XCTAssertEqual(route, .local)
    }

    // 验证关闭伴侣时会话路由收敛到本机
    func testcprtoff() {
        var route = CompanionRoute.remoteFull

        route.nxt(enabled: false)

        XCTAssertEqual(route, .local)
    }

    // 验证旧设置缺少中文开关时保留原配置并默认开启
    func testcfgzhlegacy() throws {
        let (defaults, name) = mkdefs()
        defer { defaults.removePersistentDomain(forName: name) }
        var settings = BoardSettings.standard
        settings.scheme = .microsoft
        let encoded = try JSONEncoder().encode(settings)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        object.removeValue(forKey: "chineseEnabled")
        defaults.set(try JSONSerialization.data(withJSONObject: object), forKey: "magicboard.settings.v1")

        let loaded = SharedConfig.ldcfg(defaults: defaults)

        XCTAssertTrue(loaded.chineseEnabled)
        XCTAssertEqual(loaded.scheme, .microsoft)
    }

    // 验证旧设置缺少字母滑动开关时默认关闭
    func testcfgswplegacy() throws {
        let (defaults, name) = mkdefs()
        defer { defaults.removePersistentDomain(forName: name) }
        var settings = BoardSettings.standard
        settings.keySound = false
        let encoded = try JSONEncoder().encode(settings)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        object.removeValue(forKey: "letterSwipeUppercase")
        defaults.set(try JSONSerialization.data(withJSONObject: object), forKey: "magicboard.settings.v1")

        let loaded = SharedConfig.ldcfg(defaults: defaults)

        XCTAssertFalse(loaded.letterSwipeUppercase)
        XCTAssertFalse(loaded.keySound)
    }

    // 验证旧设置缺少伴侣配置时向后兼容默认配置
    func testcfgcompanionlegacy() throws {
        let (defaults, name) = mkdefs()
        defer { defaults.removePersistentDomain(forName: name) }
        var settings = BoardSettings.standard
        settings.chineseEnabled = false
        let encoded = try JSONEncoder().encode(settings)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        object.removeValue(forKey: "companion")
        defaults.set(try JSONSerialization.data(withJSONObject: object), forKey: "magicboard.settings.v1")

        let loaded = SharedConfig.ldcfg(defaults: defaults)

        XCTAssertEqual(loaded.companion, .standard)
        XCTAssertFalse(loaded.chineseEnabled)
    }

    // 验证损坏设置回退
    func testcfgbad() {
        let (defaults, name) = mkdefs()
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(Data("bad".utf8), forKey: "magicboard.settings.v1")

        XCTAssertEqual(SharedConfig.ldcfg(defaults: defaults), .standard)
    }

    // 验证布局、颜色与伴侣参数安全归一化
    func testcfgnorm() {
        let (defaults, name) = mkdefs()
        defer { defaults.removePersistentDomain(forName: name) }
        var settings = BoardSettings.standard
        settings.layout = LayoutConfig(height: 900, horizontalGap: -2, verticalGap: 40, outerInset: 0)
        settings.appearance.accent = ThemeColor(red: -1, green: 0.5, blue: 3, alpha: 2)
        settings.companion = CompanionConfig(
            enabled: true,
            host: "  10.0.0.1 \n",
            port: 0,
            workMode: .onlyFunctions,
            targetOS: .macOS,
            pulseDurationMs: 2
        )

        SharedConfig.svcfg(settings, defaults: defaults)
        let loaded = SharedConfig.ldcfg(defaults: defaults)

        XCTAssertEqual(loaded.layout, LayoutConfig(height: 900, horizontalGap: 3, verticalGap: 12, outerInset: 4))

        // 验证持久化时保留上限并校正越界值
        for (height, expected) in [(1024.0, 1024.0), (1100.0, 1024.0), (300.0, 340.0)] {
            settings.layout.height = height
            SharedConfig.svcfg(settings, defaults: defaults)
            XCTAssertEqual(SharedConfig.ldcfg(defaults: defaults).layout.height, expected)
        }
        XCTAssertEqual(loaded.appearance.accent, ThemeColor(red: 0, green: 0.5, blue: 1, alpha: 1))
        XCTAssertEqual(loaded.companion.host, "10.0.0.1")
        XCTAssertEqual(loaded.companion.port, 52088)
        XCTAssertEqual(loaded.companion.pulseDurationMs, 5) // 下限 5ms
    }

    // 验证旧主题迁移为新强调色
    func testcfglegacy() {
        let (defaults, name) = mkdefs()
        defer { defaults.removePersistentDomain(forName: name) }
        let theme = BoardTheme(
            primary: ThemeColor(red: 0.3, green: 0.4, blue: 0.5),
            accent: ThemeColor(red: 0.8, green: 0.7, blue: 0.2)
        )
        SharedConfig.svthm(theme, defaults: defaults)

        let loaded = SharedConfig.ldcfg(defaults: defaults)

        XCTAssertEqual(loaded.appearance.accent, theme.primary)
        XCTAssertEqual(loaded.appearance.mode, .system)
    }

    // 验证扩展状态心跳往返
    func testrpt() {
        let (defaults, name) = mkdefs()
        defer { defaults.removePersistentDomain(forName: name) }
        let report = KeyboardReport(
            lastSeen: Date(timeIntervalSince1970: 1234),
            hasFullAccess: true,
            engineReady: true,
            scheme: .microsoft
        )

        SharedConfig.svrpt(report, defaults: defaults)

        XCTAssertEqual(SharedConfig.ldrpt(defaults: defaults), report)
    }

    // 验证键盘语言状态锁默认值与往返
    func testlanglock() {
        let (defaults, name) = mkdefs()
        defer { defaults.removePersistentDomain(forName: name) }

        XCTAssertEqual(SharedConfig.ldlang(defaults: defaults), .english)

        SharedConfig.svlang(.chinese, defaults: defaults)

        XCTAssertEqual(SharedConfig.ldlang(defaults: defaults), .chinese)
    }

    // 验证损坏的键盘语言状态回退英文
    func testlanglockbad() {
        let (defaults, name) = mkdefs()
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set("unknown", forKey: "magicboard.keyboard.language")

        XCTAssertEqual(SharedConfig.ldlang(defaults: defaults), .english)
    }

    // 验证空配置回退
    func testdflt() {
        let (defaults, name) = mkdefs()
        defer { defaults.removePersistentDomain(forName: name) }

        XCTAssertEqual(SharedConfig.ldthm(defaults: defaults), .cyanOrange)
    }

    // 验证主题往返
    func testrndtrp() {
        let (defaults, name) = mkdefs()
        defer { defaults.removePersistentDomain(forName: name) }
        let theme = BoardTheme(
            primary: ThemeColor(red: 0.2, green: 0.3, blue: 0.4),
            accent: ThemeColor(red: 0.9, green: 0.6, blue: 0.1)
        )

        SharedConfig.svthm(theme, defaults: defaults)

        XCTAssertEqual(SharedConfig.ldthm(defaults: defaults), theme)
    }

    // 验证损坏配置回退
    func testbadcfg() {
        let (defaults, name) = mkdefs()
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(Data("bad".utf8), forKey: "magicboard.theme")

        XCTAssertEqual(SharedConfig.ldthm(defaults: defaults), .cyanOrange)
    }

    // 验证共享容器诊断
    func testdgst() {
        let (defaults, name) = mkdefs()
        defer { defaults.removePersistentDomain(forName: name) }

        XCTAssertTrue(SharedConfig.dgst(defaults: defaults).available)
    }

    // 验证单次 Shift 消费
    func testshft() {
        var state = InputState()
        state.tglshft()

        XCTAssertEqual(state.emit("a"), "A")
        XCTAssertFalse(state.shifted)
        XCTAssertEqual(state.emit("b"), "b")
    }

    // 验证 Caps Lock 持续
    func testcaps() {
        var state = InputState()
        state.tglcaps()

        XCTAssertEqual(state.emit("a"), "A")
        XCTAssertEqual(state.emit("b"), "B")
        XCTAssertTrue(state.capsLocked)
    }

    // 验证 Caps Lock 与 Shift 异或
    func testcapshft() {
        var state = InputState(capsLocked: true)
        state.tglshft()

        XCTAssertEqual(state.emit("a"), "a")
        XCTAssertEqual(state.emit("b"), "B")
        XCTAssertTrue(state.capsLocked)
    }

    // 验证 Shift 替代字符
    func testshftalt() {
        var state = InputState(shifted: true)

        XCTAssertEqual(state.emit("1", alternate: "!", letter: false), "!")
        XCTAssertFalse(state.shifted)
        XCTAssertEqual(state.emit("2", alternate: "@", letter: false), "2")
    }

    // 验证语言切换保留大小写状态
    func testlang() {
        var state = InputState(shifted: true, capsLocked: true)

        state.tgllang()

        XCTAssertEqual(state.language, .chinese)
        XCTAssertTrue(state.shifted)
        XCTAssertTrue(state.capsLocked)
        state.tgllang()
        XCTAssertEqual(state.language, .english)
    }

    // 验证 Caps Lock 保留单次 Shift
    func testcapskeep() {
        var state = InputState(shifted: true)

        state.tglcaps()

        XCTAssertTrue(state.capsLocked)
        XCTAssertTrue(state.shifted)
        XCTAssertEqual(state.emit("a"), "a")
    }

    // 验证 Shift 按下立即启用且空松开保持
    func testshfthold() {
        var state = InputState()

        state.shftdown()
        XCTAssertTrue(state.shifted)
        state.shftup()
        XCTAssertTrue(state.shifted)
    }

    // 验证保持态再次按下松开关闭
    func testshftoff() {
        var state = InputState(shifted: true)

        state.shftdown()
        XCTAssertTrue(state.shifted)
        state.shftup()
        XCTAssertFalse(state.shifted)
    }

    // 验证按住输入期间保持且松开关闭
    func testshftused() {
        var state = InputState()

        state.shftdown()
        XCTAssertEqual(state.emit("a"), "A")
        XCTAssertTrue(state.shifted)
        XCTAssertEqual(state.emit("b"), "B")
        XCTAssertTrue(state.shifted)
        state.shftup()
        XCTAssertFalse(state.shifted)
    }

    // 验证保持态按住输入后松开关闭
    func testlockhold() {
        var state = InputState(shifted: true)

        state.shftdown()
        XCTAssertEqual(state.emit("a"), "A")
        XCTAssertTrue(state.shifted)
        state.shftup()
        XCTAssertFalse(state.shifted)
    }

    // 验证 Shift 取消恢复触摸前状态
    func testshftcncl() {
        var idle = InputState()
        idle.shftdown()
        idle.shftcncl()
        XCTAssertFalse(idle.shifted)

        var latched = InputState(shifted: true)
        latched.shftdown()
        latched.shftcncl()
        XCTAssertTrue(latched.shifted)
    }

    // 验证按住 Shift 与 Caps Lock 异或且不解锁
    func testholdcaps() {
        var state = InputState(capsLocked: true)

        state.shftdown()
        XCTAssertEqual(state.emit("a"), "a")
        XCTAssertTrue(state.shifted)
        XCTAssertTrue(state.capsLocked)
        state.shftup()
        XCTAssertFalse(state.shifted)
        XCTAssertTrue(state.capsLocked)
        XCTAssertEqual(state.emit("b"), "B")
    }

    // 验证中文替代符号跟随按住 Shift
    func testholdzhalt() {
        var state = InputState(language: .chinese)

        state.shftdown()
        XCTAssertEqual(state.emit("【", alternate: "「", letter: false), "「")
        XCTAssertTrue(state.shifted)
        state.shftup()
        XCTAssertFalse(state.shifted)
        XCTAssertEqual(state.language, .chinese)
    }

    // 验证下拖字母大写且不消费修饰状态
    func testdragltr() {
        var idle = InputState()
        XCTAssertEqual(idle.dragout("a"), "A")
        XCTAssertFalse(idle.shifted)
        XCTAssertFalse(idle.capsLocked)

        var latched = InputState(shifted: true, capsLocked: true)
        XCTAssertEqual(latched.dragout("a"), "A")
        XCTAssertTrue(latched.shifted)
        XCTAssertTrue(latched.capsLocked)
    }

    // 验证下拖双层与中文替代符号
    func testdragalt() {
        var state = InputState(language: .chinese)

        XCTAssertEqual(state.dragout("1", alternate: "!", letter: false), "!")
        XCTAssertEqual(state.dragout("【", alternate: "「", letter: false), "「")
        XCTAssertFalse(state.shifted)
        XCTAssertFalse(state.capsLocked)
        XCTAssertEqual(state.language, .chinese)
    }

    // 验证按住期间下拖输入仍在松开时关闭 Shift
    func testholddrag() {
        var state = InputState()

        state.shftdown()
        XCTAssertEqual(state.dragout("a"), "A")
        XCTAssertTrue(state.shifted)
        state.shftup()
        XCTAssertFalse(state.shifted)
    }

    // 验证 HID 组合使用后不保留单次 Shift
    func testshfthiduse() {
        var state = InputState()

        state.shftdown(.left)
        XCTAssertTrue(state.shiftHeld)
        state.shftuse()
        state.shftuse()
        XCTAssertTrue(state.shifted)
        state.shftup(.left)

        XCTAssertFalse(state.shiftHeld)
        XCTAssertFalse(state.shifted)
    }

    // 验证单次 Shift 在连续 HID 方向动作间保持
    func testshftarrs() {
        var state = InputState()

        state.shftdown(.left)
        state.shftup(.left)
        XCTAssertTrue(state.shifted)
        XCTAssertFalse(state.shiftHeld)

        state.shftuse()
        state.shftuse()
        XCTAssertTrue(state.shifted)

        state.shftdown(.left)
        state.shftup(.left)
        XCTAssertFalse(state.shifted)
    }

    // 验证功能层动作消费单次 Shift
    func testfnshftuse() {
        var state = InputState(shifted: true)

        state.usefn()

        XCTAssertFalse(state.shifted)
        XCTAssertFalse(state.shiftHeld)
    }

    // 验证功能层动作保留 Caps Lock 与物理按住状态
    func testfnholdcaps() {
        var state = InputState(capsLocked: true)

        state.shftdown(.left)
        state.usefn()
        XCTAssertTrue(state.shifted)
        XCTAssertTrue(state.shiftHeld)
        XCTAssertTrue(state.capsLocked)
        state.shftup(.left)

        XCTAssertFalse(state.shifted)
        XCTAssertFalse(state.shiftHeld)
        XCTAssertTrue(state.capsLocked)
    }

    // 验证左右 Shift 独立释放
    func testshftpairs() {
        var state = InputState()

        state.shftdown(.left)
        state.shftdown(.right)
        state.shftuse()
        state.shftup(.left)

        XCTAssertTrue(state.shiftHeld)
        XCTAssertTrue(state.shifted)
        state.shftup(.right)
        XCTAssertFalse(state.shiftHeld)
        XCTAssertFalse(state.shifted)
    }

    // 验证左右 Shift 逐个取消恢复初始状态
    func testshftpaircncl() {
        var state = InputState()

        state.shftdown(.left)
        state.shftdown(.right)
        state.shftcncl(.left)

        XCTAssertTrue(state.shiftHeld)
        XCTAssertTrue(state.shifted)
        state.shftcncl(.right)
        XCTAssertFalse(state.shiftHeld)
        XCTAssertFalse(state.shifted)
    }

    // 验证双 Shift 空松开仍只锁定一次
    func testshftpairlock() {
        var state = InputState()

        state.shftdown(.left)
        state.shftdown(.right)
        state.shftup(.left)
        XCTAssertTrue(state.shiftHeld)
        state.shftup(.right)

        XCTAssertFalse(state.shiftHeld)
        XCTAssertTrue(state.shifted)
        XCTAssertEqual(state.emit("a"), "A")
        XCTAssertFalse(state.shifted)
    }

    // 验证修饰键默认状态
    func testActiveShiftLegendMatchesTheNextDigitOrLetterWithoutConsumingShift() {
        var state = InputState()
        XCTAssertEqual(state.activeOutput("1", alternate: "!", letter: false), "1")
        state.tglshft()
        XCTAssertEqual(state.activeOutput("1", alternate: "!", letter: false), "!")
        XCTAssertEqual(state.activeOutput("q"), "Q")
        XCTAssertTrue(state.shifted)
        XCTAssertEqual(state.emit("1", alternate: "!", letter: false), "!")
        XCTAssertEqual(state.activeOutput("1", alternate: "!", letter: false), "1")
        XCTAssertEqual(state.activeOutput("q"), "q")

        state.tglcaps()
        XCTAssertEqual(state.activeOutput("q"), "Q")
        XCTAssertEqual(state.emit("q"), "Q")
        XCTAssertEqual(state.activeOutput("6", alternate: "……", letter: false), "6")
        state.shftdown(.left)
        XCTAssertEqual(state.activeOutput("6", alternate: "……", letter: false), "……")
        XCTAssertEqual(state.emit("6", alternate: "……", letter: false), "……")
        XCTAssertEqual(state.activeOutput("q"), "q")
        state.shftup(.left)
        XCTAssertEqual(state.activeOutput("q"), "Q")
    }

    func testmodsinit() {
        let state = ModifierState()

        XCTAssertFalse(state.isActive)
        XCTAssertFalse(state.contains(.control))
    }

    // 验证五个物理修饰键独立切换
    func testmods() {
        var state = ModifierState()
        let keys: [ModifierKey] = [.control, .leftOption, .leftCommand, .rightCommand, .rightOption]

        for key in keys {
            XCTAssertTrue(state.press(key))
            XCTAssertTrue(state.contains(key))
            XCTAssertTrue(state.isActive)
            XCTAssertTrue(state.release(key))
            XCTAssertFalse(state.contains(key))
            XCTAssertFalse(state.isActive)
        }
    }

    // 验证重复修饰事件保持幂等
    func testmodsdup() {
        var state = ModifierState()

        XCTAssertTrue(state.press(.control))
        XCTAssertFalse(state.press(.control))
        XCTAssertTrue(state.release(.control))
        XCTAssertFalse(state.release(.control))
        XCTAssertFalse(state.isActive)
    }

    // 验证左右同类修饰键互不释放
    func testmodpairs() {
        var state = ModifierState()

        state.press(.leftCommand)
        state.press(.rightCommand)
        XCTAssertTrue(state.release(.leftCommand))
        XCTAssertFalse(state.contains(.leftCommand))
        XCTAssertTrue(state.contains(.rightCommand))
        XCTAssertTrue(state.isActive)
    }

    // 验证一次清理全部修饰键
    func testmodsrst() {
        var state = ModifierState()

        state.press(.control)
        state.press(.leftOption)
        state.tap(.leftOption)
        state.press(.rightCommand)
        state.reset()

        XCTAssertFalse(state.isActive)
        XCTAssertFalse(state.contains(.control))
        XCTAssertFalse(state.contains(.leftOption))
        XCTAssertFalse(state.contains(.rightCommand))
    }

    // 验证单击修饰键立即解除活动状态
    func testmodtap() {
        var state = ModifierState()
        let keys: [ModifierKey] = [.control, .leftOption, .leftCommand, .rightCommand, .rightOption]

        for key in keys {
            XCTAssertTrue(state.press(key))
            state.tap(key)
            XCTAssertFalse(state.contains(key))
            XCTAssertFalse(state.isActive)
        }
    }

    // 验证混合模式单击保持到下一键
    func testlatchonce() {
        var state = ModifierLatchState()

        XCTAssertEqual(state.tap(.leftCommand, sticky: true, mode: .mixed, heldFor: 0.1, at: 1), .keepOnce)
        XCTAssertEqual(state.stage(.leftCommand), .once)
        XCTAssertEqual(state.consumeOnce(), [.leftCommand])
        XCTAssertEqual(state.stage(.leftCommand), .inactive)
    }

    // 验证混合模式双击持续锁定并再次轻点释放
    func testlatchlock() {
        var state = ModifierLatchState()

        XCTAssertEqual(state.tap(.control, sticky: true, mode: .mixed, heldFor: 0.1, at: 1), .keepOnce)
        XCTAssertEqual(state.tap(.control, sticky: true, mode: .mixed, heldFor: 0.1, at: 1.2), .keepLocked)
        XCTAssertEqual(state.stage(.control), .locked)
        XCTAssertEqual(state.tap(.control, sticky: true, mode: .mixed, heldFor: 0.1, at: 2), .release)
        XCTAssertEqual(state.stage(.control), .inactive)
    }

    // 验证关闭 Sticky 或长按时按抬起释放
    func testlatchhold() {
        var state = ModifierLatchState()

        XCTAssertEqual(state.tap(.leftOption, sticky: false, mode: .mixed, heldFor: 0.1, at: 1), .release)
        XCTAssertEqual(state.tap(.leftOption, sticky: true, mode: .hold, heldFor: 0.1, at: 2), .release)
        XCTAssertEqual(state.tap(.leftOption, sticky: true, mode: .mixed, heldFor: 0.4, at: 3), .release)
    }

    // 验证切换模式单击锁定并再次单击释放
    func testlatchtoggle() {
        var state = ModifierLatchState()

        XCTAssertEqual(state.tap(.rightOption, sticky: true, mode: .toggle, heldFor: 0.5, at: 1), .keepLocked)
        XCTAssertEqual(state.tap(.rightOption, sticky: true, mode: .toggle, heldFor: 0.1, at: 2), .release)
    }

    // 验证未越过阈值时保留位移
    func testcursres() {
        var motion = CursorMotion(step: 12)

        XCTAssertEqual(motion.move(x: 7, y: 1), [])
        XCTAssertEqual(motion.move(x: 5, y: 0), [.right])
        XCTAssertEqual(motion.move(x: 11, y: 0), [])
        XCTAssertEqual(motion.move(x: 1, y: 0), [.right])
    }

    // 验证四方向与多步移动
    func testcursdirs() {
        var motion = CursorMotion(step: 12)

        XCTAssertEqual(motion.move(x: -25, y: 2), [.left, .left])
        XCTAssertEqual(motion.move(x: 1, y: -24), [.up, .up])
        XCTAssertEqual(motion.move(x: 0, y: 36), [.down, .down, .down])
        XCTAssertEqual(motion.move(x: 12, y: 0), [.right])
    }

    // 验证主轴选择避免斜向双触发
    func testcursaxis() {
        var motion = CursorMotion(step: 12)

        XCTAssertEqual(motion.move(x: 13, y: 12), [.right])
        XCTAssertEqual(motion.move(x: 11, y: -13), [.up])
    }

    // 验证反向移动丢弃旧方向余量
    func testcursrev() {
        var motion = CursorMotion(step: 12)

        XCTAssertEqual(motion.move(x: 10, y: 0), [])
        XCTAssertEqual(motion.move(x: -3, y: 0), [])
        XCTAssertEqual(motion.move(x: -9, y: 0), [.left])
    }

    // 验证复位清除所有残余位移
    func testcursrst() {
        var motion = CursorMotion(step: 12)

        XCTAssertEqual(motion.move(x: 10, y: -8), [])
        motion.reset()
        XCTAssertEqual(motion.move(x: 2, y: -4), [])
    }
}
