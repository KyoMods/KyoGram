import UIKit
import TelegramPresentationData

final class AstroStartupFailureController: UIViewController {
    private let details: String?
    private let explanation: String?
    private let onRetry: (() -> Void)?

    init(details: String?, explanation: String? = nil, onRetry: (() -> Void)? = nil) {
        self.details = details
        self.explanation = explanation
        self.onRetry = onRetry
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        self.view.backgroundColor = .systemBackground

        let title = UILabel()
        title.text = "KyoGram"
        title.font = .preferredFont(forTextStyle: .largeTitle)
        title.adjustsFontForContentSizeCategory = true

        let message = UILabel()
        message.numberOfLines = 0
        message.font = .preferredFont(forTextStyle: .body)
        message.adjustsFontForContentSizeCategory = true
        message.text = self.explanation ?? kyoStartupText(
            "Startup.StorageFailure",
            "KyoGram could not safely open its data store. No data or encryption key was reset. Unlock the iPhone and relaunch the app.",
            "Не удалось безопасно открыть хранилище KyoGram. Данные и ключ шифрования не сброшены. Разблокируйте iPhone и перезапустите приложение."
        )

        let diagnostics = UITextView()
        diagnostics.isEditable = false
        diagnostics.isSelectable = true
        diagnostics.font = .monospacedSystemFont(ofSize: 13.0, weight: .regular)
        diagnostics.text = self.details
        diagnostics.backgroundColor = .secondarySystemBackground
        diagnostics.layer.cornerRadius = 8.0

        let stack = UIStackView(arrangedSubviews: [title, message])
        if self.onRetry != nil {
            let retry = UIButton(type: .system)
            retry.setTitle(kyoStartupText("Startup.Storage.Retry", "Try Again", "Повторить"), for: .normal)
            retry.titleLabel?.font = .preferredFont(forTextStyle: .headline)
            retry.titleLabel?.adjustsFontForContentSizeCategory = true
            retry.contentHorizontalAlignment = .leading
            retry.heightAnchor.constraint(greaterThanOrEqualToConstant: 44.0).isActive = true
            retry.addTarget(self, action: #selector(self.retryPressed), for: .touchUpInside)
            stack.addArrangedSubview(retry)
        }
        if self.details != nil {
            stack.addArrangedSubview(diagnostics)
            diagnostics.heightAnchor.constraint(greaterThanOrEqualToConstant: 80.0).isActive = true
        }
        stack.axis = .vertical
        stack.spacing = 20.0
        stack.translatesAutoresizingMaskIntoConstraints = false
        self.view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.leadingAnchor, constant: 24.0),
            stack.trailingAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.trailingAnchor, constant: -24.0),
            stack.topAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.topAnchor, constant: 24.0),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: self.view.safeAreaLayoutGuide.bottomAnchor, constant: -24.0)
        ])
    }

    @objc private func retryPressed() {
        self.onRetry?()
    }
}
