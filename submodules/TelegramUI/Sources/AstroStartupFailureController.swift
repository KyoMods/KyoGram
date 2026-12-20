import UIKit
import TelegramPresentationData

final class AstroStartupFailureController: UIViewController {
    private let details: String

    init(details: String) {
        self.details = details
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
        message.text = kyoStartupText(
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

        let stack = UIStackView(arrangedSubviews: [title, message, diagnostics])
        stack.axis = .vertical
        stack.spacing = 20.0
        stack.translatesAutoresizingMaskIntoConstraints = false
        self.view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.leadingAnchor, constant: 24.0),
            stack.trailingAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.trailingAnchor, constant: -24.0),
            stack.topAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.topAnchor, constant: 24.0),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: self.view.safeAreaLayoutGuide.bottomAnchor, constant: -24.0),
            diagnostics.heightAnchor.constraint(greaterThanOrEqualToConstant: 180.0)
        ])
    }
}
