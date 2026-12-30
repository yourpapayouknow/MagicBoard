// 显示本机剪贴板历史和收录状态
import MagicBoardShared
import UIKit

// 展示原文摘要或图片缩略图
private final class ClipCell: UICollectionViewCell {
    let pick = UIButton(type: .custom)
    let remove = UIButton(type: .system)

    // 创建独立的选取和删除触控区
    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.layer.cornerCurve = .continuous
        contentView.layer.cornerRadius = 7
        pick.titleLabel?.numberOfLines = 3
        pick.titleLabel?.lineBreakMode = .byTruncatingTail
        pick.titleLabel?.font = .systemFont(ofSize: 17, weight: .medium)
        pick.imageView?.contentMode = .scaleAspectFit
        remove.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        remove.setPreferredSymbolConfiguration(.init(pointSize: 14), forImageIn: .normal)
        contentView.addSubview(pick)
        contentView.addSubview(remove)
    }

    // 禁止归档构造
    required init?(coder: NSCoder) { nil }

    // 为每条记录保留删除按钮的独立空间
    override func layoutSubviews() {
        super.layoutSubviews()
        let size = contentView.bounds.size
        pick.frame = CGRect(x: 10, y: 6, width: max(0, size.width - 54), height: max(0, size.height - 12))
        remove.frame = CGRect(x: size.width - 44, y: 0, width: 44, height: 44)
    }

    // 重置复用单元格的图片和文字
    func bnd(_ preview: ClipValue, color: UIColor) {
        remove.tintColor = color.withAlphaComponent(0.54)
        pick.setTitleColor(color, for: .normal)
        pick.setTitleColor(color.withAlphaComponent(0.6), for: .highlighted)
        switch preview {
        case .text(let text):
            pick.setImage(nil, for: .normal)
            pick.setTitle(text, for: .normal)
            pick.contentHorizontalAlignment = .leading
            pick.accessibilityLabel = text
            pick.accessibilityHint = "在本机插入"
        case .image(let data, _):
            pick.setTitle(nil, for: .normal)
            pick.setImage(UIImage(data: data), for: .normal)
            pick.imageView?.contentMode = .scaleAspectFit
            pick.contentHorizontalAlignment = .center
            pick.accessibilityLabel = "复制图片"
            pick.accessibilityHint = "写入本机剪贴板"
        }
    }
}

// 复用候选区域的可滚动历史面板
final class ClipPanel: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    let monitor: ClipMonitor
    let globe = UIButton(type: .system)
    var insert: ((String) -> Void)?
    private let bar = UIStackView()
    private let status = UILabel()
    private let toggle = UIButton(type: .system)
    private let clear = UIButton(type: .system)
    private let empty = UILabel()
    private let grid: UICollectionView
    private var items = [ClipRow]()
    private var ink: UIColor = .label
    private var surface: UIColor = .secondarySystemBackground
    private var refresh: Task<Void, Never>?
    private var selection: Task<Void, Never>?

    // 创建工具栏和自适应网格
    init(monitor: ClipMonitor = ClipMonitor()) {
        self.monitor = monitor
        let layout = CandidateFlow()
        layout.minimumInteritemSpacing = 4
        layout.minimumLineSpacing = 4
        grid = UICollectionView(frame: .zero, collectionViewLayout: layout)
        super.init(frame: .zero)
        isHidden = true
        translatesAutoresizingMaskIntoConstraints = false
        accessibilityIdentifier = "clipboard.panel"
        bar.isHidden = true
        bar.isLayoutMarginsRelativeArrangement = true
        bar.layoutMargins = .init(top: 0, left: 4, bottom: 0, right: 4)
        status.font = .systemFont(ofSize: 16, weight: .semibold)
        status.adjustsFontSizeToFitWidth = true
        status.minimumScaleFactor = 0.75
        status.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        btn(globe, "globe", "切换键盘")
        bar.addArrangedSubview(status)
        toggle.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        toggle.widthAnchor.constraint(equalToConstant: 76).isActive = true
        toggle.accessibilityIdentifier = "clipboard.toggle"
        toggle.addAction(UIAction { [weak self] _ in self?.monitor.tggl() }, for: .touchUpInside)
        bar.addArrangedSubview(toggle)
        btn(clear, "trash", "清空历史")
        clear.showsMenuAsPrimaryAction = true
        clear.menu = UIMenu(children: [
            UIAction(title: "清空全部记录", attributes: .destructive) { [weak self] _ in self?.rmv(nil) }
        ])
        grid.accessibilityIdentifier = "clipboard.grid"
        grid.backgroundColor = .clear
        grid.contentInsetAdjustmentBehavior = .never
        grid.dataSource = self
        grid.delegate = self
        grid.register(ClipCell.self, forCellWithReuseIdentifier: "clip")
        empty.font = .systemFont(ofSize: 17, weight: .medium)
        empty.textAlignment = .center
        grid.backgroundView = empty
        addSubview(grid)
        monitor.changed = { [weak self] in self?.rfrsh() }
    }

    // 禁止归档构造
    required init?(coder: NSCoder) { nil }

    // 创建图标按钮
    private func btn(_ button: UIButton, _ icon: String, _ label: String) {
        button.setImage(UIImage(systemName: icon), for: .normal)
        button.accessibilityLabel = label
        button.widthAnchor.constraint(equalToConstant: 44).isActive = true
        bar.addArrangedSubview(button)
    }

    // 工具栏只占切换按钮之前的区域，历史网格覆盖键盘行
    func mnt(_ heading: UIView, before button: UIButton, rows: UIView, in container: UIView) {
        container.addSubview(self)
        heading.addSubview(bar)
        bar.translatesAutoresizingMaskIntoConstraints = false
        grid.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            topAnchor.constraint(equalTo: rows.topAnchor),
            bottomAnchor.constraint(equalTo: rows.bottomAnchor),
            leadingAnchor.constraint(equalTo: rows.leadingAnchor),
            trailingAnchor.constraint(equalTo: rows.trailingAnchor),
            bar.topAnchor.constraint(equalTo: heading.topAnchor),
            bar.bottomAnchor.constraint(equalTo: heading.bottomAnchor),
            bar.leadingAnchor.constraint(equalTo: heading.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: button.leadingAnchor),
            grid.topAnchor.constraint(equalTo: topAnchor),
            grid.bottomAnchor.constraint(equalTo: bottomAnchor),
            grid.leadingAnchor.constraint(equalTo: leadingAnchor),
            grid.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])
    }

    // 应用键盘配色
    func tnt(_ foreground: UIColor, _ key: UIColor) {
        ink = foreground
        surface = key
        bar.tintColor = ink
        status.textColor = ink
        empty.textColor = ink
        grid.reloadData()
    }

    // 展开面板
    func shw() {
        bar.isHidden = false
        isHidden = false
        grid.setContentOffset(.zero, animated: false)
        rfrsh()
    }

    // 离场时取消选取并清理可见摘要
    func cls() {
        bar.isHidden = true
        isHidden = true
        refresh?.cancel()
        selection?.cancel()
        items.removeAll()
        grid.reloadData()
    }

    // 加载最新摘要并刷新权限提示
    func rfrsh() {
        guard !isHidden else { return }
        refresh?.cancel()
        toggle.setTitle(monitor.paused ? "恢复收录" : "暂停收录", for: .normal)
        toggle.isEnabled = monitor.available
        status.text = "剪贴板"
        clear.isEnabled = false
        guard monitor.available else {
            items.removeAll()
            empty.isHidden = false
            empty.text = "请开启完全访问"
            grid.reloadData()
            return
        }
        refresh = Task { [weak self, history = monitor.history] in
            let list = try? await history.lst()
            guard !Task.isCancelled, let self else { return }
            items = list ?? []
            clear.isEnabled = !items.isEmpty
            status.text = monitor.message ?? (items.isEmpty ? "剪贴板" : "剪贴板 · \(items.count)")
            empty.isHidden = !items.isEmpty
            empty.text = list == nil ? "历史不可用" : monitor.paused ? "收录已暂停" : "暂无记录"
            grid.reloadData()
        }
    }

    // 删除历史，不触碰系统剪贴板
    private func rmv(_ id: Int64?) {
        guard monitor.available, !isHidden else { return }
        selection?.cancel()
        Task { [weak self, history = monitor.history] in
            do {
                if let id { try await history.rmv(id) } else { try await history.clr() }
                self?.rfrsh()
            } catch { self?.status.text = "删除失败" }
        }
    }

    // 选取本机记录，离开界面后不再执行操作
    private func slct(_ id: Int64) {
        selection?.cancel()
        selection = Task { [weak self, history = monitor.history] in
            let value = try? await history.ld(id)
            guard !Task.isCancelled, let self, !isHidden, monitor.available else { return }
            switch value {
            case .text(let text):
                insert?(text)
            case .image(let data, let type):
                monitor.cpy(data, type: type)
                status.text = "图片已复制，请粘贴"
                UIAccessibility.post(notification: .announcement, argument: status.text)
            case nil:
                status.text = "读取失败"
            }
        }
    }

    // 返回记录数量
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        items.count
    }

    // 按可用宽度切换列数
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> CGSize {
        let columns = max(1, floor((collectionView.bounds.width + 4) / 236))
        let rows = max(1, floor((collectionView.bounds.height + 4) / 92))
        let width = floor((collectionView.bounds.width + 4) / columns) - 4
        let height = floor((collectionView.bounds.height + 4) / rows) - 4
        return CGSize(width: max(1, width), height: max(80, height))
    }

    // 按记录标识绑定操作，复用时覆盖旧事件
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "clip", for: indexPath) as! ClipCell
        let item = items[indexPath.item]
        let id = item.id
        cell.contentView.backgroundColor = surface
        cell.bnd(item.preview, color: ink)
        cell.pick.accessibilityIdentifier = "clipboard.use.\(indexPath.item)"
        cell.remove.accessibilityIdentifier = "clipboard.remove.\(indexPath.item)"
        cell.remove.accessibilityLabel = "删除第\(indexPath.item + 1)条"
        cell.pick.addAction(UIAction(identifier: .init("use")) { [weak self] _ in self?.slct(id) }, for: .touchUpInside)
        cell.remove.addAction(UIAction(identifier: .init("remove")) { [weak self] _ in self?.rmv(id) }, for: .touchUpInside)
        return cell
    }
}
