import UIKit

/// The search field that stays visible above a list.
@MainActor
final class ListSearch: NSObject, UISearchResultsUpdating {
    let controller = UISearchController(searchResultsController: nil)
    private var onChange: () -> Void = {}

    /// What was typed, without surrounding spaces.
    var query: String {
        controller.searchBar.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    func install(on screen: UIViewController, placeholder: String, onChange: @escaping () -> Void) {
        self.onChange = onChange
        controller.searchBar.placeholder = placeholder
        controller.searchResultsUpdater = self
        controller.obscuresBackgroundDuringPresentation = false
        controller.hidesNavigationBarDuringPresentation = false
        screen.definesPresentationContext = true
        screen.navigationItem.searchController = controller
        screen.navigationItem.hidesSearchBarWhenScrolling = false
    }

    func updateSearchResults(for searchController: UISearchController) {
        onChange()
    }
}
