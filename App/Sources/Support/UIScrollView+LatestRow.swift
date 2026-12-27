import UIKit

extension UIScrollView {
    /// Close enough to the end that the reader wants to follow along again.
    var isNearBottom: Bool {
        contentSize.height - contentOffset.y - bounds.height + adjustedContentInset.bottom < 40
    }
}

extension UITableView {
    /// Shows the end of the last row in a table with one section.
    func scrollToLatestRow(animated: Bool) {
        // Before its first snapshot the table has no section, and asking for its rows throws.
        guard numberOfSections > 0 else { return }
        let rows = numberOfRows(inSection: 0)
        guard rows > 0 else { return }
        scrollToRow(at: IndexPath(row: rows - 1, section: 0), at: .bottom, animated: animated)
    }
}
