import UIKit

extension TranslationViewController {
    static func stacksLanguagePickers(in traits: UITraitCollection) -> Bool {
        traits.preferredContentSizeCategory.isAccessibilityCategory && traits.verticalSizeClass != .compact
    }

    func layout() {
        let languagePickers = UIStackView(arrangedSubviews: [sourceButton, targetButton])
        languagePickers.distribution = .fillEqually
        languagePickers.spacing = 8
        let updateLanguagePickerAxis = { (traits: UITraitCollection) in
            languagePickers.axis = Self.stacksLanguagePickers(in: traits) ? .vertical : .horizontal
        }
        updateLanguagePickerAxis(traitCollection)
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self, UITraitVerticalSizeClass.self]) { (controller: TranslationViewController, _) in
            updateLanguagePickerAxis(controller.traitCollection)
        }
        let languageRow = languagePickers
        languageRow.translatesAutoresizingMaskIntoConstraints = false

        let controls = UIStackView(arrangedSubviews: [speakButton, faceToFaceButton, converseButton, speechButton])
        controls.alignment = .center
        controls.spacing = 10

        let statusRow = UIStackView(arrangedSubviews: [statusView, levelMeter])
        statusRow.alignment = .center
        statusRow.spacing = 12

        let footer = UIStackView(arrangedSubviews: [controls, statusRow])
        footer.axis = .vertical
        footer.spacing = 8

        let bottomStack = UIStackView(arrangedSubviews: [noticeView, footer])
        bottomStack.axis = .vertical
        bottomStack.spacing = 12
        bottomStack.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(languageRow)
        view.addSubview(tableView)
        faceToFaceView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(faceToFaceView)
        view.addSubview(jumpButton)
        view.addSubview(bottomStack)

        let margins = view.layoutMarginsGuide
        let readable = view.readableContentGuide
        let portraitTableTop = tableView.topAnchor.constraint(equalTo: languageRow.bottomAnchor, constant: 8)
        let compactTableTop = tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor)
        let buttonHeight = converseButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 56)
        let compactMeterWidth = levelMeter.widthAnchor.constraint(equalToConstant: 44)
        NSLayoutConstraint.activate([
            languageRow.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            languageRow.leadingAnchor.constraint(equalTo: readable.leadingAnchor),
            languageRow.trailingAnchor.constraint(equalTo: readable.trailingAnchor),
            sourceButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
            targetButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),

            portraitTableTop,
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: bottomStack.topAnchor, constant: -8),
            faceToFaceView.topAnchor.constraint(equalTo: tableView.topAnchor),
            faceToFaceView.bottomAnchor.constraint(equalTo: tableView.bottomAnchor),
            faceToFaceView.leadingAnchor.constraint(equalTo: tableView.leadingAnchor),
            faceToFaceView.trailingAnchor.constraint(equalTo: tableView.trailingAnchor),

            jumpButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            jumpButton.bottomAnchor.constraint(equalTo: tableView.bottomAnchor, constant: -24),
            jumpButton.leadingAnchor.constraint(greaterThanOrEqualTo: readable.leadingAnchor),
            jumpButton.trailingAnchor.constraint(lessThanOrEqualTo: readable.trailingAnchor),
            jumpButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 48),

            bottomStack.leadingAnchor.constraint(equalTo: readable.leadingAnchor),
            bottomStack.trailingAnchor.constraint(equalTo: readable.trailingAnchor),
            bottomStack.bottomAnchor.constraint(equalTo: margins.bottomAnchor, constant: -8),
            buttonHeight,
            speechButton.heightAnchor.constraint(equalTo: converseButton.heightAnchor),
            equalListeningButtonWidths,
            speakButton.widthAnchor.constraint(equalToConstant: 48),
            speakButton.heightAnchor.constraint(equalTo: speakButton.widthAnchor),
            faceToFaceButton.widthAnchor.constraint(equalTo: speakButton.widthAnchor),
            faceToFaceButton.heightAnchor.constraint(equalTo: speakButton.heightAnchor),
            levelMeter.widthAnchor.constraint(greaterThanOrEqualToConstant: 44),
        ])
        // iPhone landscape and Face to Face give the captions the From and To row's space.
        applyLanguageRowShown = { shown in
            languageRow.isHidden = !shown
            if shown {
                compactTableTop.isActive = false
                portraitTableTop.isActive = true
            } else {
                portraitTableTop.isActive = false
                compactTableTop.isActive = true
            }
        }
        applyCompactLayout = { compact in
            footer.axis = compact ? .horizontal : .vertical
            footer.alignment = compact ? .center : .fill
            footer.distribution = compact ? .equalSpacing : .fill
            footer.spacing = compact ? 16 : 8
            buttonHeight.constant = compact ? 48 : 56
            compactMeterWidth.isActive = compact
        }
        tableView.cellLayoutMarginsFollowReadableWidth = true

        // Invisible; on iPad its popover points at the top corner, under ⋯.
        let picker = routePicker.view
        picker.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(picker)
        NSLayoutConstraint.activate([
            picker.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            picker.trailingAnchor.constraint(equalTo: margins.trailingAnchor),
            picker.widthAnchor.constraint(equalToConstant: 44),
            picker.heightAnchor.constraint(equalToConstant: 1),
        ])

        if let source = pictureInPicture?.sourceView {
            source.translatesAutoresizingMaskIntoConstraints = false
            view.insertSubview(source, belowSubview: tableView)
            let preferredWidth = source.widthAnchor.constraint(equalTo: readable.widthAnchor)
            preferredWidth.priority = .defaultHigh
            NSLayoutConstraint.activate([
                source.centerXAnchor.constraint(equalTo: readable.centerXAnchor),
                source.centerYAnchor.constraint(equalTo: tableView.centerYAnchor),
                source.widthAnchor.constraint(lessThanOrEqualTo: readable.widthAnchor),
                source.heightAnchor.constraint(lessThanOrEqualTo: tableView.heightAnchor),
                source.widthAnchor.constraint(equalTo: source.heightAnchor, multiplier: CaptionFrame.aspectRatio),
                preferredWidth,
            ])
        }
    }
}
