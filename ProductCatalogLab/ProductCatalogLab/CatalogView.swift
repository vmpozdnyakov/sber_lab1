import UIKit
import Combine

final class CatalogViewController: UIViewController {
    private enum Section: Int, CaseIterable {
        case products
        case users
    }

    private let viewModel: AppViewModel
    private var cancellables = Set<AnyCancellable>()
    private var isSearchPresented = false

    private lazy var collectionView = UICollectionView(frame: .zero, collectionViewLayout: makeLayout())
    private let loadingView = LoadingStateView()
    private let errorView = ErrorStateView()
    private let searchController = UISearchController(searchResultsController: nil)

    init(viewModel: AppViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Каталог"
        view.backgroundColor = .systemGroupedBackground
        configureNavigation()
        configureCollectionView()
        configureStateViews()
        bindViewModel()

        if viewModel.loadingState == .idle {
            Task { await viewModel.loadCatalog() }
        }
    }

    private func configureNavigation() {
        navigationController?.navigationBar.prefersLargeTitles = true
        searchController.searchResultsUpdater = self
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.searchBar.placeholder = "Поиск по товарам и категориям"
        searchController.searchBar.autocapitalizationType = .none
        searchController.searchBar.autocorrectionType = .no
        definesPresentationContext = true
    }

    private func configureCollectionView() {
        collectionView.backgroundColor = .systemGroupedBackground
        collectionView.dataSource = self
        collectionView.alwaysBounceVertical = true
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.register(ProductCell.self, forCellWithReuseIdentifier: ProductCell.reuseIdentifier)
        collectionView.register(UserCell.self, forCellWithReuseIdentifier: UserCell.reuseIdentifier)
        collectionView.register(
            CatalogHeaderView.self,
            forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader,
            withReuseIdentifier: CatalogHeaderView.reuseIdentifier
        )

        let refreshControl = UIRefreshControl()
        refreshControl.addTarget(self, action: #selector(refresh), for: .valueChanged)
        collectionView.refreshControl = refreshControl
        view.addSubview(collectionView)
        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: view.topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func configureStateViews() {
        loadingView.onProfile = { [weak self] in self?.viewModel.openProfile() }
        errorView.onRetry = { [weak self] in
            Task { await self?.viewModel.loadCatalog() }
        }
        errorView.onProfile = { [weak self] in self?.viewModel.openProfile() }

        for stateView in [loadingView, errorView] {
            stateView.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(stateView)
            NSLayoutConstraint.activate([
                stateView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
                stateView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                stateView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
                stateView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
            ])
        }
    }

    private func bindViewModel() {
        viewModel.$loadingState
            .sink { [weak self] state in
                self?.render(state)
            }
            .store(in: &cancellables)

        viewModel.$products
            .combineLatest(viewModel.$users)
            .sink { [weak self] _, _ in
                self?.collectionView.reloadData()
            }
            .store(in: &cancellables)
    }

    private func render(_ state: LoadingState) {
        collectionView.refreshControl?.endRefreshing()

        switch state {
        case .idle, .loading:
            collectionView.isHidden = true
            loadingView.isHidden = false
            errorView.isHidden = true
            loadingView.startAnimating()
            setLoadedNavigationItems(visible: false)
        case .failed(let message):
            collectionView.isHidden = true
            loadingView.isHidden = true
            errorView.isHidden = false
            loadingView.stopAnimating()
            errorView.message = message
            setLoadedNavigationItems(visible: false)
        case .loaded:
            collectionView.isHidden = false
            loadingView.isHidden = true
            errorView.isHidden = true
            loadingView.stopAnimating()
            collectionView.reloadData()
            setLoadedNavigationItems(visible: true)
        }
    }

    private func setLoadedNavigationItems(visible: Bool) {
        guard visible else {
            navigationItem.leftBarButtonItem = nil
            navigationItem.rightBarButtonItem = nil
            navigationItem.searchController = nil
            isSearchPresented = false
            return
        }

        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "Профиль",
            image: UIImage(systemName: "person.crop.circle"),
            target: self,
            action: #selector(openProfile)
        )
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: isSearchPresented ? "Закрыть" : "Поиск",
            image: UIImage(systemName: "magnifyingglass"),
            target: self,
            action: #selector(toggleSearch)
        )
    }

    @objc private func openProfile() {
        viewModel.openProfile()
    }

    @objc private func toggleSearch() {
        isSearchPresented.toggle()
        if isSearchPresented {
            navigationItem.searchController = searchController
            navigationItem.hidesSearchBarWhenScrolling = false
            DispatchQueue.main.async { [weak self] in
                self?.searchController.isActive = true
                self?.searchController.searchBar.becomeFirstResponder()
            }
        } else {
            searchController.isActive = false
            searchController.searchBar.text = ""
            viewModel.searchText = ""
            navigationItem.searchController = nil
            collectionView.reloadSections(IndexSet(integer: Section.products.rawValue))
        }
        setLoadedNavigationItems(visible: true)
    }

    @objc private func refresh() {
        Task { await viewModel.loadCatalog() }
    }

    private func makeLayout() -> UICollectionViewLayout {
        UICollectionViewCompositionalLayout { sectionIndex, _ in
            guard let section = Section(rawValue: sectionIndex) else { return nil }

            let header = NSCollectionLayoutBoundarySupplementaryItem(
                layoutSize: NSCollectionLayoutSize(
                    widthDimension: .fractionalWidth(1),
                    heightDimension: .estimated(62)
                ),
                elementKind: UICollectionView.elementKindSectionHeader,
                alignment: .top
            )

            switch section {
            case .products:
                let item = NSCollectionLayoutItem(
                    layoutSize: NSCollectionLayoutSize(
                        widthDimension: .absolute(210),
                        heightDimension: .absolute(270)
                    )
                )
                let group = NSCollectionLayoutGroup.horizontal(
                    layoutSize: NSCollectionLayoutSize(
                        widthDimension: .absolute(210),
                        heightDimension: .absolute(270)
                    ),
                    subitems: [item]
                )
                let layoutSection = NSCollectionLayoutSection(group: group)
                layoutSection.orthogonalScrollingBehavior = .groupPaging
                layoutSection.interGroupSpacing = 14
                layoutSection.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 16, bottom: 22, trailing: 16)
                layoutSection.boundarySupplementaryItems = [header]
                return layoutSection

            case .users:
                let item = NSCollectionLayoutItem(
                    layoutSize: NSCollectionLayoutSize(
                        widthDimension: .fractionalWidth(1),
                        heightDimension: .estimated(92)
                    )
                )
                let group = NSCollectionLayoutGroup.vertical(
                    layoutSize: NSCollectionLayoutSize(
                        widthDimension: .fractionalWidth(1),
                        heightDimension: .estimated(92)
                    ),
                    subitems: [item]
                )
                let layoutSection = NSCollectionLayoutSection(group: group)
                layoutSection.interGroupSpacing = 12
                layoutSection.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 16, bottom: 24, trailing: 16)
                layoutSection.boundarySupplementaryItems = [header]
                return layoutSection
            }
        }
    }
}

extension CatalogViewController: UICollectionViewDataSource {
    func numberOfSections(in collectionView: UICollectionView) -> Int {
        Section.allCases.count
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        switch Section(rawValue: section) {
        case .products:
            return viewModel.filteredProducts.count
        case .users:
            return viewModel.sortedUsers.count
        case nil:
            return 0
        }
    }

    func collectionView(
        _ collectionView: UICollectionView,
        cellForItemAt indexPath: IndexPath
    ) -> UICollectionViewCell {
        switch Section(rawValue: indexPath.section) {
        case .products:
            let cell = collectionView.dequeueReusableCell(
                withReuseIdentifier: ProductCell.reuseIdentifier,
                for: indexPath
            ) as! ProductCell
            cell.configure(with: viewModel.filteredProducts[indexPath.item])
            return cell
        case .users:
            let cell = collectionView.dequeueReusableCell(
                withReuseIdentifier: UserCell.reuseIdentifier,
                for: indexPath
            ) as! UserCell
            cell.configure(with: viewModel.sortedUsers[indexPath.item])
            return cell
        case nil:
            return UICollectionViewCell()
        }
    }

    func collectionView(
        _ collectionView: UICollectionView,
        viewForSupplementaryElementOfKind kind: String,
        at indexPath: IndexPath
    ) -> UICollectionReusableView {
        let header = collectionView.dequeueReusableSupplementaryView(
            ofKind: kind,
            withReuseIdentifier: CatalogHeaderView.reuseIdentifier,
            for: indexPath
        ) as! CatalogHeaderView

        switch Section(rawValue: indexPath.section) {
        case .products:
            header.configure(
                title: "Товары",
                subtitle: "Горизонтальная секция · листайте ↔",
                color: .systemOrange,
                sortTitle: nil,
                onSort: nil
            )
        case .users:
            header.configure(
                title: "Пользователи",
                subtitle: "Вертикальная секция",
                color: .systemGreen,
                sortTitle: viewModel.sortAscending ? "А–Я ↑" : "Я–А ↓",
                onSort: { [weak self] in
                    self?.viewModel.toggleSort()
                    self?.collectionView.reloadSections(IndexSet(integer: Section.users.rawValue))
                }
            )
        case nil:
            break
        }
        return header
    }
}

extension CatalogViewController: UISearchResultsUpdating {
    func updateSearchResults(for searchController: UISearchController) {
        viewModel.searchText = searchController.searchBar.text ?? ""
        collectionView.reloadSections(IndexSet(integer: Section.products.rawValue))
    }
}

private final class CatalogHeaderView: UICollectionReusableView {
    static let reuseIdentifier = "CatalogHeaderView"

    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let sortButton = UIButton(type: .system)
    private var onSort: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)

        titleLabel.font = .preferredFont(forTextStyle: .title2).bold()
        subtitleLabel.font = .preferredFont(forTextStyle: .caption1)
        subtitleLabel.textColor = .secondaryLabel

        let labels = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        labels.axis = .vertical
        labels.spacing = 2

        var configuration = UIButton.Configuration.bordered()
        configuration.cornerStyle = .medium
        sortButton.configuration = configuration
        sortButton.addTarget(self, action: #selector(sortTapped), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [labels, UIView(), sortButton])
        stack.axis = .horizontal
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func configure(
        title: String,
        subtitle: String,
        color: UIColor,
        sortTitle: String?,
        onSort: (() -> Void)?
    ) {
        titleLabel.text = title
        titleLabel.textColor = color
        subtitleLabel.text = subtitle
        sortButton.setTitle(sortTitle, for: .normal)
        sortButton.tintColor = color
        sortButton.isHidden = sortTitle == nil
        self.onSort = onSort
    }

    @objc private func sortTapped() {
        onSort?()
    }
}

private final class ProductCell: UICollectionViewCell {
    static let reuseIdentifier = "ProductCell"

    private let imageView = UIImageView()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private let titleLabel = UILabel()
    private let categoryLabel = UILabel()
    private let priceLabel = UILabel()
    private var imageTask: Task<Void, Never>?

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = UIColor.systemOrange.withAlphaComponent(0.12)
        contentView.layer.cornerRadius = 20
        contentView.layer.borderWidth = 1
        contentView.layer.borderColor = UIColor.systemOrange.withAlphaComponent(0.35).cgColor

        imageView.contentMode = .scaleAspectFit
        imageView.backgroundColor = UIColor.white.withAlphaComponent(0.72)
        imageView.layer.cornerRadius = 14
        imageView.clipsToBounds = true
        imageView.translatesAutoresizingMaskIntoConstraints = false

        spinner.translatesAutoresizingMaskIntoConstraints = false
        imageView.addSubview(spinner)
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: imageView.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: imageView.centerYAnchor)
        ])

        titleLabel.font = .preferredFont(forTextStyle: .headline)
        titleLabel.numberOfLines = 2
        categoryLabel.font = .preferredFont(forTextStyle: .caption1)
        categoryLabel.textColor = .secondaryLabel
        priceLabel.font = .preferredFont(forTextStyle: .title3).bold()
        priceLabel.textColor = .systemOrange

        let stack = UIStackView(arrangedSubviews: [imageView, titleLabel, categoryLabel, priceLabel])
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -14),
            imageView.heightAnchor.constraint(equalToConstant: 116)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        imageTask?.cancel()
        imageView.image = nil
        spinner.stopAnimating()
    }

    func configure(with product: Product) {
        titleLabel.text = product.title
        categoryLabel.text = product.category.capitalized

        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        priceLabel.text = formatter.string(from: NSNumber(value: product.price))

        imageView.image = UIImage(systemName: "photo")
        imageView.tintColor = .secondaryLabel
        guard let url = product.thumbnail else { return }

        spinner.startAnimating()
        imageTask = Task { [weak self] in
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                guard !Task.isCancelled else { return }
                self?.imageView.image = UIImage(data: data) ?? UIImage(systemName: "photo")
                self?.spinner.stopAnimating()
            } catch {
                guard !Task.isCancelled else { return }
                self?.imageView.image = UIImage(systemName: "photo")
                self?.spinner.stopAnimating()
            }
        }
    }
}

private final class UserCell: UICollectionViewCell {
    static let reuseIdentifier = "UserCell"

    private let initialLabel = UILabel()
    private let nameLabel = UILabel()
    private let companyLabel = UILabel()
    private let emailLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = UIColor.systemGreen.withAlphaComponent(0.10)
        contentView.layer.cornerRadius = 18
        contentView.layer.borderWidth = 1
        contentView.layer.borderColor = UIColor.systemGreen.withAlphaComponent(0.32).cgColor

        initialLabel.font = .preferredFont(forTextStyle: .title2).bold()
        initialLabel.textColor = .white
        initialLabel.textAlignment = .center
        initialLabel.backgroundColor = .systemGreen
        initialLabel.layer.cornerRadius = 26
        initialLabel.clipsToBounds = true
        initialLabel.translatesAutoresizingMaskIntoConstraints = false

        nameLabel.font = .preferredFont(forTextStyle: .headline)
        companyLabel.font = .preferredFont(forTextStyle: .subheadline)
        companyLabel.textColor = .secondaryLabel
        emailLabel.font = .preferredFont(forTextStyle: .caption1)
        emailLabel.textColor = .secondaryLabel
        emailLabel.numberOfLines = 1

        let labels = UIStackView(arrangedSubviews: [nameLabel, companyLabel, emailLabel])
        labels.axis = .vertical
        labels.spacing = 4

        let stack = UIStackView(arrangedSubviews: [initialLabel, labels])
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)

        NSLayoutConstraint.activate([
            initialLabel.widthAnchor.constraint(equalToConstant: 52),
            initialLabel.heightAnchor.constraint(equalToConstant: 52),
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -14)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func configure(with user: User) {
        initialLabel.text = String(user.name.prefix(1))
        nameLabel.text = user.name
        companyLabel.text = user.company.name
        emailLabel.text = "✉︎ \(user.email)"
    }
}

private final class LoadingStateView: UIView {
    var onProfile: (() -> Void)?
    private let spinner = UIActivityIndicatorView(style: .large)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .systemBackground

        let label = UILabel()
        label.text = "Загрузка…"
        label.font = .preferredFont(forTextStyle: .title3)

        let profileButton = UIButton(type: .system)
        profileButton.setTitle("Профиль", for: .normal)
        profileButton.setImage(UIImage(systemName: "person.crop.circle"), for: .normal)
        profileButton.addTarget(self, action: #selector(openProfile), for: .touchUpInside)

        let centerStack = UIStackView(arrangedSubviews: [spinner, label])
        centerStack.axis = .vertical
        centerStack.alignment = .center
        centerStack.spacing = 18
        centerStack.translatesAutoresizingMaskIntoConstraints = false
        profileButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(centerStack)
        addSubview(profileButton)

        NSLayoutConstraint.activate([
            centerStack.centerXAnchor.constraint(equalTo: centerXAnchor),
            centerStack.centerYAnchor.constraint(equalTo: centerYAnchor),
            profileButton.centerXAnchor.constraint(equalTo: centerXAnchor),
            profileButton.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -24)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func startAnimating() { spinner.startAnimating() }
    func stopAnimating() { spinner.stopAnimating() }

    @objc private func openProfile() { onProfile?() }
}

private final class ErrorStateView: UIView {
    var onRetry: (() -> Void)?
    var onProfile: (() -> Void)?
    var message: String? { didSet { titleLabel.text = message } }

    private let titleLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .systemBackground

        let icon = UIImageView(image: UIImage(systemName: "wifi.exclamationmark"))
        icon.tintColor = .secondaryLabel
        icon.contentMode = .scaleAspectFit
        icon.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 54),
            icon.heightAnchor.constraint(equalToConstant: 54)
        ])

        titleLabel.font = .preferredFont(forTextStyle: .title2).bold()
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0

        let descriptionLabel = UILabel()
        descriptionLabel.text = "Проверьте подключение к интернету и повторите попытку"
        descriptionLabel.font = .preferredFont(forTextStyle: .body)
        descriptionLabel.textColor = .secondaryLabel
        descriptionLabel.textAlignment = .center
        descriptionLabel.numberOfLines = 0

        var retryConfiguration = UIButton.Configuration.filled()
        retryConfiguration.title = "Повторить"
        retryConfiguration.image = UIImage(systemName: "arrow.clockwise")
        retryConfiguration.imagePadding = 8
        retryConfiguration.cornerStyle = .large
        let retryButton = UIButton(configuration: retryConfiguration)
        retryButton.addTarget(self, action: #selector(retry), for: .touchUpInside)

        let profileButton = UIButton(type: .system)
        profileButton.setTitle("Профиль", for: .normal)
        profileButton.setImage(UIImage(systemName: "person.crop.circle"), for: .normal)
        profileButton.addTarget(self, action: #selector(openProfile), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [icon, titleLabel, descriptionLabel, retryButton, profileButton])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 16
        stack.setCustomSpacing(24, after: descriptionLabel)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 32),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -32),
            descriptionLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 360)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    @objc private func retry() { onRetry?() }
    @objc private func openProfile() { onProfile?() }
}
