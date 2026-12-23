import UIKit

final class PairViewController: UIViewController {
    private let titleLabel = UILabel()
    private let subLabel = UILabel()
    private let addrField = UITextField()
    private let codeField = UITextField()
    private let btn = UIButton(type: .system)
    private let errLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.043, green: 0.059, blue: 0.102, alpha: 1)
        navigationController?.setNavigationBarHidden(true, animated: false)

        titleLabel.text = "连接电脑"
        titleLabel.textColor = .white
        titleLabel.font = .boldSystemFont(ofSize: 24)

        subLabel.text = "输入电脑端「手机端」卡片里的内网地址和配对码，手机与电脑需在同一 Wi-Fi 或使用外网地址。"
        subLabel.textColor = UIColor(white: 0.62, alpha: 1)
        subLabel.font = .systemFont(ofSize: 13)
        subLabel.numberOfLines = 0

        styleField(addrField, placeholder: "http://192.168.1.20:8765")
        addrField.keyboardType = .URL
        addrField.autocapitalizationType = .none
        addrField.autocorrectionType = .no
        addrField.text = UserDefaults.standard.string(forKey: "pair_addr") ?? ""

        styleField(codeField, placeholder: "6 位配对码")
        codeField.keyboardType = .numberPad

        btn.setTitle("连接", for: .normal)
        btn.setTitleColor(.white, for: .normal)
        btn.titleLabel?.font = .boldSystemFont(ofSize: 16)
        btn.backgroundColor = UIColor(red: 0.31, green: 0.49, blue: 1.0, alpha: 1)
        btn.layer.cornerRadius = 10
        btn.addTarget(self, action: #selector(onConnect), for: .touchUpInside)

        errLabel.textColor = UIColor(red: 0.97, green: 0.44, blue: 0.44, alpha: 1)
        errLabel.font = .systemFont(ofSize: 12)
        errLabel.numberOfLines = 0
        errLabel.textAlignment = .center

        let stack = UIStackView(arrangedSubviews: [titleLabel, subLabel, addrField, codeField, btn, errLabel])
        stack.axis = .vertical
        stack.spacing = 14
        stack.setCustomSpacing(8, after: titleLabel)
        stack.setCustomSpacing(22, after: subLabel)
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -40),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 26),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -26),
            addrField.heightAnchor.constraint(equalToConstant: 46),
            codeField.heightAnchor.constraint(equalToConstant: 46),
            btn.heightAnchor.constraint(equalToConstant: 48),
        ])
    }

    private func styleField(_ f: UITextField, placeholder: String) {
        f.placeholder = placeholder
        f.textColor = .white
        f.backgroundColor = UIColor(red: 0.078, green: 0.11, blue: 0.188, alpha: 1)
        f.layer.cornerRadius = 10
        f.layer.borderWidth = 1
        f.layer.borderColor = UIColor(red: 0.13, green: 0.19, blue: 0.30, alpha: 1).cgColor
        f.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 1))
        f.leftViewMode = .always
        f.autocorrectionType = .no
        f.autocapitalizationType = .none
    }

    @objc private func onConnect() {
        var addr = (addrField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let code = (codeField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !addr.hasPrefix("http://") && !addr.hasPrefix("https://") {
            addr = "http://" + addr
        }
        while addr.hasSuffix("/") { addr.removeLast() }
        if addr.isEmpty || code.isEmpty {
            errLabel.text = "请填写地址和配对码"
            return
        }
        errLabel.text = "连接中…"
        btn.isEnabled = false
        UserDefaults.standard.set(addr, forKey: "pair_addr")
        Api.ping(addr) { [weak self] ok in
            guard let self = self else { return }
            if !ok {
                self.btn.isEnabled = true
                self.errLabel.text = "连不上这个地址：确认电脑端助手已打开、手机和电脑在同一 Wi-Fi，或改用外网地址"
                return
            }
            Api.pair(baseUrl: addr, code: code) { obj in
                self.btn.isEnabled = true
                guard let obj = obj, (obj["ok"] as? Bool) == true,
                      let token = obj["token"] as? String, !token.isEmpty else {
                    self.errLabel.text = (obj?["msg"] as? String) ?? "配对失败"
                    return
                }
                UserDefaults.standard.set(token, forKey: "token")
                UserDefaults.standard.set(addr, forKey: "base")
                UserDefaults.standard.set(addr, forKey: "lan")
                if let wan = obj["wan"] as? String, !wan.isEmpty {
                    UserDefaults.standard.set(wan, forKey: "wan")
                }
                if let app = UIApplication.shared.delegate as? AppDelegate {
                    app.window?.rootViewController = WebViewController()
                }
            }
        }
    }
}
