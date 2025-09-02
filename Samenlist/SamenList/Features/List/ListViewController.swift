import UIKit
import SwiftUI

private final class ListDataSource: UITableViewDiffableDataSource<String, String> {
    var sectionTitles: [String] = []
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        guard section < sectionTitles.count else { return nil }
        let t = sectionTitles[section]
        return t.isEmpty ? nil : t
    }
}

final class ListViewController: UITableViewController {

    // Data
    private var items: [ShoppingItem] = []
    private var itemByID: [String: ShoppingItem] = [:]
    private var sections: [(title: String, items: [ShoppingItem])] = []

    // Header
    private let searchField = UISearchTextField()
    private let sortControl = UISegmentedControl(items: ["Slim", "Categorie", "Winkel", "A–Z"])
    private var searchQuery: String = ""

    // Diffable
    private var dataSource: ListDataSource!

    // Settings
    private var currentSortMode: SortMode {
        let raw = UserDefaults.standard.string(forKey: "sortMode") ?? SortMode.smart.rawValue
        return SortMode(rawValue: raw) ?? .smart
    }
    private var currentGroupByStore: Bool {
        UserDefaults.standard.bool(forKey: "groupByStore")
    }

    // MARK: Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "SamenList"

        tableView = UITableView(frame: .zero, style: .insetGrouped)
        tableView.register(ItemCell.self, forCellReuseIdentifier: ItemCell.reuseID)
        tableView.rowHeight = 68
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 20, bottom: 0, right: 16)

        // Left: settings
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "Instellingen",
            style: .plain,
            target: self,
            action: #selector(openSettings)
        )

        // Right: share + add
        let share = UIBarButtonItem(
            image: UIImage(systemName: "person.2.badge.plus"),
            style: .plain,
            target: self,
            action: #selector(inviteTapped)
        )
        let add = UIBarButtonItem(barButtonSystemItem: .add, target: self, action: #selector(addTapped))
        navigationItem.rightBarButtonItems = [add, share]

        setupHeader()
        setupDataSource()

        // Bind to CloudKit updates
        CloudKitManager.shared.onItemsChanged = { [weak self] cloudItems in
            guard let self = self else { return }
            self.items = cloudItems
            self.rebuildSections()
            self.applySnapshot(animated: true)
        }

        // Optional: if you prefer starting here as well. Safe due to guard in manager.
        CloudKitManager.shared.start { _ in }

        // First build (empty until CK fetch completes)
        rebuildSections()
        applySnapshot(animated: false)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        syncSortControlSelection()
        rebuildSections()
        applySnapshot(animated: true)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if let header = tableView.tableHeaderView { sizeTableHeaderToFit(header) }
    }

    // MARK: Header

    private func setupHeader() {
        searchField.placeholder = "Zoek"
        searchField.clearButtonMode = .whileEditing
        searchField.addTarget(self, action: #selector(searchChanged), for: .editingChanged)
        searchField.heightAnchor.constraint(equalToConstant: 36).isActive = true

        sortControl.selectedSegmentIndex = index(for: currentSortMode)
        sortControl.addTarget(self, action: #selector(sortChanged), for: .valueChanged)
        sortControl.heightAnchor.constraint(equalToConstant: 32).isActive = true

        let stack = UIStackView(arrangedSubviews: [searchField, sortControl])
        stack.axis = .vertical
        stack.alignment = .fill
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false

        let container = UIView()
        container.addSubview(stack)
        let inset: CGFloat = 12
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: container.topAnchor, constant: inset),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: inset),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -inset),
            stack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -inset)
        ])

        tableView.tableHeaderView = container
        sizeTableHeaderToFit(container)
    }

    private func sizeTableHeaderToFit(_ header: UIView) {
        header.setNeedsLayout()
        header.layoutIfNeeded()
        let height = header.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize).height
        if abs(header.frame.height - height) > 0.5 {
            var frame = header.frame
            frame.size.height = height
            header.frame = frame
            tableView.tableHeaderView = header
        }
    }

    private func syncSortControlSelection() {
        sortControl.selectedSegmentIndex = index(for: currentSortMode)
    }

    private func index(for mode: SortMode) -> Int {
        switch mode {
        case .smart: return 0
        case .category: return 1
        case .store: return 2
        case .alphabetical: return 3
        }
    }
    private func mode(for index: Int) -> SortMode {
        switch index {
        case 1: return .category
        case 2: return .store
        case 3: return .alphabetical
        default: return .smart
        }
    }

    // MARK: DataSource

    private func setupDataSource() {
        dataSource = ListDataSource(tableView: tableView) { [weak self] tableView, indexPath, itemID in
            guard
                let self = self,
                let item = self.itemByID[itemID]
            else { return UITableViewCell() }

            let cell = tableView.dequeueReusableCell(withIdentifier: ItemCell.reuseID, for: indexPath) as! ItemCell
            cell.configure(with: item)
            cell.onEdit = { [weak self] in self?.presentEditor(forID: item.id) }
            cell.onDone = { [weak self] in self?.completeItem(withID: item.id) }
            return cell
        }
        tableView.dataSource = dataSource
    }

    private func applySnapshot(animated: Bool) {
        itemByID = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
        var snapshot = NSDiffableDataSourceSnapshot<String, String>()
        let titles = sections.map { $0.title }
        snapshot.appendSections(titles)
        for s in sections {
            snapshot.appendItems(s.items.map { $0.id }, toSection: s.title)
        }
        dataSource.sectionTitles = currentGroupByStore ? titles : []
        dataSource.apply(snapshot, animatingDifferences: animated)
    }

    // MARK: Actions

    @objc private func openSettings() {
        let vc = UIHostingController(rootView: SettingsView())
        navigationController?.pushViewController(vc, animated: true)
    }

    @objc private func inviteTapped() {
        CloudKitManager.shared.presentShare(from: self)
    }

    @objc private func addTapped() {
        let add = AddItemViewController()
        add.onSave = { newItem in
            // Save via CloudKit; onItemsChanged will refresh the table for all members
            CloudKitManager.shared.addItem(newItem) { _ in
                let enabled = UserDefaults.standard.bool(forKey: "notificationsEnabled")
                let onAdd   = UserDefaults.standard.bool(forKey: "notifyOnAdd")
                if enabled && onAdd {
                    NotificationManager.scheduleItemAdded(name: newItem.name,
                                                          category: newItem.category,
                                                          store: newItem.store)
                }
            }
        }
        let nav = UINavigationController(rootViewController: add)
        present(nav, animated: true)
    }

    @objc private func sortChanged() {
        let newMode = mode(for: sortControl.selectedSegmentIndex)
        UserDefaults.standard.set(newMode.rawValue, forKey: "sortMode")
        SettingsSync.shared.set(newMode.rawValue, forKey: "sortMode")
        rebuildSections()
        applySnapshot(animated: true)
    }

    @objc private func searchChanged() {
        searchQuery = searchField.text ?? ""
        rebuildSections()
        applySnapshot(animated: true)
    }

    // MARK: Selection

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        if let id = dataSource.itemIdentifier(for: indexPath) {
            presentEditor(forID: id)
        }
        tableView.deselectRow(at: indexPath, animated: true)
    }

    // MARK: Edit / Done

    private func presentEditor(forID id: String) {
        guard let current = items.first(where: { $0.id == id }) else { return }
        let edit = AddItemViewController()
        edit.configureForEdit(item: current)
        edit.onSave = { [weak self] updated in
            guard let self = self else { return }
            if let idx = self.items.firstIndex(where: { $0.id == updated.id }) {
                self.items[idx] = updated
            }
            self.rebuildSections()
            self.applySnapshot(animated: true)
            CloudKitManager.shared.updateItem(updated) { _ in }
        }
        let nav = UINavigationController(rootViewController: edit)
        present(nav, animated: true)
    }

    private func completeItem(withID id: String) {
        CloudKitManager.shared.deleteItem(id: id) { [weak self] _ in
            guard let self = self else { return }
            let enabled = UserDefaults.standard.bool(forKey: "notificationsEnabled")
            let onCheck = UserDefaults.standard.bool(forKey: "notifyOnCheck")
            if enabled && onCheck, let item = self.itemByID[id] {
                NotificationManager.scheduleItemChecked(name: item.name,
                                                        category: item.category,
                                                        store: item.store)
            }
        }
    }

    // MARK: Filter, sort, group

    private func rebuildSections() {
        // Filter
        let filtered: [ShoppingItem]
        if searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            filtered = items
        } else {
            let q = searchQuery.lowercased()
            filtered = items.filter { item in
                let inName  = item.name.lowercased().contains(q)
                let inCat   = item.category?.lowercased().contains(q) == true
                let inStore = item.store?.lowercased().contains(q) == true
                return inName || inCat || inStore
            }
        }

        // Sort
        var sorted = filtered
        func cmpNilLast<T: Comparable>(_ a: T?, _ b: T?) -> Bool {
            switch (a, b) {
            case let (l?, r?): return l < r
            case (_?, nil):    return true
            case (nil, _?):    return false
            default:           return true
            }
        }
        switch currentSortMode {
        case .alphabetical:
            sorted.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        case .category:
            sorted.sort {
                if $0.category != $1.category { return cmpNilLast($0.category, $1.category) }
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
        case .store:
            sorted.sort {
                let aStore = ($0.store?.isEmpty == false) ? $0.store : nil
                let bStore = ($1.store?.isEmpty == false) ? $1.store : nil
                if aStore != bStore { return cmpNilLast(aStore, bStore) }
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
        case .smart:
            sorted.sort {
                if $0.category != $1.category { return cmpNilLast($0.category, $1.category) }
                let aStore = ($0.store?.isEmpty == false) ? $0.store : nil
                let bStore = ($1.store?.isEmpty == false) ? $1.store : nil
                if aStore != bStore { return cmpNilLast(aStore, bStore) }
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
        }

        // Group per store
        if currentGroupByStore {
            let groups = Dictionary(grouping: sorted) { (item: ShoppingItem) -> String in
                let s = item.store?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                return s.isEmpty ? "Overig" : s
            }
            let titles = groups.keys.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
            sections = titles.map { t in (t, groups[t] ?? []) }
        } else {
            sections = [("", sorted)]
        }
    }
}
