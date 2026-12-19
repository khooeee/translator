import UIKit

/// The file prompts with a primary Save button. Presented over the editor.
final class SavePromptViewController: UIViewController {
    enum Prompt {
        case fileName(title: String, actionTitle: String, suggestion: String, save: (String) -> Void)
        case unsavedChanges(fileName: String, save: () -> Void, discard: () -> Void)
    }

    private let prompt: Prompt
    private let heading = UILabel()
    private let buttons = UIStackView()
    private let saveButton = UIButton(configuration: .filled())
    private var nameField: UITextField?
    private var isFinishing = false

    init(_ prompt: Prompt) {
        self.prompt = prompt
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black.withAlphaComponent(0.35)
        view.accessibilityViewIsModal = true

        heading.font = .preferredFont(forTextStyle: .headline)
        heading.adjustsFontForContentSizeCategory = true
        heading.numberOfLines = 0
        heading.accessibilityTraits.insert(.header)

        TranslationTheme.configurePrimaryButton(saveButton) {
            $0.title = String(localized: "Save", bundle: .appLanguage)
        }
        saveButton.addTarget(self, action: #selector(savePressed), for: .primaryActionTriggered)

        let cancel = makeButton(String(localized: "Cancel", bundle: .appLanguage), color: .label, action: #selector(cancelPressed))
        let content = UIStackView(arrangedSubviews: [heading])
        content.axis = .vertical
        content.spacing = 12
        switch prompt {
        case .fileName(let title, let actionTitle, let suggestion, _):
            heading.text = title
            saveButton.configuration?.title = actionTitle
            let message = UILabel()
            message.text = String(localized: "Enter a name for this file.", bundle: .appLanguage)
            message.textColor = .secondaryLabel
            message.font = .preferredFont(forTextStyle: .subheadline)
            message.adjustsFontForContentSizeCategory = true
            message.numberOfLines = 0
            content.addArrangedSubview(message)
            let field = makeNameField(suggestion: suggestion)
            content.addArrangedSubview(field)
            nameField = field
            updateSaveButton()
            buttons.addArrangedSubview(cancel)
            buttons.addArrangedSubview(saveButton)
        case .unsavedChanges(let fileName, _, _):
            heading.text = String(localized: "Do you want to save the changes made to “\(fileName)”?", bundle: .appLanguage)
            let discard = makeButton(String(localized: "Don’t Save", bundle: .appLanguage), color: .systemRed, action: #selector(discardPressed))
            buttons.addArrangedSubview(saveButton)
            buttons.addArrangedSubview(discard)
            buttons.addArrangedSubview(cancel)
        }
        content.addArrangedSubview(buttons)
        buttons.distribution = .fillEqually
        buttons.spacing = 8
        for button in buttons.arrangedSubviews {
            button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        }
        updateButtonLayout()
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (self: Self, _) in
            self.updateButtonLayout()
        }
        installCard(containing: content)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if let field = nameField {
            field.becomeFirstResponder()
            let end = field.endOfDocument
            field.selectedTextRange = field.textRange(from: end, to: end)
        } else {
            becomeFirstResponder()
        }
        UIAccessibility.post(notification: .screenChanged, argument: nameField as UIView? ?? heading)
    }

    override var canBecomeFirstResponder: Bool { true }

    override var keyCommands: [UIKeyCommand]? {
        let escape = UIKeyCommand(input: UIKeyCommand.inputEscape, modifierFlags: [], action: #selector(cancelPressed))
        guard nameField == nil else { return [escape] }
        return [escape, UIKeyCommand(input: "\r", modifierFlags: [], action: #selector(savePressed))]
    }

    override func accessibilityPerformEscape() -> Bool {
        cancelPressed()
        return true
    }

    private func makeNameField(suggestion: String) -> UITextField {
        let field = UITextField()
        field.text = suggestion
        field.placeholder = String(localized: "Name", bundle: .appLanguage)
        field.accessibilityLabel = field.placeholder
        field.font = .preferredFont(forTextStyle: .body)
        field.adjustsFontForContentSizeCategory = true
        field.borderStyle = .roundedRect
        field.clearButtonMode = .whileEditing
        field.autocapitalizationType = .sentences
        field.returnKeyType = .done
        field.enablesReturnKeyAutomatically = true
        field.addTarget(self, action: #selector(updateSaveButton), for: .editingChanged)
        field.addTarget(self, action: #selector(savePressed), for: .editingDidEndOnExit)
        field.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        return field
    }

    private func makeButton(_ title: String, color: UIColor, action: Selector) -> UIButton {
        var configuration = UIButton.Configuration.gray()
        configuration.title = title
        configuration.titleAlignment = .center
        configuration.titleLineBreakMode = .byWordWrapping
        configuration.buttonSize = .large
        configuration.cornerStyle = .capsule
        configuration.baseForegroundColor = color
        let button = UIButton(configuration: configuration)
        button.addTarget(self, action: action, for: .primaryActionTriggered)
        return button
    }

    private func installCard(containing content: UIStackView) {
        let card = UIVisualEffectView(effect: UIBlurEffect(style: .systemMaterial))
        card.layer.cornerRadius = 28
        card.layer.cornerCurve = .continuous
        card.clipsToBounds = true
        let scroll = UIScrollView()
        scroll.contentInsetAdjustmentBehavior = .never
        let available = UILayoutGuide()
        view.addLayoutGuide(available)
        view.addSubview(card)
        card.contentView.addSubview(scroll)
        scroll.addSubview(content)
        for item in [card, scroll, content] {
            item.translatesAutoresizingMaskIntoConstraints = false
        }

        let safeArea = view.safeAreaLayoutGuide
        let width = card.widthAnchor.constraint(equalToConstant: 340)
        width.priority = .defaultHigh
        let height = scroll.frameLayoutGuide.heightAnchor.constraint(equalTo: content.heightAnchor, constant: 36)
        height.priority = UILayoutPriority(749)
        let frame = scroll.frameLayoutGuide
        let scrollContent = scroll.contentLayoutGuide
        NSLayoutConstraint.activate([
            available.topAnchor.constraint(equalTo: safeArea.topAnchor, constant: 12),
            available.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor, constant: -12),
            card.centerXAnchor.constraint(equalTo: safeArea.centerXAnchor),
            card.leadingAnchor.constraint(greaterThanOrEqualTo: safeArea.leadingAnchor, constant: 16),
            card.trailingAnchor.constraint(lessThanOrEqualTo: safeArea.trailingAnchor, constant: -16),
            card.centerYAnchor.constraint(equalTo: available.centerYAnchor),
            card.topAnchor.constraint(greaterThanOrEqualTo: available.topAnchor),
            card.bottomAnchor.constraint(lessThanOrEqualTo: available.bottomAnchor),
            width, height,
            scroll.topAnchor.constraint(equalTo: card.contentView.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: card.contentView.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: card.contentView.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: card.contentView.trailingAnchor),
            content.topAnchor.constraint(equalTo: scrollContent.topAnchor, constant: 18),
            content.bottomAnchor.constraint(equalTo: scrollContent.bottomAnchor, constant: -18),
            content.leadingAnchor.constraint(equalTo: scrollContent.leadingAnchor, constant: 18),
            content.trailingAnchor.constraint(equalTo: scrollContent.trailingAnchor, constant: -18),
            scrollContent.widthAnchor.constraint(equalTo: frame.widthAnchor),
        ])
    }

    private func updateButtonLayout() {
        let sideBySide = nameField != nil && !traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        buttons.axis = sideBySide ? .horizontal : .vertical
    }

    @objc private func updateSaveButton() {
        saveButton.isEnabled = ConversationFileName.clean(nameField?.text ?? "") != nil
    }

    @objc private func savePressed() {
        switch prompt {
        case .fileName(_, _, _, let save):
            guard let name = ConversationFileName.clean(nameField?.text ?? "") else { return }
            finish { save(name) }
        case .unsavedChanges(_, let save, _):
            finish(then: save)
        }
    }

    @objc private func discardPressed() {
        guard case .unsavedChanges(_, _, let discard) = prompt else { return }
        finish(then: discard)
    }

    @objc private func cancelPressed() {
        finish()
    }

    private func finish(then action: (() -> Void)? = nil) {
        guard !isFinishing else { return }
        isFinishing = true
        dismiss(animated: true, completion: action)
    }
}
