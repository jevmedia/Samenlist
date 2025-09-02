import UIKit

// MARK: - Fuzzy match helpers (NL)

private func normalizeNL(_ s: String) -> String {
    s.folding(options: .diacriticInsensitive, locale: .current)
     .lowercased()
     .trimmingCharacters(in: .whitespacesAndNewlines)
}
private func reduceDoubleVowels(_ s: String) -> String {
    var x = s
    x = x.replacingOccurrences(of: "aa", with: "a")
    x = x.replacingOccurrences(of: "ee", with: "e")
    x = x.replacingOccurrences(of: "oo", with: "o")
    x = x.replacingOccurrences(of: "uu", with: "u")
    return x
}
private func stemKeys(_ s: String) -> Set<String> {
    let base = normalizeNL(s)
    var keys: Set<String> = []
    func add(_ v: String) {
        guard !v.isEmpty else { return }
        keys.insert(v)
        keys.insert(reduceDoubleVowels(v))
    }
    add(base)
    let suffixes = ["tjes","jes","tje","je","eren","en","'s","s"]
    for suf in suffixes where base.hasSuffix(suf) {
        let cut = String(base.dropLast(suf.count))
        add(cut)
    }
    return keys
}
private func fuzzyMatchNL(_ a: String, _ b: String) -> Bool {
    let A = stemKeys(a), B = stemKeys(b)
    for sa in A { for sb in B {
        if sa == sb { return true }
        if sa.count >= 3 && sb.contains(sa) { return true }
        if sb.count >= 3 && sa.contains(sb) { return true }
    }}
    return false
}

// MARK: - Model

struct ShoppingItem: Codable, Hashable {
    var id: String
    var name: String
    var category: String?
    var store: String?
    var isDone: Bool
    var createdAt: Date
    var updatedAt: Date
}

struct CategoryOption: Hashable {
    let emoji: String
    let name: String
    let aliases: [String]
    func matches(_ q: String) -> Bool {
        let qn = normalizeNL(q)
        if qn.isEmpty { return true }
        if fuzzyMatchNL(qn, name) { return true }
        for a in aliases { if fuzzyMatchNL(qn, a) { return true } }
        return false
    }
}

// MARK: - Add/Edit VC

final class AddItemViewController: UITableViewController, UISearchResultsUpdating {

    private var editingItem: ShoppingItem? { didSet { selectedCategory = editingItem?.category } }
    var onSave: ((ShoppingItem) -> Void)?

    private let nameField = UITextField()
    private let storeField = UITextField()
    private var addButton: UIBarButtonItem!

    private var userPickedCategoryManually = false

    // Alle categorieën
    private static func makeCategories() -> [CategoryOption] {
        return [
            CategoryOption(emoji: "🥦", name: "Groente", aliases: ["broccoli","komkommer","paprika","wortel","ui","uien","knoflook","spinazie","courgette","sla"]),
            CategoryOption(emoji: "🍎", name: "Fruit", aliases: ["appel","appels","banaan","bananen","sinaasappel","peren","aardbei","aardbeien","blauwe bes","bessen","druif","druiven","mango","kiwi","citroen"]),
            CategoryOption(emoji: "🥛", name: "Zuivel", aliases: ["melk","yoghurt","boter","kwark","room","vla","slagroom","karnemelk","kefir","kaas"]),
            CategoryOption(emoji: "🧀", name: "Kaas", aliases: ["gouda","cheddar","brie","camembert","mozzarella","feta","parmesan","parmezaan","geitenkaas","gorgonzola","emmentaler"]),
            CategoryOption(emoji: "🍞", name: "Bakkerij", aliases: ["brood","broden","bol","bolletjes","baguette","stokbrood","croissant","pistolet","gebak","taart","koek","cracker","beschuit"]),
            CategoryOption(emoji: "🥩", name: "Vlees", aliases: ["rundergehakt","gehakt","kipfilet","biefstuk","karbonade","spek","worst","tartaar","schnitzel","kipdij","rosbief","ham"]),
            CategoryOption(emoji: "🐟", name: "Vis", aliases: ["zalm","tonijn","kabeljauw","garnalen","makreel","haring","tilapia","forel","mosselen","schelvis","schol"]),
            CategoryOption(emoji: "🥚", name: "Eieren", aliases: ["eieren","ei","vrije uitloop","bio eieren","dooier","eiwit","omelet","scharrelei","eierdoos","kippenei"]),
            CategoryOption(emoji: "🥬", name: "Salade", aliases: ["rucola","ijsbergsla","veldsla","mesclun","coleslaw","koolsla","caesar","dressing","krulsla","gemengde sla"]),
            CategoryOption(emoji: "🍝", name: "Pasta & Rijst", aliases: ["spaghetti","penne","fusilli","lasagnebladen","macaroni","rijst","basmati","risotto","noedels","couscous","mie"]),
            CategoryOption(emoji: "🫙", name: "Sauzen & Olie", aliases: ["olijfolie","zonnebloemolie","mayonaise","ketchup","mosterd","sojasaus","pesto","currysaus","chilisaus","azijn","dressing"]),
            CategoryOption(emoji: "🥤", name: "Dranken", aliases: ["water","cola","limonade","sap","frisdrank","energiedrank","spa rood","tonic","ijsthee","sportdrank"]),
            CategoryOption(emoji: "☕️", name: "Koffie & Thee", aliases: ["koffiebonen","filterkoffie","espressobonen","capsules","decaf","thee","theezakjes","losse thee","rooibos","groene thee","earl grey"]),
            CategoryOption(emoji: "🍫", name: "Snacks", aliases: ["chips","noot","noten","nootjes","koekje","koekjes","chocolade","popcorn","zoutjes","borrelhap","rijstwafel","rijstwafels","mueslireep","drop"]),
            CategoryOption(emoji: "❄️", name: "Diepvries", aliases: ["diepvriesgroente","diepvriesfruit","pizza","ijs","kroket","kroketten","bitterbal","bitterballen","patat","spinazie a la creme","erwtjes","loempia","loempia's"]),
            CategoryOption(emoji: "🧼", name: "Huishouden", aliases: ["afwasmiddel","wasmiddel","wasverzachter","wc papier","toiletpapier","keukenpapier","vuilniszak","vuilniszakken","schoonmaakdoekjes","allesreiniger","vaatwastabletten","spons"]),
            CategoryOption(emoji: "🪥", name: "Hygiëne", aliases: ["tandpasta","tandenborstel","shampoo","conditioner","deodorant","douchegel","scheermes","scheermesjes","scheerschuim","wattenschijfjes","zeep"]),
            CategoryOption(emoji: "🐶", name: "Huisdieren", aliases: ["hondenvoer","kattenvoer","kattenbakvulling","hondensnoep","kattensnoep","riem","poepzakjes","kattenmelk","speeltje","visvoer"]),
            CategoryOption(emoji: "👶", name: "Baby", aliases: ["luiers","billendoekjes","babyvoeding","fles","speen","sudocrem","luieremmer zakken","slabbetje","romper","pyjama"]),
            CategoryOption(emoji: "🥣", name: "Ontbijtgranen", aliases: ["havermout","muesli","cornflakes","cruesli","granola","branflakes","weetabix","ontbijtkoek","puffs","vlokken"]),
            CategoryOption(emoji: "🧁", name: "Bakbenodigdheden", aliases: ["bloem","suiker","basterdsuiker","bakpoeder","gist","vanille","cacao","maizena","chocoladechips","sprinkles"]),
            CategoryOption(emoji: "🌿", name: "Kruiden & Specerijen", aliases: ["peper","zout","paprikapoeder","kerrie","kaneel","oregano","basilicum","komijn","kurkuma","chilivlokken"]),
            CategoryOption(emoji: "🥫", name: "Conserven", aliases: ["tomatenblokjes","bonen","kidneybonen","kikkererwten","mais","tonijn blik","soep","appelmoes","olijven","rode kool","ananas blik"])
        ]
    }
    private let allCategories = AddItemViewController.makeCategories()

    private var selectedCategory: String? { didSet { updateAddButtonState() } }
    private var categoryQuery: String = ""

    // Suggesties
    private var autosuggestEnabled: Bool {
        UserDefaults.standard.object(forKey: "autosuggest") as? Bool ?? true
    }
    private var autosuggestLimit: Int {
        let v = UserDefaults.standard.object(forKey: "suggestionsLimit") as? Int ?? 10
        return max(1, v)
    }
    private var suggestionItems: [ProductSuggestion] = []

    // UI
    private let cardCorner: CGFloat = 14
    private let cardBorder = UIColor.separator.cgColor

    override func viewDidLoad() {
        super.viewDidLoad()

        tableView = UITableView(frame: .zero, style: .insetGrouped)
        tableView.backgroundColor = .systemGroupedBackground
        tableView.separatorStyle = .none
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "fieldCell")
        tableView.register(SearchBarCell.self, forCellReuseIdentifier: SearchBarCell.reuseID)
        tableView.register(CategoryTilesCell.self, forCellReuseIdentifier: CategoryTilesCell.reuseID)
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 88
        tableView.sectionHeaderTopPadding = 8

        configure(textField: nameField, placeholder: "Naam")
        configure(textField: storeField, placeholder: "Winkel")
        nameField.addTarget(self, action: #selector(textDidChange), for: .editingChanged)

        navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .cancel, target: self, action: #selector(cancel))
        addButton = UIBarButtonItem(title: editingItem == nil ? "Toevoegen" : "Bewaar", style: .done, target: self, action: #selector(save))
        navigationItem.rightBarButtonItem = addButton
        addButton.isEnabled = false
        title = editingItem == nil ? "Nieuw product" : "Bewerk product"

        let search = UISearchController(searchResultsController: nil)
        search.searchResultsUpdater = self
        search.obscuresBackgroundDuringPresentation = false
        navigationItem.searchController = search

        if let item = editingItem {
            nameField.text = item.name
            storeField.text = item.store
            selectedCategory = item.category
            updateAddButtonState()
        }

        reloadSuggestions()
    }

    func configureForEdit(item: ShoppingItem) { editingItem = item }

    private func configure(textField: UITextField, placeholder: String) {
        textField.placeholder = placeholder
        textField.borderStyle = .none
        textField.backgroundColor = .clear
        textField.font = .preferredFont(forTextStyle: .body)
        textField.adjustsFontForContentSizeCategory = true
        textField.clearButtonMode = .whileEditing
        let padL = UIView(frame: CGRect(x: 0, y: 0, width: 8, height: 1))
        let padR = UIView(frame: CGRect(x: 0, y: 0, width: 8, height: 1))
        textField.leftView = padL; textField.leftViewMode = .always
        textField.rightView = padR; textField.rightViewMode = .always
    }

    private func makeCardContainer() -> UIView {
        let v = UIView()
        v.translatesAutoresizingMaskIntoConstraints = false
        v.backgroundColor = .systemBackground
        v.layer.cornerRadius = cardCorner
        v.layer.cornerCurve = .continuous
        v.layer.borderWidth = 1
        v.layer.borderColor = cardBorder
        return v
    }

    private func isFormValid() -> Bool {
        let nameOK = !(nameField.text?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
        let catOK = (selectedCategory != nil)
        return nameOK && catOK
    }
    private func updateAddButtonState() { addButton?.isEnabled = isFormValid() }

    @objc private func textDidChange() {
        updateAddButtonState()

        let currentName = (nameField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if currentName.isEmpty {
            userPickedCategoryManually = false
            selectedCategory = nil
            if tableView.indexPathsForVisibleRows?.contains(tilesIndexPath) == true {
                tableView.reloadRows(at: [tilesIndexPath], with: .none)
            }
            reloadSuggestions()
            if autosuggestEnabled { tableView.reloadSections(IndexSet(integer: 1), with: .automatic) }
            return
        }

        autoPickCategory(from: currentName)
        reloadSuggestions(filter: currentName)
        if autosuggestEnabled { tableView.reloadSections(IndexSet(integer: 1), with: .automatic) }
    }

    // MARK: Suggesties

    private func reloadSuggestions(filter query: String = "") {
        guard autosuggestEnabled else {
            suggestionItems = []
            return
        }
        suggestionItems = SuggestionStore.shared.topSuggestions(limit: autosuggestLimit, query: query)
        let currentName = (nameField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !currentName.isEmpty {
            suggestionItems.removeAll { $0.name.lowercased() == currentName }
        }
    }

    // MARK: Tabel

    override func numberOfSections(in tableView: UITableView) -> Int { autosuggestEnabled ? 2 : 1 }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        if section == 0 { return "Details" }
        return autosuggestEnabled ? "Suggesties" : nil
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if section == 0 { return 4 }
        return autosuggestEnabled ? suggestionItems.count : 0
    }

    override func tableView(_ tableView: UITableView,
                            cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if indexPath.section == 0 {
            switch indexPath.row {
            case 0:
                let cell = tableView.dequeueReusableCell(withIdentifier: "fieldCell", for: indexPath)
                return buildFieldCell(cell, textField: nameField)

            case 1:
                let cell = tableView.dequeueReusableCell(withIdentifier: SearchBarCell.reuseID, for: indexPath) as! SearchBarCell
                cell.configure(text: categoryQuery) { [weak self] q in
                    self?.categoryQuery = q
                    if let tilesIndex = self?.tilesIndexPath {
                        self?.tableView.reloadRows(at: [tilesIndex], with: .none)
                    }
                }
                cell.selectionStyle = .none
                cell.backgroundColor = .clear
                return cell

            case 2:
                let cell = tableView.dequeueReusableCell(withIdentifier: CategoryTilesCell.reuseID, for: indexPath) as! CategoryTilesCell
                cell.applyCardStyle(corner: cardCorner, borderColor: cardBorder)

                var filtered = filteredCategories()
                filtered = bringSelectedFirstEnsuringVisible(filtered, selectedName: selectedCategory)

                cell.configure(options: filtered, selectedName: selectedCategory) { [weak self] opt in
                    guard let self else { return }
                    self.userPickedCategoryManually = true
                    self.selectedCategory = opt.name
                    // content live bijwerken
                    self.tableView.reloadRows(at: [self.tilesIndexPath], with: .none)
                    self.updateAddButtonState()
                }
                cell.selectionStyle = .none
                cell.backgroundColor = .clear
                return cell

            default:
                let cell = tableView.dequeueReusableCell(withIdentifier: "fieldCell", for: indexPath)
                return buildFieldCell(cell, textField: storeField)
            }
        } else {
            let cellID = "suggestCell"
            let cell = tableView.dequeueReusableCell(withIdentifier: cellID) ??
                       UITableViewCell(style: .subtitle, reuseIdentifier: cellID)
            cell.contentView.subviews.forEach { $0.removeFromSuperview() }
            cell.backgroundColor = .clear
            cell.selectionStyle = .default

            let s = suggestionItems[indexPath.row]
            cell.textLabel?.text = s.name
            cell.textLabel?.font = .preferredFont(forTextStyle: .body)
            if let cat = s.category, !cat.isEmpty {
                cell.detailTextLabel?.text = cat
                cell.detailTextLabel?.textColor = .secondaryLabel
            } else {
                cell.detailTextLabel?.text = nil
            }
            return cell
        }
    }

    private var tilesIndexPath: IndexPath { IndexPath(row: 2, section: 0) }

    private func filteredCategories() -> [CategoryOption] {
        let q = categoryQuery
        return allCategories.filter { $0.matches(q) }
    }

    /// Zorgt dat de huidige selectie zichtbaar is en als eerste staat.
    private func bringSelectedFirstEnsuringVisible(_ options: [CategoryOption], selectedName: String?) -> [CategoryOption] {
        guard let sel = selectedName, !sel.isEmpty else { return options }
        var arr = options
        if let idx = arr.firstIndex(where: { $0.name == sel }) {
            let chosen = arr.remove(at: idx)
            arr.insert(chosen, at: 0)
            return arr
        } else if let chosen = allCategories.first(where: { $0.name == sel }) {
            var injected = [chosen]
            for o in arr where o.name != sel { injected.append(o) }
            return injected
        } else {
            return arr
        }
    }

    private func buildFieldCell(_ cell: UITableViewCell, textField tf: UITextField) -> UITableViewCell {
        cell.contentView.subviews.forEach { $0.removeFromSuperview() }
        cell.backgroundColor = .clear
        cell.selectionStyle = .none

        let container = makeCardContainer()
        cell.contentView.addSubview(container)

        let guide = cell.contentView.layoutMarginsGuide
        NSLayoutConstraint.activate([
            container.topAnchor.constraint(equalTo: guide.topAnchor, constant: 4),
            container.bottomAnchor.constraint(equalTo: guide.bottomAnchor, constant: -4),
            container.leadingAnchor.constraint(equalTo: guide.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: guide.trailingAnchor),
            container.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        ])

        tf.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(tf)
        NSLayoutConstraint.activate([
            tf.topAnchor.constraint(equalTo: container.topAnchor, constant: 6),
            tf.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -6),
            tf.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 8),
            tf.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -8),
            tf.heightAnchor.constraint(greaterThanOrEqualToConstant: 38)
        ])

        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        if autosuggestEnabled && indexPath.section == 1 {
            let s = suggestionItems[indexPath.row]
            nameField.text = s.name
            if let cat = s.category, !cat.isEmpty {
                userPickedCategoryManually = true
                selectedCategory = cat
                tableView.reloadRows(at: [tilesIndexPath], with: .none)
            }
            updateAddButtonState()
            tableView.deselectRow(at: indexPath, animated: true)
            return
        }
    }

    @objc private func cancel() { dismiss(animated: true) }

    @objc private func save() {
        guard isFormValid() else { return }
        let base = editingItem
        let item = ShoppingItem(
            id: base?.id ?? UUID().uuidString,
            name: nameField.text ?? "",
            category: selectedCategory,
            store: (storeField.text?.isEmpty == true) ? nil : storeField.text,
            isDone: base?.isDone ?? false,
            createdAt: base?.createdAt ?? Date(),
            updatedAt: Date()
        )

        // leer van deze invoer (voor SuggestionStore)
        SuggestionStore.shared.recordUse(name: item.name, category: item.category)

        onSave?(item)
        dismiss(animated: true)
    }

    func updateSearchResults(for searchController: UISearchController) {
        let text = searchController.searchBar.text ?? ""
        reloadSuggestions(filter: text)
        if autosuggestEnabled { tableView.reloadSections(IndexSet(integer: 1), with: .automatic) }
    }

    // MARK: Auto-categorisatie

    private func bestCategory(for name: String) -> (best: CategoryOption?, score: Int, runnerUp: Int) {
        let raw = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.isEmpty { return (nil, 0, 0) }
        let tokens = raw.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }

        var best: CategoryOption?
        var bestScore = 0
        var secondScore = 0

        for opt in allCategories {
            var s = 0
            if fuzzyMatchNL(raw, opt.name) { s += 3 }
            for a in opt.aliases { if fuzzyMatchNL(raw, a) { s += 2 } }
            for t in tokens {
                if fuzzyMatchNL(t, opt.name) { s += 2 }
                for a in opt.aliases { if fuzzyMatchNL(t, a) { s += 1 } }
            }
            if s > bestScore {
                secondScore = bestScore
                bestScore = s
                best = opt
            } else if s > secondScore {
                secondScore = s
            }
        }
        return (best, bestScore, secondScore)
    }

    private func autoPickCategory(from name: String) {
        guard !userPickedCategoryManually else { return }

        if let mapped = SuggestionStore.shared.categoryForName(name) {
            if selectedCategory != mapped {
                selectedCategory = mapped
                if tableView.indexPathsForVisibleRows?.contains(tilesIndexPath) == true {
                    tableView.reloadRows(at: [tilesIndexPath], with: .none)
                }
                updateAddButtonState()
            }
            return
        }

        let result = bestCategory(for: name)
        guard let best = result.best else { return }
        let isConfident = result.score >= 3 && (result.score - result.runnerUp) >= 2
        if isConfident {
            if selectedCategory != best.name {
                selectedCategory = best.name
                if tableView.indexPathsForVisibleRows?.contains(tilesIndexPath) == true {
                    tableView.reloadRows(at: [tilesIndexPath], with: .none)
                }
                updateAddButtonState()
            }
        }
    }
}

// MARK: - SearchBarCell

final class SearchBarCell: UITableViewCell, UITextFieldDelegate {
    static let reuseID = "SearchBarCell"

    private let field: UISearchTextField = {
        let f = UISearchTextField(frame: .zero)
        f.translatesAutoresizingMaskIntoConstraints = false
        f.placeholder = "Zoek categorie"
        f.backgroundColor = .systemBackground
        f.layer.cornerRadius = 12
        f.layer.cornerCurve = .continuous
        f.layer.borderWidth = 1
        f.layer.borderColor = UIColor.separator.cgColor
        f.font = .preferredFont(forTextStyle: .body)
        return f
    }()

    private var onChange: ((String) -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        selectionStyle = .none

        contentView.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16)

        contentView.addSubview(field)
        let g = contentView.layoutMarginsGuide
        NSLayoutConstraint.activate([
            field.topAnchor.constraint(equalTo: g.topAnchor),
            field.bottomAnchor.constraint(equalTo: g.bottomAnchor),
            field.leadingAnchor.constraint(equalTo: g.leadingAnchor),
            field.trailingAnchor.constraint(equalTo: g.trailingAnchor),
            field.heightAnchor.constraint(equalToConstant: 50)
        ])

        field.addTarget(self, action: #selector(editingChanged), for: .editingChanged)
        field.delegate = self
    }

    required init?(coder: NSCoder) { fatalError() }

    func configure(text: String, onChange: @escaping (String) -> Void) {
        self.onChange = onChange
        field.text = text
    }

    @objc private func editingChanged() { onChange?(field.text ?? "") }
    func textFieldShouldReturn(_ textField: UITextField) -> Bool { textField.resignFirstResponder(); return true }
}

// MARK: - CategoryTile (tappable, selected = blauwe rand)

final class CategoryTile: UIControl {

    fileprivate private(set) var option: CategoryOption?

    private let iconLabel: UILabel = {
        let l = UILabel()
        l.font = UIFont.systemFont(ofSize: 28, weight: .regular)
        l.isUserInteractionEnabled = false
        return l
    }()
    private let titleLabel: UILabel = {
        let l = UILabel()
        l.font = UIFont.preferredFont(forTextStyle: .subheadline)
        l.adjustsFontForContentSizeCategory = true
        l.textAlignment = .center
        l.numberOfLines = 1
        l.isUserInteractionEnabled = false
        return l
    }()
    private let stack: UIStackView = {
        let sv = UIStackView(); sv.axis = .vertical; sv.alignment = .center; sv.spacing = 6; sv.translatesAutoresizingMaskIntoConstraints = false; sv.isUserInteractionEnabled = false; return sv
    }()

    override var isSelected: Bool { didSet { updateAppearance(animated: true) } }

    private let baseBorderWidth: CGFloat = 1
    private let selectedBorderWidth: CGFloat = 2
    private let selectedTint = UIColor.systemBlue

    override init(frame: CGRect) {
        super.init(frame: frame)
        isAccessibilityElement = true
        accessibilityTraits = [.button]

        layer.cornerRadius = 14
        layer.cornerCurve = .continuous
        layer.borderWidth = baseBorderWidth
        layer.borderColor = UIColor.separator.cgColor
        backgroundColor = .secondarySystemGroupedBackground

        stack.addArrangedSubview(iconLabel)
        stack.addArrangedSubview(titleLabel)
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -8),
            heightAnchor.constraint(greaterThanOrEqualToConstant: 72)
        ])

        // lichte highlight op touch
        addTarget(self, action: #selector(touchDown), for: [.touchDown, .touchDragEnter])
        addTarget(self, action: #selector(touchUp),   for: [.touchUpInside, .touchCancel, .touchDragExit])
    }

    required init?(coder: NSCoder) { fatalError() }

    @objc private func touchDown() { UIView.animate(withDuration: 0.06) { self.alpha = 0.6 } }
    @objc private func touchUp()   { UIView.animate(withDuration: 0.08) { self.alpha = 1.0 } }

    func set(option: CategoryOption, selected: Bool) {
        self.option = option
        iconLabel.text = option.emoji
        titleLabel.text = option.name
        isSelected = selected
        updateAppearance(animated: false)
        accessibilityLabel = option.name
    }

    func clear() {
        option = nil
        iconLabel.text = nil
        titleLabel.text = nil
        isSelected = false
        updateAppearance(animated: false)
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        var hit = bounds
        let w = bounds.width, h = bounds.height
        let extraW = max(0, 44 - w) / 2
        let extraH = max(0, 44 - h) / 2
        hit = hit.insetBy(dx: -extraW, dy: -extraH)
        return hit.contains(point)
    }

    private func updateAppearance(animated: Bool) {
        let changes = {
            if self.isSelected {
                self.backgroundColor = .systemBackground
                self.layer.borderColor = self.selectedTint.cgColor
                self.layer.borderWidth = self.selectedBorderWidth
                self.titleLabel.textColor = self.selectedTint
                self.iconLabel.textColor = self.selectedTint
            } else {
                self.backgroundColor = .secondarySystemGroupedBackground
                self.layer.borderColor = UIColor.separator.cgColor
                self.layer.borderWidth = self.baseBorderWidth
                self.titleLabel.textColor = .label
                self.iconLabel.textColor = .label
            }
        }
        if animated { UIView.animate(withDuration: 0.15, animations: changes) } else { changes() }
    }
}

// MARK: - CategoryTilesCell (met promotie-animatie)

final class CategoryTilesCell: UITableViewCell {
    static let reuseID = "CategoryTilesCell"

    private let card = UIView()
    private var options: [CategoryOption] = []
    private var selectedName: String?
    private var didSelect: ((CategoryOption) -> Void)?

    private let b1 = CategoryTile(); private let b2 = CategoryTile()
    private let b3 = CategoryTile(); private let b4 = CategoryTile()
    private lazy var tiles: [CategoryTile] = [b1, b2, b3, b4]

    private let row1: UIStackView = {
        let sv = UIStackView(); sv.axis = .horizontal; sv.distribution = .fillEqually; sv.alignment = .fill; sv.spacing = 12; sv.translatesAutoresizingMaskIntoConstraints = false; return sv
    }()
    private let row2: UIStackView = {
        let sv = UIStackView(); sv.axis = .horizontal; sv.distribution = .fillEqually; sv.alignment = .fill; sv.spacing = 12; sv.translatesAutoresizingMaskIntoConstraints = false; return sv
    }()
    private let gridStack: UIStackView = {
        let sv = UIStackView(); sv.axis = .vertical; sv.alignment = .fill; sv.spacing = 12; sv.translatesAutoresizingMaskIntoConstraints = false; return sv
    }()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear; contentView.backgroundColor = .clear; selectionStyle = .none
        contentView.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16)

        // Card
        card.translatesAutoresizingMaskIntoConstraints = false
        card.backgroundColor = .systemBackground
        card.layer.cornerRadius = 14
        card.layer.cornerCurve = .continuous
        card.layer.borderWidth = 1
        card.layer.borderColor = UIColor.separator.cgColor
        contentView.addSubview(card)

        let g = contentView.layoutMarginsGuide
        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: g.topAnchor),
            card.bottomAnchor.constraint(equalTo: g.bottomAnchor),
            card.leadingAnchor.constraint(equalTo: g.leadingAnchor),
            card.trailingAnchor.constraint(equalTo: g.trailingAnchor)
        ])

        // Grid 2x2
        [b1, b2, b3, b4].forEach { t in
            t.translatesAutoresizingMaskIntoConstraints = false
            t.heightAnchor.constraint(equalToConstant: 72).isActive = true
            t.addTarget(self, action: #selector(tileTapped(_:)), for: .touchUpInside)
        }
        row1.addArrangedSubview(b1); row1.addArrangedSubview(b2)
        row2.addArrangedSubview(b3); row2.addArrangedSubview(b4)
        gridStack.addArrangedSubview(row1); gridStack.addArrangedSubview(row2)
        card.addSubview(gridStack)

        NSLayoutConstraint.activate([
            gridStack.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            gridStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
            gridStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            gridStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12),

            // gelijke hoogtes
            b1.heightAnchor.constraint(equalTo: b2.heightAnchor),
            b1.heightAnchor.constraint(equalTo: b3.heightAnchor),
            b1.heightAnchor.constraint(equalTo: b4.heightAnchor)
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    func applyCardStyle(corner: CGFloat, borderColor: CGColor) {
        card.layer.cornerRadius = corner
        card.layer.borderColor = borderColor
    }

    func configure(options: [CategoryOption],
                   selectedName: String?,
                   didSelect: @escaping (CategoryOption) -> Void) {
        self.options = Array(options.prefix(4))
        self.selectedName = selectedName
        self.didSelect = didSelect
        updateTilesFromOptions()
    }

    private func updateTilesFromOptions() {
        for i in 0..<tiles.count {
            if i < options.count {
                let opt = options[i]
                tiles[i].isHidden = false
                tiles[i].set(option: opt, selected: opt.name == selectedName)
            } else {
                tiles[i].isHidden = true
                tiles[i].clear()
            }
        }
    }

    @objc private func tileTapped(_ sender: CategoryTile) {
        guard let opt = sender.option,
              let fromIndex = options.firstIndex(where: { $0.name == opt.name }) else { return }

        selectedName = opt.name
        didSelect?(opt)

        // al bovenaan -> alleen visuals
        if fromIndex == 0 {
            updateTilesFromOptions()
            return
        }

        animatePromotion(fromIndex: fromIndex)
    }

    /// Soepele animatie: verplaats snapshot van getapte tile naar de eerste plek
    private func animatePromotion(fromIndex: Int) {
        let fromTile = tiles[fromIndex]
        let toTile   = tiles[0]

        guard let snap = fromTile.snapshotView(afterScreenUpdates: false) else {
            let moved = options.remove(at: fromIndex)
            options.insert(moved, at: 0)
            updateTilesFromOptions()
            return
        }

        let start = fromTile.convert(fromTile.bounds, to: contentView)
        let end   = toTile.convert(toTile.bounds, to: contentView)

        snap.frame = start
        snap.layer.cornerRadius = fromTile.layer.cornerRadius
        snap.layer.masksToBounds = true
        contentView.addSubview(snap)

        fromTile.alpha = 0
        toTile.alpha   = 0

        let moved = options.remove(at: fromIndex)
        options.insert(moved, at: 0)
        updateTilesFromOptions()

        UIView.animate(
            withDuration: 0.35,
            delay: 0,
            usingSpringWithDamping: 0.85,
            initialSpringVelocity: 0.3,
            options: [.curveEaseInOut],
            animations: {
                snap.frame = end
            },
            completion: { _ in
                snap.removeFromSuperview()
                UIView.animate(withDuration: 0.12) {
                    fromTile.alpha = 1
                    toTile.alpha   = 1
                }
            }
        )
    }
}
