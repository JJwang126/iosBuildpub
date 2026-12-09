import UIKit

enum GameStyle {
    static let background = UIColor(red: 18 / 255, green: 20 / 255, blue: 28 / 255, alpha: 1)
    static let card = UIColor(red: 34 / 255, green: 40 / 255, blue: 56 / 255, alpha: 1)
    static let border = UIColor(red: 65 / 255, green: 72 / 255, blue: 92 / 255, alpha: 1)
    static let text = UIColor(red: 232 / 255, green: 236 / 255, blue: 244 / 255, alpha: 1)
    static let muted = UIColor(red: 170 / 255, green: 179 / 255, blue: 200 / 255, alpha: 1)
    static let gold = UIColor(red: 1, green: 203 / 255, blue: 5 / 255, alpha: 1)

    static func button(_ title: String, gold: Bool = false) -> UIButton {
        let button = UIButton(type: .custom)
        button.setTitle(title, for: .normal)
        button.setTitleColor(gold ? self.gold : text, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        button.backgroundColor = card
        button.layer.borderColor = (gold ? self.gold : border).cgColor
        button.layer.borderWidth = 1
        button.layer.cornerRadius = 8
        return button
    }
}

final class ServerSelectionViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = GameStyle.background
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        let logo = UILabel()
        logo.text = "Poke'Catch"
        logo.font = .systemFont(ofSize: 32, weight: .bold)
        logo.textColor = GameStyle.gold
        logo.textAlignment = .center
        stack.addArrangedSubview(logo)
        let subtitle = UILabel()
        subtitle.text = "选择游戏版本"
        subtitle.font = .systemFont(ofSize: 14)
        subtitle.textColor = GameStyle.muted
        subtitle.textAlignment = .center
        stack.addArrangedSubview(subtitle)
        stack.setCustomSpacing(28, after: subtitle)
        for server in GameServer.allCases {
            let button = GameStyle.button(server.title, gold: true)
            button.titleLabel?.font = .systemFont(ofSize: 18, weight: .semibold)
            button.setTitleColor(GameStyle.text, for: .normal)
            button.heightAnchor.constraint(equalToConstant: 64).isActive = true
            button.addAction(UIAction { [weak self] _ in
                self?.navigationController?.pushViewController(BrowserViewController(server: server), animated: true)
            }, for: .touchUpInside)
            stack.addArrangedSubview(button)
        }
        view.addSubview(stack)
        let width = stack.widthAnchor.constraint(equalTo: view.safeAreaLayoutGuide.widthAnchor, constant: -56)
        width.priority = .defaultHigh
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerYAnchor),
            width,
            stack.widthAnchor.constraint(lessThanOrEqualToConstant: 480)
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
    }
}
