import UIKit
import AVFoundation

final class ScanPairViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    private let session = AVCaptureSession()
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private let hintLabel = UILabel()
    private let manualBtn = UIButton(type: .system)
    private var handled = false
    private var configured = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        hintLabel.text = "扫描电脑端高级设置里的二维码"
        hintLabel.textColor = .white
        hintLabel.font = .boldSystemFont(ofSize: 17)
        hintLabel.textAlignment = .center
        hintLabel.numberOfLines = 0
        hintLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(hintLabel)

        manualBtn.setTitle("无法扫码？手动输入地址和令牌", for: .normal)
        manualBtn.setTitleColor(UIColor(white: 0.75, alpha: 1), for: .normal)
        manualBtn.titleLabel?.font = .systemFont(ofSize: 13)
        manualBtn.addTarget(self, action: #selector(onManual), for: .touchUpInside)
        manualBtn.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(manualBtn)

        NSLayoutConstraint.activate([
            hintLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 28),
            hintLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            hintLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            manualBtn.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -28),
            manualBtn.centerXAnchor.constraint(equalTo: view.centerXAnchor),
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        setupCamera()
    }

    private func setupCamera() {
        if configured { return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            startCamera()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] ok in
                DispatchQueue.main.async {
                    if ok {
                        self?.startCamera()
                    } else {
                        self?.hintLabel.text = "需要相机权限才能扫码，请到 设置 → Lumen → 相机 打开"
                    }
                }
            }
        default:
            hintLabel.text = "相机权限被拒绝，请到 设置 → Lumen → 相机 打开，或手动输入"
        }
    }

    private func startCamera() {
        guard !configured else { return }
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            hintLabel.text = "相机不可用，请手动输入地址和令牌"
            return
        }
        configured = true
        session.addInput(input)
        let output = AVCaptureMetadataOutput()
        if session.canAddOutput(output) {
            session.addOutput(output)
            output.setMetadataObjectsDelegate(self, queue: .main)
            if output.availableMetadataObjectTypes.contains(.qr) {
                output.metadataObjectTypes = [.qr]
            }
        }
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        layer.frame = view.bounds
        view.layer.insertSublayer(layer, at: 0)
        previewLayer = layer
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.session.startRunning()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject],
                        from connection: AVCaptureConnection) {
        guard !handled else { return }
        for obj in metadataObjects {
            if let code = obj as? AVMetadataMachineReadableCodeObject, let str = code.stringValue {
                handleScan(str)
                return
            }
        }
    }

    private func handleScan(_ raw: String) {
        guard let comps = URLComponents(string: raw),
              let lan = comps.queryItems?.first(where: { $0.name == "lan" })?.value,
              let token = comps.queryItems?.first(where: { $0.name == "token" })?.value,
              !lan.isEmpty, !token.isEmpty else {
            return
        }
        handled = true
        session.stopRunning()
        finishPair(lan: lan, token: token)
    }

    private func finishPair(lan: String, token: String) {
        hintLabel.text = "正在连接电脑…"
        Api.ping(lan) { [weak self] ok in
            guard let self = self else { return }
            if !ok {
                self.handled = false
                self.hintLabel.text = "连不上电脑：确认手机和电脑在同一 Wi-Fi，然后重新扫码"
                DispatchQueue.global(qos: .userInitiated).async { self.session.startRunning() }
                return
            }
            UserDefaults.standard.set(token, forKey: "token")
            UserDefaults.standard.set(lan, forKey: "base")
            UserDefaults.standard.set(lan, forKey: "lan")
            if let app = UIApplication.shared.delegate as? AppDelegate {
                app.window?.rootViewController = WebViewController()
            }
        }
    }

    @objc private func onManual() {
        let alert = UIAlertController(title: "手动连接",
                                      message: "输入电脑地址和令牌（二维码里的 lan 和 token）",
                                      preferredStyle: .alert)
        alert.addTextField { tf in
            tf.placeholder = "http://192.168.1.37:8765"
            tf.keyboardType = .URL
            tf.autocapitalizationType = .none
            tf.autocorrectionType = .no
        }
        alert.addTextField { tf in
            tf.placeholder = "令牌 token"
            tf.autocapitalizationType = .none
            tf.autocorrectionType = .no
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "连接", style: .default) { [weak self, weak alert] _ in
            guard let self = self, let f = alert?.textFields, f.count >= 2 else { return }
            var addr = (f[0].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let tok = (f[1].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !addr.hasPrefix("http://") && !addr.hasPrefix("https://") {
                addr = "http://" + addr
            }
            while addr.hasSuffix("/") { addr.removeLast() }
            if addr.isEmpty || tok.isEmpty { return }
            self.handled = true
            self.session.stopRunning()
            self.finishPair(lan: addr, token: tok)
        })
        present(alert, animated: true)
    }
}
