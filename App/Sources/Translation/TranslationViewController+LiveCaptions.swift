import UIKit

extension TranslationViewController {
    func refreshLiveCaptions() {
        guard viewModel.isRunning else {
            viewModel.liveCaptions.end()
            return
        }
        viewModel.liveCaptions.show(.init(
            viewModel: viewModel, languages: languagePairTitle, theme: view.traitCollection[ThemePreset.self]
        ))
    }
}
