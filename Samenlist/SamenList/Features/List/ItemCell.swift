import UIKit

final class ItemCell: UITableViewCell {
    static let reuseID = "ItemCell"

    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let editButton = UIButton(type: .system)
    private let doneButton = UIButton(type: .system)

    var onEdit: (() -> Void)?
    var onDone: (() -> Void)?

    private var isAnimatingDone = false

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)

        titleLabel.font = .preferredFont(forTextStyle: .body)

        subtitleLabel.font = .preferredFont(forTextStyle: .caption1)
        subtitleLabel.textColor = .secondaryLabel
        subtitleLabel.numberOfLines = 1

        let labels = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        labels.axis = .vertical
        labels.spacing = 2

        var editCfg = UIButton.Configuration.plain()
        editCfg.image = UIImage(systemName: "square.and.pencil",
                                withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .regular))
        editCfg.baseForegroundColor = .secondaryLabel
        editButton.configuration = editCfg
        editButton.accessibilityLabel = "Bewerk"
        editButton.addTarget(self, action: #selector(editTapped), for: .touchUpInside)

        var doneCfg = UIButton.Configuration.filled()
        doneCfg.image = UIImage(systemName: "checkmark",
                                withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold))
        doneCfg.baseBackgroundColor = .systemGreen
        doneCfg.baseForegroundColor = .white
        doneCfg.cornerStyle = .medium
        doneCfg.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 10, bottom: 6, trailing: 10)
        doneButton.configuration = doneCfg
        doneButton.accessibilityLabel = "Gereed"
        doneButton.addTarget(self, action: #selector(doneTapped), for: .touchUpInside)

        let buttons = UIStackView(arrangedSubviews: [editButton, doneButton])
        buttons.axis = .horizontal
        buttons.spacing = 4
        buttons.alignment = .center

        let root = UIStackView(arrangedSubviews: [labels, UIView(), buttons])
        root.axis = .horizontal
        root.alignment = .center
        root.spacing = 12
        root.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(root)
        let g = contentView.layoutMarginsGuide
        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: g.topAnchor),
            root.bottomAnchor.constraint(equalTo: g.bottomAnchor),
            root.leadingAnchor.constraint(equalTo: g.leadingAnchor),
            root.trailingAnchor.constraint(equalTo: g.trailingAnchor)
        ])

        selectionStyle = .none
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func prepareForReuse() {
        super.prepareForReuse()
        contentView.transform = .identity
        contentView.alpha = 1.0
        contentView.isHidden = false
        isAnimatingDone = false
        isUserInteractionEnabled = true
    }

    func configure(with item: ShoppingItem) {
        titleLabel.text = item.name
        if let c = item.category, let s = item.store, !s.isEmpty {
            subtitleLabel.text = "\(c) • \(s)"
        } else if let c = item.category {
            subtitleLabel.text = c
        } else if let s = item.store, !s.isEmpty {
            subtitleLabel.text = s
        } else {
            subtitleLabel.text = nil
        }
    }

    @objc private func editTapped() { onEdit?() }

    @objc private func doneTapped() {
        guard !isAnimatingDone else { return }
        isAnimatingDone = true
        isUserInteractionEnabled = false
        UIImpactFeedbackGenerator(style: .light).impactOccurred()

        let dx = contentView.bounds.width * 0.95
        UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseInOut], animations: {
            self.contentView.transform = CGAffineTransform(translationX: dx, y: 0).scaledBy(x: 0.98, y: 0.98)
            self.contentView.alpha = 0.0
        }, completion: { _ in
            self.onDone?()
            self.contentView.isHidden = true
        })
    }
}
