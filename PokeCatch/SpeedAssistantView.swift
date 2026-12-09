import UIKit

/// An in-app overlay. Touches outside the handle/panel pass through to the game.
final class SpeedAssistantView: UIView {
    var onChange: ((Int, Bool) -> Void)?
    var onHome: (() -> Void)?
    var onOpen: (() -> Void)?
    private let supported: Bool
    private var speed: Int
    private var enabled: Bool
    private var ready = false
    private let handle = GameStyle.button("速", gold: true)
    private let panel = UIScrollView()
    private let toggle = UISwitch()
    private let status = UILabel()
    private var buttons: [UIButton] = []
    private var rightEdge = UserDefaults.standard.object(forKey: "speed_handle_right") as? Bool ?? true
    private var heightFraction = CGFloat(UserDefaults.standard.object(forKey: "speed_handle_height") as? Double ?? 0.5)
    private var dragging = false
    private var dragStart = CGPoint.zero

    init(server: GameServer, speed: Int, enabled: Bool) {
        supported = server.supportsSpeed
        self.speed = speed
        self.enabled = enabled
        super.init(frame: .zero)
        handle.titleLabel?.font = .systemFont(ofSize: 11, weight: .semibold)
        handle.backgroundColor = GameStyle.background.withAlphaComponent(0.92)
        handle.accessibilityLabel = "辅助工具，点击展开，拖动可移动位置"
        handle.addTarget(self, action: #selector(openPanel), for: .touchUpInside)
        handle.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(drag(_:))))
        addSubview(handle)
        buildPanel()
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func label(_ text: String, color: UIColor = GameStyle.muted, size: CGFloat = 12) -> UILabel {
        let label = UILabel()
        label.text = text
        label.textColor = color
        label.font = .systemFont(ofSize: size)
        label.numberOfLines = 0
        return label
    }

    private func buildPanel() {
        panel.backgroundColor = GameStyle.background
        panel.layer.cornerRadius = 8
        panel.layer.borderColor = GameStyle.border.cgColor
        panel.layer.borderWidth = 1
        panel.translatesAutoresizingMaskIntoConstraints = false
        panel.isHidden = true
        addSubview(panel)
        let content = UIStackView()
        content.axis = .vertical
        content.spacing = 8
        content.translatesAutoresizingMaskIntoConstraints = false
        panel.addSubview(content)
        content.addArrangedSubview(label("辅助工具", color: GameStyle.gold, size: 16))
        if supported {
            let toggleRow = UIStackView(arrangedSubviews: [label("辅助加速", color: GameStyle.text, size: 13), toggle])
            toggle.onTintColor = GameStyle.gold
            toggle.isOn = enabled
            toggle.addTarget(self, action: #selector(changeToggle), for: .valueChanged)
            content.addArrangedSubview(toggleRow)
            let row = UIStackView()
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.alignment = .fill
            row.spacing = 4
            for value in GameSpeedAdapter.speeds {
                let button = GameStyle.button("\(value)×")
                button.titleLabel?.font = .systemFont(ofSize: 12, weight: .medium)
                button.titleLabel?.numberOfLines = 1
                button.titleLabel?.adjustsFontSizeToFitWidth = true
                button.titleLabel?.minimumScaleFactor = 0.75
                button.heightAnchor.constraint(equalToConstant: 36).isActive = true
                button.addAction(UIAction { [weak self] _ in
                    guard let self else { return }
                    self.speed = value
                    self.refresh()
                    self.onChange?(value, self.enabled)
                }, for: .touchUpInside)
                buttons.append(button)
                row.addArrangedSubview(button)
            }
            content.addArrangedSubview(row)
            content.addArrangedSubview(label("关闭：使用游戏原版 1× / 3×\n开启：以 1× 为基准，辅助倍率不叠加"))
        }
        status.font = .systemFont(ofSize: 12)
        status.textColor = GameStyle.muted
        status.numberOfLines = 0
        content.addArrangedSubview(status)
        let home = GameStyle.button("返回主界面", gold: true)
        home.heightAnchor.constraint(equalToConstant: 40).isActive = true
        home.addAction(UIAction { [weak self] _ in self?.onHome?() }, for: .touchUpInside)
        content.addArrangedSubview(home)
        let close = GameStyle.button("收起")
        close.heightAnchor.constraint(equalToConstant: 36).isActive = true
        close.addAction(UIAction { [weak self] _ in
            self?.panel.isHidden = true
            self?.handle.isHidden = false
        }, for: .touchUpInside)
        content.addArrangedSubview(close)
        let width = panel.widthAnchor.constraint(equalToConstant: 264)
        width.priority = .defaultHigh
        let height = panel.heightAnchor.constraint(equalTo: content.heightAnchor, constant: 20)
        height.priority = .defaultHigh
        NSLayoutConstraint.activate([
            panel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            panel.centerYAnchor.constraint(equalTo: centerYAnchor),
            panel.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, constant: -16),
            panel.heightAnchor.constraint(lessThanOrEqualTo: heightAnchor, constant: -16),
            width, height,
            content.topAnchor.constraint(equalTo: panel.contentLayoutGuide.topAnchor, constant: 10),
            content.bottomAnchor.constraint(equalTo: panel.contentLayoutGuide.bottomAnchor, constant: -10),
            content.leadingAnchor.constraint(equalTo: panel.contentLayoutGuide.leadingAnchor, constant: 12),
            content.trailingAnchor.constraint(equalTo: panel.contentLayoutGuide.trailingAnchor, constant: -12),
            content.widthAnchor.constraint(equalTo: panel.frameLayoutGuide.widthAnchor, constant: -24)
        ])
    }

    func update(ready: Bool) {
        self.ready = ready
        refresh()
    }

    private func refresh() {
        toggle.isEnabled = supported && ready
        for (index, button) in buttons.enumerated() {
            let selected = GameSpeedAdapter.speeds[index] == speed
            button.backgroundColor = selected ? GameStyle.gold : GameStyle.card
            button.setTitleColor(selected ? GameStyle.background : GameStyle.text, for: .normal)
            button.isEnabled = ready
            button.accessibilityValue = selected ? "已选中" : nil
        }
        handle.setTitle(!supported ? "助" : ready && enabled ? "\(speed)×" : "速", for: .normal)
        status.text = !supported ? "国际服 · 暂未适配辅助倍速" : !ready ? "尚未接入倍速或正在加载游戏" :
            enabled ? "辅助已开启：\(speed)×" : "辅助已关闭 · 原版倍率可用"
    }

    @objc private func changeToggle() {
        enabled = toggle.isOn
        refresh()
        onChange?(speed, enabled)
    }

    @objc private func openPanel() {
        panel.isHidden = false
        handle.isHidden = true
        onOpen?()
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        return hit === self ? nil : hit
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard !dragging else { return }
        let size = CGSize(width: 40, height: 32)
        handle.frame = CGRect(x: rightEdge ? max(0, bounds.width - size.width) : 0,
                              y: max(0, min(1, heightFraction)) * max(0, bounds.height - size.height),
                              width: size.width, height: size.height)
    }

    @objc private func drag(_ gesture: UIPanGestureRecognizer) {
        if gesture.state == .began { dragging = true; dragStart = handle.frame.origin }
        let delta = gesture.translation(in: self)
        handle.frame.origin = CGPoint(
            x: max(0, min(bounds.width - handle.bounds.width, dragStart.x + delta.x)),
            y: max(0, min(bounds.height - handle.bounds.height, dragStart.y + delta.y)))
        if gesture.state == .ended || gesture.state == .cancelled {
            rightEdge = handle.frame.midX >= bounds.midX
            heightFraction = handle.frame.minY / max(1, bounds.height - handle.bounds.height)
            UserDefaults.standard.set(rightEdge, forKey: "speed_handle_right")
            UserDefaults.standard.set(Double(heightFraction), forKey: "speed_handle_height")
            dragging = false
            setNeedsLayout()
        }
    }
}
