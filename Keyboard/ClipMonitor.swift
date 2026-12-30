// 仅在键盘可见时同步本机剪贴板
import MagicBoardShared
import UIKit

// 观察复制版本和键盘授权状态
@MainActor final class ClipMonitor: NSObject {
    let history: ClipHistory
    private let defaults: UserDefaults
    private let pasteboard: UIPasteboard
    private let pauseKey = "clipboard.paused"
    private let versionKey = "clipboard.version"
    private var observing = false
    private var reading = false
    private(set) var available = false
    private(set) var message: String?
    var changed: (() -> Void)?

    // 注入剪贴板和本机存储
    init(pasteboard: UIPasteboard = .general, history: ClipHistory = ClipHistory(), defaults: UserDefaults = .standard) {
        self.pasteboard = pasteboard
        self.history = history
        self.defaults = defaults
        super.init()
    }

    // 读取用户的暂停状态
    var paused: Bool { defaults.bool(forKey: pauseKey) }

    // 仅在监听状态变化时订阅或移除通知
    func actvt(_ allowed: Bool) {
        available = allowed
        let enabled = allowed && !paused
        guard observing != enabled else { return }
        observing = enabled
        let center = NotificationCenter.default
        if !enabled {
            center.removeObserver(self, name: UIPasteboard.changedNotification, object: pasteboard)
            return
        }
        center.addObserver(
            self, selector: #selector(chck(_:)), name: UIPasteboard.changedNotification, object: pasteboard
        )
        // 键盘显示或宿主恢复前台时补查当前版本
        chck()
    }

    // 使用者主动暂停或恢复收录
    func tggl() {
        guard available else { return }
        message = nil
        // 恢复时跳过暂停期间留在系统剪贴板的内容
        if paused { mrk(pasteboard.changeCount) }
        defaults.set(!paused, forKey: pauseKey)
        actvt(true)
        changed?()
    }

    // 忽略已经处理的复制操作，保留用户删除和清空的结果
    private func mrk(_ version: Int) {
        defaults.set(version, forKey: versionKey)
    }

    // 只读取第一项符合白名单的表示
    @objc func chck(_: Notification? = nil) {
        guard available, !paused, !reading else { return }
        let version = pasteboard.changeCount
        guard defaults.object(forKey: versionKey) as? Int != version else { return }
        reading = true
        defer { reading = false }
        mrk(version)
        message = nil
        guard let kind = ClipKind.slct(pasteboard.types) else {
            changed?()
            return
        }

        // 每个版本至多请求一次正文；无法取得授权时等待用户手动恢复
        let value: ClipValue?
        switch kind {
        case .text:
            value = pasteboard.string.map(ClipValue.text)
        case .image(let type):
            value = pasteboard.data(forPasteboardType: type).map { .image($0, type: type) }
        }
        guard version == pasteboard.changeCount else { return }
        guard let value else {
            defaults.set(true, forKey: pauseKey)
            message = "读取受限，已暂停"
            actvt(available)
            changed?()
            return
        }
        Task { [weak self, history] in
            let status: String?
            do {
                try await history.sv(value)
                status = nil
            } catch ClipError.tooLarge {
                status = "内容过大"
            } catch ClipError.invalid {
                status = "内容不可用"
            } catch {
                status = "保存失败"
            }
            guard let self else { return }
            if defaults.object(forKey: versionKey) as? Int == version { message = status }
            changed?()
        }
    }

    // 将选中的原始图片写回设备并跳过自身的复制事件
    func cpy(_ bytes: Data, type: String) {
        guard available else { return }
        reading = true
        pasteboard.setItems([[type: bytes]], options: [.localOnly: true])
        mrk(pasteboard.changeCount)
        reading = false
    }
}
