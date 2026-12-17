import UIKit
import Combine

final class AuthViewController: UIViewController, UITextFieldDelegate {
    private let mode: AuthMode
    private let viewModel: AppViewModel
    private var cancellables = Set<AnyCancellable>()

    private let gradientLayer = CAGradientLayer()
    private let loginField = AuthTextField(iconName: "person.fill", placeholder: "Логин", secure: false)
    private let passwordField = AuthTextField(iconName: "lock.fill", placeholder: "Пароль", secure: true)
    private let errorLabel = UILabel()
    private let submitButton = UIButton(type: .system)
    private let resetButton = UIButton(type: .system)
    private let scrollView = UIScrollView()

    init(mode: AuthMode, viewModel: AppViewModel) {
        self.mode = mode
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        configureBackground()
        configureInterface()
        bindViewModel()
        viewModel.authError = nil
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        gradientLayer.frame = view.bounds
    }

    private func configureBackground() {
        view.backgroundColor = .systemBackground
        gradientLayer.colors = [
            UIColor.systemBlue.withAlphaComponent(0.18).cgColor,
            UIColor.systemCyan.withAlphaComponent(0.08).cgColor,
            UIColor.white.cgColor
        ]
        gradientLayer.startPoint = CGPoint(x: 0, y: 0)
        gradientLayer.endPoint = CGPoint(x: 1, y: 1)
        view.layer.insertSublayer(gradientLayer, at: 0)
    }

    private func configureInterface() {
        let iconContainer = UIView()
        iconContainer.backgroundColor = UIColor.white.withAlphaComponent(0.9)
        iconContainer.layer.cornerRadius = 42
        iconContainer.layer.shadowColor = UIColor.systemBlue.withAlphaComponent(0.16).cgColor
        iconContainer.layer.shadowOpacity = 1
        iconContainer.layer.shadowRadius = 18
        iconContainer.layer.shadowOffset = CGSize(width: 0, height: 8)
        iconContainer.translatesAutoresizingMaskIntoConstraints = false

        let icon = UIImageView(image: UIImage(systemName: "shippingbox.fill"))
        icon.tintColor = .systemBlue
        icon.contentMode = .scaleAspectFit
        icon.translatesAutoresizingMaskIntoConstraints = false
        iconContainer.addSubview(icon)

        NSLayoutConstraint.activate([
            iconContainer.widthAnchor.constraint(equalToConstant: 84),
            iconContainer.heightAnchor.constraint(equalToConstant: 84),
            icon.centerXAnchor.constraint(equalTo: iconContainer.centerXAnchor),
            icon.centerYAnchor.constraint(equalTo: iconContainer.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 48),
            icon.heightAnchor.constraint(equalToConstant: 48)
        ])

        let appTitle = UILabel()
        appTitle.text = "Product Catalog"
        appTitle.font = .preferredFont(forTextStyle: .largeTitle).bold()
        appTitle.textAlignment = .center

        let modeTitle = UILabel()
        modeTitle.text = mode.title
        modeTitle.font = .preferredFont(forTextStyle: .title3)
        modeTitle.textColor = .secondaryLabel
        modeTitle.textAlignment = .center

        let headerStack = UIStackView(arrangedSubviews: [iconContainer, appTitle, modeTitle])
        headerStack.axis = .vertical
        headerStack.alignment = .center
        headerStack.spacing = 12

        loginField.textField.delegate = self
        loginField.textField.returnKeyType = .next
        loginField.textField.textContentType = .username
        loginField.textField.autocapitalizationType = .none
        loginField.textField.autocorrectionType = .no

        passwordField.textField.delegate = self
        passwordField.textField.returnKeyType = .done
        passwordField.textField.textContentType = mode == .registration ? .newPassword : .password

        errorLabel.font = .preferredFont(forTextStyle: .footnote)
        errorLabel.textColor = .systemRed
        errorLabel.numberOfLines = 0
        errorLabel.isHidden = true

        var buttonConfiguration = UIButton.Configuration.filled()
        buttonConfiguration.title = mode.buttonTitle
        buttonConfiguration.baseBackgroundColor = .systemBlue
        buttonConfiguration.baseForegroundColor = .white
        buttonConfiguration.cornerStyle = .large
        buttonConfiguration.contentInsets = NSDirectionalEdgeInsets(top: 15, leading: 18, bottom: 15, trailing: 18)
        submitButton.configuration = buttonConfiguration
        submitButton.addTarget(self, action: #selector(submit), for: .touchUpInside)

        let formStack = UIStackView(arrangedSubviews: [loginField, passwordField, errorLabel, submitButton])
        formStack.axis = .vertical
        formStack.spacing = 16

        if mode == .login {
            let helper = UILabel()
            helper.text = "Введите данные, сохранённые при регистрации"
            helper.font = .preferredFont(forTextStyle: .footnote)
            helper.textColor = .secondaryLabel
            helper.textAlignment = .center
            helper.numberOfLines = 0
            formStack.addArrangedSubview(helper)

            resetButton.setTitle("Очистить локальные данные", for: .normal)
            resetButton.setTitleColor(.systemRed, for: .normal)
            resetButton.titleLabel?.font = .preferredFont(forTextStyle: .footnote).bold()
            resetButton.addTarget(self, action: #selector(confirmReset), for: .touchUpInside)
            formStack.addArrangedSubview(resetButton)
        }

        let formContainer = UIView()
        formContainer.backgroundColor = UIColor.systemBackground.withAlphaComponent(0.88)
        formContainer.layer.cornerRadius = 28
        formContainer.layer.shadowColor = UIColor.black.withAlphaComponent(0.08).cgColor
        formContainer.layer.shadowOpacity = 1
        formContainer.layer.shadowRadius = 24
        formContainer.layer.shadowOffset = CGSize(width: 0, height: 12)
        formContainer.translatesAutoresizingMaskIntoConstraints = false
        formStack.translatesAutoresizingMaskIntoConstraints = false
        formContainer.addSubview(formStack)

        NSLayoutConstraint.activate([
            formStack.topAnchor.constraint(equalTo: formContainer.topAnchor, constant: 24),
            formStack.leadingAnchor.constraint(equalTo: formContainer.leadingAnchor, constant: 24),
            formStack.trailingAnchor.constraint(equalTo: formContainer.trailingAnchor, constant: -24),
            formStack.bottomAnchor.constraint(equalTo: formContainer.bottomAnchor, constant: -24)
        ])

        let contentStack = UIStackView(arrangedSubviews: [headerStack, formContainer])
        contentStack.axis = .vertical
        contentStack.spacing = 28
        contentStack.translatesAutoresizingMaskIntoConstraints = false

        scrollView.alwaysBounceVertical = true
        scrollView.keyboardDismissMode = .interactive
        scrollView.showsVerticalScrollIndicator = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        let scrollContentView = UIView()
        scrollContentView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(scrollContentView)
        scrollContentView.addSubview(contentStack)

        let centeredVertically = contentStack.centerYAnchor.constraint(equalTo: scrollContentView.centerYAnchor)
        centeredVertically.priority = .defaultLow
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),

            scrollContentView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            scrollContentView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            scrollContentView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            scrollContentView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            scrollContentView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
            scrollContentView.heightAnchor.constraint(greaterThanOrEqualTo: scrollView.frameLayoutGuide.heightAnchor),

            contentStack.topAnchor.constraint(greaterThanOrEqualTo: scrollContentView.topAnchor, constant: 16),
            contentStack.bottomAnchor.constraint(lessThanOrEqualTo: scrollContentView.bottomAnchor, constant: -16),
            contentStack.centerXAnchor.constraint(equalTo: scrollContentView.centerXAnchor),
            contentStack.leadingAnchor.constraint(greaterThanOrEqualTo: scrollContentView.leadingAnchor, constant: 24),
            contentStack.trailingAnchor.constraint(lessThanOrEqualTo: scrollContentView.trailingAnchor, constant: -24),
            contentStack.widthAnchor.constraint(lessThanOrEqualToConstant: 520),
            contentStack.widthAnchor.constraint(equalTo: scrollContentView.widthAnchor, constant: -48).withPriority(.defaultHigh),
            centeredVertically
        ])
    }

    private func bindViewModel() {
        viewModel.$authError
            .sink { [weak self] error in
                self?.errorLabel.text = error.map { "⚠︎ \($0)" }
                self?.errorLabel.isHidden = error == nil
            }
            .store(in: &cancellables)
    }

    @objc private func submit() {
        view.endEditing(true)
        let login = loginField.textField.text ?? ""
        let password = passwordField.textField.text ?? ""

        switch mode {
        case .registration:
            viewModel.register(login: login, password: password)
        case .login:
            viewModel.login(login: login, password: password)
        }
    }

    @objc private func confirmReset() {
        let alert = UIAlertController(
            title: "Удалить все локальные данные?",
            message: "Будут удалены сохранённые логин, пароль и настройки. Приложение вернётся к первому запуску.",
            preferredStyle: .actionSheet
        )
        alert.addAction(UIAlertAction(title: "Удалить данные", style: .destructive) { [weak self] _ in
            self?.loginField.textField.text = ""
            self?.passwordField.textField.text = ""
            self?.viewModel.resetLocalDataForTesting()
        })
        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        if let popover = alert.popoverPresentationController {
            popover.sourceView = resetButton
            popover.sourceRect = resetButton.bounds
        }
        present(alert, animated: true)
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if textField === loginField.textField {
            passwordField.textField.becomeFirstResponder()
        } else {
            submit()
        }
        return true
    }
}

private final class AuthTextField: UIView {
    let textField = UITextField()

    init(iconName: String, placeholder: String, secure: Bool) {
        super.init(frame: .zero)
        backgroundColor = .white
        layer.cornerRadius = 16
        layer.borderWidth = 1
        layer.borderColor = UIColor.systemBlue.withAlphaComponent(0.18).cgColor
        translatesAutoresizingMaskIntoConstraints = false

        let icon = UIImageView(image: UIImage(systemName: iconName))
        icon.tintColor = .systemBlue
        icon.contentMode = .scaleAspectFit
        icon.translatesAutoresizingMaskIntoConstraints = false

        textField.placeholder = placeholder
        textField.isSecureTextEntry = secure
        textField.font = .preferredFont(forTextStyle: .body)
        textField.translatesAutoresizingMaskIntoConstraints = false

        addSubview(icon)
        addSubview(textField)
        NSLayoutConstraint.activate([
            heightAnchor.constraint(greaterThanOrEqualToConstant: 54),
            icon.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            icon.centerYAnchor.constraint(equalTo: centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 22),
            icon.heightAnchor.constraint(equalToConstant: 22),
            textField.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 12),
            textField.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            textField.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            textField.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }
}

extension UIFont {
    func bold() -> UIFont {
        guard let descriptor = fontDescriptor.withSymbolicTraits(.traitBold) else { return self }
        return UIFont(descriptor: descriptor, size: pointSize)
    }
}

private extension NSLayoutConstraint {
    func withPriority(_ priority: UILayoutPriority) -> NSLayoutConstraint {
        self.priority = priority
        return self
    }
}
