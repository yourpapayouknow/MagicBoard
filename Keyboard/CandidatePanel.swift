// 按候选实际字宽逐行排布，复用可见单元格
import MagicBoardShared
import UIKit

// 在候选词和剪贴板网格尺寸变化时重新排版
final class CandidateFlow: UICollectionViewFlowLayout {
    override func shouldInvalidateLayout(forBoundsChange newBounds: CGRect) -> Bool {
        newBounds.size != collectionView?.bounds.size || super.shouldInvalidateLayout(forBoundsChange: newBounds)
    }
}

private final class CandidateCell: UICollectionViewCell {
    let label = UILabel()

    override var isHighlighted: Bool {
        didSet { contentView.alpha = isHighlighted ? 0.6 : 1 }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.layer.cornerCurve = .continuous
        contentView.layer.cornerRadius = 7
        label.textAlignment = .center
        label.lineBreakMode = .byCharWrapping
        label.numberOfLines = 0
        contentView.addSubview(label)
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = contentView.bounds.insetBy(dx: 8, dy: 2)
    }
}

final class CandidatePanel: UICollectionView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    private var choices: [CandidateChoice] = []
    private var foreground = UIColor.label
    private var surface = UIColor.secondarySystemBackground
    private let regular = UIFont.systemFont(ofSize: 21)
    private let leading = UIFont.systemFont(ofSize: 21, weight: .semibold)
    var onSelect: ((CandidateChoice) -> Void)?

    init() {
        let flow = CandidateFlow()
        flow.minimumInteritemSpacing = 4
        flow.minimumLineSpacing = 4
        super.init(frame: .zero, collectionViewLayout: flow)
        translatesAutoresizingMaskIntoConstraints = false
        isHidden = true
        backgroundColor = .clear
        contentInsetAdjustmentBehavior = .never
        accessibilityIdentifier = "candidate.panel"
        register(CandidateCell.self, forCellWithReuseIdentifier: "word")
        dataSource = self
        delegate = self
    }

    required init?(coder: NSCoder) { nil }

    func setColors(foreground: UIColor, surface: UIColor) {
        self.foreground = foreground
        self.surface = surface
        for case let cell as CandidateCell in visibleCells {
            cell.label.textColor = foreground
            cell.contentView.backgroundColor = surface
        }
    }

    func show(_ words: [CandidateChoice]) {
        choices = words
        isHidden = words.isEmpty
        setContentOffset(.zero, animated: false)
        reloadData()
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        choices.count
    }

    func collectionView(
        _ collectionView: UICollectionView,
        layout collectionViewLayout: UICollectionViewLayout,
        sizeForItemAt indexPath: IndexPath
    ) -> CGSize {
        let width = max(1, bounds.width)
        let text = choices[indexPath.item].text as NSString
        let font = indexPath.item == 0 ? leading : regular
        let attrs: [NSAttributedString.Key: Any] = [.font: font]
        let desired = ceil(text.size(withAttributes: attrs).width) + 20
        // 整行放不下的长词独占一行并折行；普通行将可用高度等分为完整触控区。
        let rows = max(1, floor((bounds.height + 4) / 48))
        var height = max(44, floor((bounds.height + 4) / rows) - 4)
        if desired > width {
            let size = CGSize(width: max(1, width - 16), height: CGFloat.greatestFiniteMagnitude)
            let box = text.boundingRect(with: size, options: [.usesLineFragmentOrigin, .usesFontLeading],
                                        attributes: attrs, context: nil)
            height = max(height, ceil(box.height) + 8)
        }
        return CGSize(width: min(width, max(44, desired)), height: height)
    }

    func collectionView(
        _ collectionView: UICollectionView,
        cellForItemAt indexPath: IndexPath
    ) -> UICollectionViewCell {
        let cell = dequeueReusableCell(withReuseIdentifier: "word", for: indexPath) as! CandidateCell
        let choice = choices[indexPath.item]
        cell.label.text = choice.text
        cell.label.font = indexPath.item == 0 ? leading : regular
        cell.label.textColor = foreground
        cell.contentView.backgroundColor = surface
        cell.accessibilityLabel = "候选词 \(choice.text)"
        cell.accessibilityIdentifier = "candidate.item.\(indexPath.item)"
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        deselectItem(at: indexPath, animated: false)
        guard choices.indices.contains(indexPath.item) else { return }
        onSelect?(choices[indexPath.item])
    }
}
