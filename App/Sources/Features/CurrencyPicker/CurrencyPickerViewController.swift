import SplitCore
import UIKit

/// Searchable list of supported currencies.
final class CurrencyPickerViewController: UITableViewController, UISearchResultsUpdating {
    private let all: [Currency]
    private var filtered: [Currency]
    private let selected: Currency
    private let onSelect: (Currency) -> Void

    init(selected: Currency, currencies: [Currency] = Currency.supported, onSelect: @escaping (Currency) -> Void) {
        let locale = Locale.current
        all = currencies.sorted { $0.localizedName(locale: locale) < $1.localizedName(locale: locale) }
        filtered = all
        self.selected = selected
        self.onSelect = onSelect
        super.init(style: .insetGrouped)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = L10n.tr("currency.title")
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        let search = UISearchController(searchResultsController: nil)
        search.searchResultsUpdater = self
        search.obscuresBackgroundDuringPresentation = false
        navigationItem.searchController = search
        navigationItem.hidesSearchBarWhenScrolling = false
        definesPresentationContext = true
    }

    func updateSearchResults(for searchController: UISearchController) {
        let query = searchController.searchBar.text?.trimmingCharacters(in: .whitespaces).lowercased() ?? ""
        filtered = query.isEmpty ? all : all.filter {
            $0.code.lowercased().contains(query) || $0.localizedName().lowercased().contains(query)
        }
        tableView.reloadData()
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { filtered.count }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        let currency = filtered[indexPath.row]
        var content = UIListContentConfiguration.valueCell()
        content.text = currency.localizedName()
        content.secondaryText = currency.code
        cell.contentConfiguration = content
        cell.accessoryType = currency == selected ? .checkmark : .none
        cell.accessibilityIdentifier = "currency.\(currency.code)"
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        Haptics.selection()
        onSelect(filtered[indexPath.row])
        // An active search controller is presented over this screen and would block the pop,
        // so dismiss it first and pop once it's gone.
        if let search = navigationItem.searchController, search.isActive {
            search.isActive = false
            search.dismiss(animated: false) { [weak self] in
                self?.navigationController?.popViewController(animated: true)
            }
        } else {
            navigationController?.popViewController(animated: true)
        }
    }
}
