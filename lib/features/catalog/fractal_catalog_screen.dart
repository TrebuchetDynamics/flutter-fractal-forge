import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/rendering.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_fractals/core/models/fractal_view_state.dart';
import 'package:flutter_fractals/core/modules/fractal_module.dart';
import 'package:flutter_fractals/shared/widgets/fractal_math_summary.dart';
import 'package:flutter_fractals/core/modules/module_registry.dart';
import 'package:flutter_fractals/core/services/diagnostics/app_logger_service.dart';
import 'package:flutter_fractals/core/services/platform/accessibility_service.dart';
import 'package:flutter_fractals/core/services/platform/runtime_mode_service.dart';
import 'package:flutter_fractals/core/theme/app_theme.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_entry.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_family.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_favorites_store.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_filter.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_repository.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_search_debouncer.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_thumbnail_cache.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_thumbnail_render_gate.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_thumbnail_telemetry.dart';
import 'package:flutter_fractals/features/catalog/data/catalog_thumbnail_plan.dart';
import 'package:flutter_fractals/features/catalog/data/featured_launch_set.dart';
import 'package:flutter_fractals/core/widgets/animated_widgets.dart';
import 'package:flutter_fractals/features/renderer/widgets/renderer/fractal_renderer.dart';
import 'package:flutter_fractals/core/controllers/fractal_controller.dart';
import 'package:flutter_fractals/features/viewer/chrome/viewer_chrome_layout.dart'
    show isShortLandscape;
import 'package:flutter_fractals/features/viewer/fractal_viewer_screen.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';
import 'package:flutter_fractals/shared/utils/slugify.dart';
import 'package:flutter_fractals/shared/widgets/app_bottom_sheet.dart';
import 'package:flutter_fractals/shared/widgets/app_feedback_snack_bar.dart';

part 'widgets/catalog_widgets.dart';

enum CatalogViewMode { grid, list, miniatures }

class CatalogToolbarController extends ChangeNotifier {
  bool isSearchVisible = false;
  CatalogViewMode viewMode = CatalogViewMode.grid;
  VoidCallback? _toggleSearch;
  VoidCallback? _toggleViewMode;

  void attach({
    required VoidCallback toggleSearch,
    required VoidCallback toggleViewMode,
    required bool isSearchVisible,
    required CatalogViewMode viewMode,
  }) {
    _toggleSearch = toggleSearch;
    _toggleViewMode = toggleViewMode;
    this.isSearchVisible = isSearchVisible;
    this.viewMode = viewMode;
  }

  void detach() {
    _toggleSearch = null;
    _toggleViewMode = null;
  }

  void update({
    required bool isSearchVisible,
    required CatalogViewMode viewMode,
  }) {
    if (this.isSearchVisible == isSearchVisible && this.viewMode == viewMode) {
      return;
    }
    this.isSearchVisible = isSearchVisible;
    this.viewMode = viewMode;
    notifyListeners();
  }

  void toggleSearch() => _toggleSearch?.call();
  void toggleViewMode() => _toggleViewMode?.call();
}

bool _catalogReducesMotion(BuildContext context) {
  final accessibility = context.watch<AccessibilityService?>();
  return MediaQuery.disableAnimationsOf(context) ||
      (accessibility?.reducedMotionEnabled ?? false);
}

void _syncShimmer(AnimationController controller,
    {required bool reduceMotion}) {
  final shouldAnimate = !reduceMotion &&
      (!RuntimeModeService.isAutomatedTest ||
          FractalCatalogScreen.debugAnimateShimmer);
  if (shouldAnimate == controller.isAnimating) return;
  if (shouldAnimate) {
    controller.repeat();
  } else {
    controller.stop();
  }
}

class FractalCatalogScreen extends StatefulWidget {
  /// Lets widget tests exercise the shimmer without enabling runtime previews.
  @visibleForTesting
  static bool debugAnimateShimmer = false;

  final CatalogToolbarController? toolbarController;
  final Future<CatalogViewMode> Function()? viewModeLoader;

  /// Lets the owner of the controller also own the embedded viewer route.
  /// Selection, presets and thumbnail framing are applied before this callback.
  final void Function(Duration duration, CatalogFamily family)? onOpenViewer;

  const FractalCatalogScreen({
    Key? key,
    this.toolbarController,
    this.viewModeLoader,
    this.onOpenViewer,
  }) : super(key: key);

  @override
  State<FractalCatalogScreen> createState() => _FractalCatalogScreenState();
}

class _FractalCatalogScreenState extends State<FractalCatalogScreen>
    with TickerProviderStateMixin {
  static const _viewPrefKey = 'catalog_view_grid';
  static const _viewModePrefKey = 'catalog_view_mode';
  static const _queryPrefKey = 'catalog_browse_query';
  static const _categoryPrefKey = 'catalog_browse_category';
  static const _collectionPrefKey = 'catalog_browse_collection';
  static const _dimensionPrefKey = 'catalog_browse_dimension';
  static const _scrollOffsetPrefKey = 'catalog_browse_scroll_offset';
  static const _recentPrefKey = 'catalog_recent_ids';
  static const _favoritesCategory = '@favorites';
  static const _recentCategory = '@recent';
  static const _categorySwipeVelocity = 350.0;

  // Keep the field mounted when the sliver switches between header types.
  final _filterBarKey = GlobalKey();
  final _searchController = TextEditingController();
  final _focusNode = FocusNode();
  final _scrollController = ScrollController();
  Timer? _scrollSaveDebounce;
  int _browseStateRevision = 0;
  bool _browsingStateLoaded = false;
  bool get _isSearchFocused => _focusNode.hasFocus;
  bool _isSearchVisible = false;
  CatalogViewMode _viewMode = CatalogViewMode.grid;
  int _viewModeRevision = 0;
  String? _selectedCategory;
  String? _selectedCollection;
  CatalogDimensionFilter _dimensionFilter = CatalogDimensionFilter.all;
  late final CatalogFavoritesStore _favorites;
  late final bool _ownsFavorites;
  Set<String> get _favoriteCatalogIds => _favorites.ids;
  // Replace recents when membership or order changes to invalidate the cache.
  List<String> _recentCatalogIds = const <String>[];
  final Set<String> _collapsedCategories = <String>{};

  // Search debounce - prevents rebuild on every keystroke
  final CatalogSearchDebouncer _searchDebouncer = CatalogSearchDebouncer();
  String _debouncedQuery = '';

  // Cached catalog — rebuilt only when registry changes.
  CatalogRepository? _catalog;
  ModuleRegistry? _catalogRegistry;
  ({
    Object key,
    CatalogFilterResult result,
    Map<String, List<CatalogEntry>> groups,
  })? _filteredCatalog;

  // One shimmer controller shared by all thumbnails in this catalog.
  late final AnimationController _shimmerController;

  @override
  void initState() {
    super.initState();
    _PreviewThumbnail.beginCatalogSession();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _searchController.addListener(_onSearchChanged);
    _focusNode.addListener(_onSearchFocusChanged);
    _scrollController.addListener(_onCatalogScrolled);
    _attachToolbarController();
    final favorites = context.read<CatalogFavoritesStore?>();
    _ownsFavorites = favorites == null;
    _favorites = favorites ?? CatalogFavoritesStore();
    _favorites.addListener(_onFavoritesChanged);
    _loadViewPreference();
    _loadBrowsingState();
  }

  @override
  void didUpdateWidget(covariant FractalCatalogScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.toolbarController == widget.toolbarController) return;
    oldWidget.toolbarController?.detach();
    _attachToolbarController();
  }

  void _attachToolbarController() {
    widget.toolbarController?.attach(
      toggleSearch: _toggleSearch,
      toggleViewMode: _toggleViewMode,
      isSearchVisible: _isSearchVisible,
      viewMode: _viewMode,
    );
  }

  void _publishToolbarState() {
    widget.toolbarController?.update(
      isSearchVisible: _isSearchVisible,
      viewMode: _viewMode,
    );
  }

  Future<void> _loadBrowsingState() async {
    final revision = _browseStateRevision;
    final prefs = await SharedPreferences.getInstance();
    final query = prefs.getString(_queryPrefKey) ?? '';
    final storedCategory = prefs.getString(_categoryPrefKey);
    final collection = prefs.getString(_collectionPrefKey) ??
        (storedCategory == _favoritesCategory ||
                storedCategory == _recentCategory
            ? storedCategory
            : null);
    final category = _normalizeCategory(storedCategory);
    final dimensionIndex =
        prefs.getInt(_dimensionPrefKey) ?? CatalogDimensionFilter.all.index;
    // Kaleidoscope is no longer a menu choice: a value saved by an older
    // version loads as All, like an unknown index.
    final dimension = dimensionIndex >= 0 &&
            dimensionIndex < CatalogDimensionFilter.values.length &&
            dimensionIndex != CatalogDimensionFilter.kaleidoscope.index
        ? CatalogDimensionFilter.values[dimensionIndex]
        : CatalogDimensionFilter.all;
    final recent = prefs.getStringList(_recentPrefKey) ?? const <String>[];
    final offset = prefs.getDouble(_scrollOffsetPrefKey) ?? 0.0;
    final changed = revision != _browseStateRevision;
    if (mounted && !changed) {
      setState(() {
        _debouncedQuery = query;
        _searchController.text = query;
        _selectedCategory = category;
        _selectedCollection =
            collection == _favoritesCategory || collection == _recentCategory
                ? collection
                : null;
        _dimensionFilter = dimension;
        _recentCatalogIds = recent;
      });
      _publishToolbarState();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scrollController.hasClients) return;
        _scrollController.jumpTo(
          offset.clamp(0.0, _scrollController.position.maxScrollExtent),
        );
      });
    } else if (mounted) {
      // Keep newer refinements, but don't discard recents we hadn't loaded.
      setState(() {
        _recentCatalogIds = {..._recentCatalogIds, ...recent}.take(20).toList();
      });
    }
    _browsingStateLoaded = true;
    if (mounted && changed) {
      await _persistBrowsingState();
    } else if (mounted && dimensionIndex != dimension.index) {
      // A failed repair must not prevent the catalog from loading.
      try {
        if (!await prefs.setInt(_dimensionPrefKey, dimension.index)) {
          AppLogger.instance
              .warn('catalog', 'Corrected dimension write was rejected');
        }
      } catch (error) {
        AppLogger.instance.warn('catalog', 'Could not save corrected dimension',
            data: {'error': error.toString()});
      }
    }
  }

  void _onCatalogScrolled() {
    if (!_browsingStateLoaded) return;
    _scrollSaveDebounce?.cancel();
    _scrollSaveDebounce = Timer(const Duration(milliseconds: 250), () async {
      if (!_scrollController.hasClients) return;
      final offset = _scrollController.offset;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_scrollOffsetPrefKey, offset);
    });
  }

  Future<void> _persistBrowsingState() async {
    if (!_browsingStateLoaded) return;
    final query = _searchController.text;
    final category = _selectedCategory;
    final collection = _selectedCollection;
    final dimension = _dimensionFilter.index;
    final recent = _recentCatalogIds.toList(growable: false);
    final offset =
        _scrollController.hasClients ? _scrollController.offset : null;
    final prefs = await SharedPreferences.getInstance();
    // Write the snapshot before other keys so a newer scroll save can't be
    // overwritten while this save waits for those writes.
    if (offset != null) {
      await prefs.setDouble(_scrollOffsetPrefKey, offset);
    }
    await prefs.setString(_queryPrefKey, query);
    await prefs.setInt(_dimensionPrefKey, dimension);
    if (collection == null) {
      await prefs.remove(_collectionPrefKey);
    } else {
      await prefs.setString(_collectionPrefKey, collection);
    }
    if (category == null) {
      await prefs.remove(_categoryPrefKey);
    } else {
      await prefs.setString(_categoryPrefKey, category);
    }
    await prefs.setStringList(_recentPrefKey, recent);
  }

  void _onSearchChanged() => _searchDebouncer.schedule(_applySearchQuery);

  // The keyboard's Search key applies the query without waiting for the
  // debounce, then closes the keyboard.
  void _onSearchSubmitted(String _) {
    _searchDebouncer.cancel();
    _applySearchQuery();
    _focusNode.unfocus();
  }

  void _applySearchQuery() {
    if (!mounted) return;
    final nextQuery = _searchController.text;
    if (nextQuery == _debouncedQuery) return;
    final previousQuery = CatalogSearchQuery.fromText(_debouncedQuery);
    _browseStateRevision++;
    setState(() => _debouncedQuery = nextQuery);
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    unawaited(_persistBrowsingState());

    final query = CatalogSearchQuery.fromText(nextQuery);
    if (query.isEmpty || query.value == previousQuery.value) return;
    // Use the results of the filter pass that updates the visible catalog.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _debouncedQuery != nextQuery) return;
      final count = _filteredCatalog!.result.filteredEntries.length;
      final l10n = AppLocalizations.of(context)!;
      AccessibilityService.announce(
        count == 0
            ? l10n.catalogSearchEmpty
            : l10n.catalogResultsCount(count),
      );
    });
  }

  void _resetSearchInputState() {
    _searchController.clear();
    _searchDebouncer.cancel();
    _debouncedQuery = '';
    _focusNode.unfocus();
  }

  void _clearSearchInput() {
    _browseStateRevision++;
    setState(_resetSearchInputState);
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    unawaited(_persistBrowsingState());
  }

  void _onSearchFocusChanged() {
    if (!mounted) return;
    setState(() => _isSearchVisible = _isSearchFocused);
    _publishToolbarState();
  }

  @override
  void dispose() {
    widget.toolbarController?.detach();
    _shimmerController.dispose();
    _favorites.removeListener(_onFavoritesChanged);
    if (_ownsFavorites) _favorites.dispose();
    _searchDebouncer.dispose();
    _scrollSaveDebounce?.cancel();
    unawaited(_persistBrowsingState());
    _searchController.removeListener(_onSearchChanged);
    _focusNode.removeListener(_onSearchFocusChanged);
    _scrollController.removeListener(_onCatalogScrolled);
    _searchController.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncShimmer(_shimmerController,
        reduceMotion: _catalogReducesMotion(context));
    final registry = context.read<ModuleRegistry>();
    // Locale, text scale, and window changes can all revisit this hook. Avoid
    // reconstructing and regrouping all ~1000 entries unless the provider
    // actually supplies a different registry.
    if (identical(_catalogRegistry, registry)) return;
    _catalogRegistry = registry;
    _catalog = CatalogRepository.fromRegistry(registry);
  }

  Future<void> _loadViewPreference() async {
    if (!mounted) return;
    final revision = _viewModeRevision;
    final loader = widget.viewModeLoader;
    if (loader != null) {
      final mode = await loader();
      if (!mounted || revision != _viewModeRevision) return;
      setState(() => _viewMode = mode);
      _publishToolbarState();
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final modeIndex = prefs.getInt(_viewModePrefKey);
    final mode = modeIndex != null &&
            modeIndex >= 0 &&
            modeIndex < CatalogViewMode.values.length
        ? CatalogViewMode.values[modeIndex]
        : (prefs.getBool(_viewPrefKey) ?? true
            ? CatalogViewMode.grid
            : CatalogViewMode.list);
    if (!mounted || revision != _viewModeRevision) return;
    setState(() => _viewMode = mode);
    _publishToolbarState();
  }

  Future<void> _setViewMode(CatalogViewMode mode) async {
    _viewModeRevision++;
    setState(() => _viewMode = mode);
    _publishToolbarState();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_viewModePrefKey, mode.index);
    await prefs.setBool(_viewPrefKey, mode == CatalogViewMode.grid);
  }

  CatalogFilterCriteria get _currentFilterCriteria => CatalogFilterCriteria(
        query: _debouncedQuery,
        selectedCategory: _selectedCategory,
        dimensionFilter: _dimensionFilter,
      );

  static bool _usesFloatingFilterHeader(Size size) =>
      size.height > size.width || isShortLandscape(size);

  // Standard floating also hides a focused field when scrolling results.
  bool _keepsSearchVisible(Size size) =>
      size.height > size.width &&
      (_isSearchFocused || _searchController.text.isNotEmpty);

  void _toggleSearch() {
    final size = MediaQuery.sizeOf(context);
    // Return to the field if it can have scrolled away; otherwise toggle focus.
    if (_usesFloatingFilterHeader(size) &&
        !_keepsSearchVisible(size) &&
        _scrollController.hasClients &&
        _scrollController.offset > 0) {
      _scrollController.jumpTo(0);
      _focusNode.requestFocus();
    } else if (_isSearchFocused) {
      _focusNode.unfocus();
    } else {
      _focusNode.requestFocus();
    }
  }

  void _toggleViewMode() => _setViewMode(_nextViewMode(_viewMode));

  CatalogViewMode _nextViewMode(CatalogViewMode mode) {
    switch (mode) {
      case CatalogViewMode.grid:
        return CatalogViewMode.list;
      case CatalogViewMode.list:
        return CatalogViewMode.miniatures;
      case CatalogViewMode.miniatures:
        return CatalogViewMode.grid;
    }
  }

  IconData _viewModeIcon(CatalogViewMode mode) {
    switch (mode) {
      case CatalogViewMode.grid:
        return Icons.view_list_rounded;
      case CatalogViewMode.list:
        return Icons.view_module_rounded;
      case CatalogViewMode.miniatures:
        return Icons.grid_view_rounded;
    }
  }

  String _viewModeLabel(AppLocalizations l10n, CatalogViewMode mode) {
    switch (mode) {
      case CatalogViewMode.grid:
        return l10n.catalogSwitchToList;
      case CatalogViewMode.list:
        return l10n.catalogSwitchToMiniatures;
      case CatalogViewMode.miniatures:
        return l10n.catalogSwitchToGrid;
    }
  }

  void _clearCatalogRefinements() {
    _browseStateRevision++;
    setState(() {
      _resetSearchInputState();
      _isSearchVisible = false;
      _selectedCategory = null;
      _selectedCollection = null;
      _dimensionFilter = CatalogDimensionFilter.all;
      _collapsedCategories.clear();
    });
    _publishToolbarState();
    unawaited(_persistBrowsingState());
  }

  String? _normalizeCategory(String? category) {
    final categories =
        _catalog?.entries.map((entry) => entry.category).toSet() ?? <String>{};
    if (categories.contains(category)) return category;
    final normalized = switch (category) {
      'Escape-Time' ||
      'Complex Visualization' ||
      'Rational Maps' ||
      'Hypercomplex' =>
        'Complex dynamics',
      'Root Finding' ||
      'Root-Finding' ||
      'Convergent & Root-Finding' =>
        'Root finding',
      'IFS' || 'IFS & Geometric' => 'IFS and geometric constructions',
      'Attractors' ||
      'Maps & Attractors' ||
      'Strange Attractors' =>
        'Maps, flows and attractors',
      'Cellular & Stochastic' ||
      'Cellular Automata' =>
        'Cellular automata and growth',
      _ => null,
    };
    return categories.contains(normalized) ? normalized : null;
  }

  void _setSelectedCollection(String? collection) {
    if (collection == _selectedCollection) return;
    _browseStateRevision++;
    setState(() => _selectedCollection = collection);
    unawaited(_persistBrowsingState());
  }

  void _setSelectedCategory(String? category) {
    if (category == _selectedCategory) return;
    _browseStateRevision++;
    setState(() => _selectedCategory = category);
    unawaited(_persistBrowsingState());
  }

  // The store replaces its snapshot, invalidating the Favorites filter key
  // without treating it as a change to the separate persisted browsing state.
  void _onFavoritesChanged() => setState(() {});

  Future<void> _toggleFavorite(String catalogId) async {
    if (await _favorites.toggle(catalogId) != null || !mounted) return;
    final message = AppLocalizations.of(context)!.catalogFavoriteSaveFailed;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(appFeedbackSnackBar(message: message, success: false));
    AccessibilityService.announce(message);
  }

  void _recordRecentlyViewed(String catalogId) {
    _browseStateRevision++;
    setState(() {
      final recent = [..._recentCatalogIds]
        ..remove(catalogId)
        ..insert(0, catalogId);
      if (recent.length > 20) {
        recent.removeRange(20, recent.length);
      }
      _recentCatalogIds = recent;
    });
    unawaited(_persistBrowsingState());
  }

  Map<String, List<CatalogEntry>> _groupAndSort(
    List<CatalogEntry> entries,
    AppLocalizations l10n, {
    required CatalogSearchQuery query,
    required CatalogViewMode viewMode,
  }) {
    final searchMatches = <CatalogEntry, CatalogSearchMatch>{
      if (!query.isEmpty)
        for (final entry in entries)
          entry: (
            entry: entry,
            score: query.relevanceScore(entry, l10n) ?? 999,
            name: entry.module.displayName(l10n),
          ),
    };
    final grouped = <String, List<CatalogEntry>>{};
    for (final entry in entries) {
      grouped.putIfAbsent(entry.category, () => []).add(entry);
    }

    final sortedEntries = grouped.entries.toList()
      ..sort((a, b) {
        if (!query.isEmpty) {
          final aScore = a.value
              .map((entry) => searchMatches[entry]!.score)
              .reduce((left, right) => left < right ? left : right);
          final bScore = b.value
              .map((entry) => searchMatches[entry]!.score)
              .reduce((left, right) => left < right ? left : right);
          final scoreCompare = aScore.compareTo(bScore);
          if (scoreCompare != 0) return scoreCompare;
        }
        final priorityCompare = _categorySortPriority(a.key)
            .compareTo(_categorySortPriority(b.key));
        if (priorityCompare != 0) return priorityCompare;
        final countCompare = b.value.length.compareTo(a.value.length);
        if (countCompare != 0) return countCompare;
        return a.key.compareTo(b.key);
      });

    final sections = <String, List<CatalogEntry>>{};
    for (final section in sortedEntries) {
      final sorted = List<CatalogEntry>.from(section.value)
        ..sort((a, b) {
          final comparison = query.isEmpty
              ? a.module.displayName(l10n).compareTo(b.module.displayName(l10n))
              : compareCatalogSearchMatches(
                  searchMatches[a]!, searchMatches[b]!);
          return comparison != 0
              ? comparison
              : a.catalogId.compareTo(b.catalogId);
        });
      final familyLabel = mathematicalLabel(context, section.key);
      if (viewMode != CatalogViewMode.list) {
        sections[familyLabel] = sorted;
        continue;
      }
      final variants = <String, List<CatalogEntry>>{};
      for (final entry in sorted) {
        final groupId = entry.mathematics.groupId;
        variants.putIfAbsent(groupId, () => []).add(entry);
      }
      final independent = variants.values
          .where((group) => group.length == 1)
          .expand((group) => group)
          .toList();
      if (independent.isNotEmpty) sections[familyLabel] = independent;
      for (final group in variants.values.where((group) => group.length > 1)) {
        final math = group.first.mathematics;
        // groupId is an explicit reviewed recurrence, never a shader-path guess.
        final title =
            '$familyLabel · ${mathematicalLabel(context, math.relationship)}';
        sections[title] = group;
      }
    }
    if (query.isEmpty) return sections;
    final matchOrder = {for (var i = 0; i < entries.length; i++) entries[i]: i};
    final rankedSections = sections.entries.toList()
      ..sort((a, b) {
        int firstMatch(List<CatalogEntry> group) =>
            group.map((entry) => matchOrder[entry]!).reduce(math.min);
        return firstMatch(a.value).compareTo(firstMatch(b.value));
      });
    return Map.fromEntries(rankedSections);
  }

  int _categorySortPriority(String category) {
    if (category == 'Complex dynamics') return 0;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final criteria = _currentFilterCriteria;
    final catalog = _catalog!;
    // Favorites keeps its existing variant grouping in every layout.
    final sectionViewMode = _selectedCollection == _favoritesCategory
        ? CatalogViewMode.list
        : _viewMode;
    final filterKey = (
      catalog,
      l10n,
      criteria.query,
      criteria.selectedCategory,
      criteria.dimensionFilter,
      sectionViewMode == CatalogViewMode.list,
      _selectedCollection,
      switch (_selectedCollection) {
        _favoritesCategory => _favoriteCatalogIds,
        _recentCategory => _recentCatalogIds,
        _ => null,
      },
    );
    final query = criteria.searchQuery;
    var filteredCatalog = _filteredCatalog;
    if (filteredCatalog == null || filteredCatalog.key != filterKey) {
      final result = CatalogFilter.apply(
        entries: switch (_selectedCollection) {
          _favoritesCategory => catalog.entries
              .where((entry) => _favoriteCatalogIds.contains(entry.catalogId)),
          _recentCategory => catalog.entries
              .where((entry) => _recentCatalogIds.contains(entry.catalogId)),
          _ => catalog.exploreEntries,
        },
        criteria: criteria,
        l10n: l10n,
      );
      // Grouping also scores matches, so reuse both on unrelated rebuilds.
      final entries = result.filteredEntries;
      final groups = _selectedCollection == _recentCategory
          ? <String, List<CatalogEntry>>{
              _categoryDisplayLabel(_recentCategory): [
                for (final catalogId in _recentCatalogIds)
                  ...entries.where((entry) => entry.catalogId == catalogId),
              ],
            }
          : _groupAndSort(entries, l10n,
              query: query, viewMode: sectionViewMode);
      var startHere = const <CatalogEntry>[];
      if (_selectedCollection == null &&
          query.isEmpty &&
          criteria.selectedCategory == null &&
          criteria.dimensionFilter == CatalogDimensionFilter.all) {
        final byId = {for (final entry in entries) entry.catalogId: entry};
        startHere = [
          for (final id in kCatalogStartHereIds)
            if (byId[id] case final entry?) entry,
        ];
      }
      _filteredCatalog = filteredCatalog = (
        key: filterKey,
        result: result,
        groups: {
          if (startHere.isNotEmpty) l10n.catalogStartHere: startHere,
          ...groups,
        },
      );
    }
    final filterResult = filteredCatalog.result;
    final size = MediaQuery.sizeOf(context);
    final floating = _usesFloatingFilterHeader(size);
    return GestureDetector(
      key: const Key('catalogCategorySwipeArea'),
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (details) => _handleCategorySwipe(
        details,
        filterResult,
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.cosmicGradient),
        child: CustomScrollView(
          controller: _scrollController,
          slivers: [
            SliverPersistentHeader(
              key: const Key('catalogPinnedFilterBar'),
              pinned: !floating || _keepsSearchVisible(size),
              floating: floating,
              delegate: _FilterHeaderDelegate(
                vsync: floating ? this : null,
                height: _pinnedFilterBarHeight(context),
                child: _buildPinnedTopBar(l10n, filterResult),
              ),
            ),
            if (filterResult.filteredEntries.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _buildEmptyState(l10n, criteria),
              )
            else if (_viewMode == CatalogViewMode.list)
              _buildListContentSliver(filteredCatalog.groups, l10n)
            else
              _buildGridContentSliver(
                filteredCatalog.groups,
                l10n,
                miniatures: _viewMode == CatalogViewMode.miniatures,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(
    AppLocalizations l10n,
    CatalogFilterCriteria criteria,
  ) {
    final hasQuery = !criteria.searchQuery.isEmpty;
    if (!hasQuery &&
        criteria.selectedCategory == null &&
        criteria.dimensionFilter == CatalogDimensionFilter.all) {
      final collectionEmpty = switch (_selectedCollection) {
        _favoritesCategory => (
            Icons.star_border_rounded,
            l10n.catalogFavoritesEmpty
          ),
        _recentCategory => (Icons.history_rounded, l10n.catalogRecentEmpty),
        _ => null,
      };
      if (collectionEmpty case (final icon, final message)) {
        return _EmptyState(
          icon: icon,
          message: message,
          action: TextButton(
            onPressed: () => _setSelectedCollection(null),
            child: Text(l10n.catalogGoToExplore),
          ),
        );
      }
    }
    return _EmptyState(
      icon: Icons.search_off_rounded,
      message: l10n.catalogSearchEmpty,
      suggestion: hasQuery ? l10n.catalogSearchSuggestion : null,
      action: TextButton.icon(
        key: const Key('catalogClearSearchButton'),
        onPressed: _clearCatalogRefinements,
        icon: const Icon(Icons.close_rounded, size: 18),
        label:
            Text(hasQuery ? l10n.actionClearSearch : l10n.catalogClearFilters),
      ),
    );
  }

  void _handleCategorySwipe(
    DragEndDetails details,
    CatalogFilterResult filterResult,
  ) {
    if (_isSearchFocused) return;
    final velocity = details.primaryVelocity ?? 0;
    if (velocity.abs() < _categorySwipeVelocity) return;
    _selectRelativeCategory(filterResult, velocity < 0 ? 1 : -1);
  }

  void _selectRelativeCategory(CatalogFilterResult filterResult, int offset) {
    final choices = _categoryChoices(filterResult);
    if (choices.length < 2) return;
    final currentIndex = choices.indexOf(_selectedCategory);
    final index = currentIndex < 0 ? 0 : currentIndex;
    final nextIndex = math.max(0, math.min(choices.length - 1, index + offset));
    final nextCategory = choices[nextIndex];
    if (nextCategory == _selectedCategory) return;
    _setSelectedCategory(nextCategory);
    AccessibilityService.announce(_categoryDisplayLabel(nextCategory));
  }

  String _categoryDisplayLabel(String? category) {
    final l10n = AppLocalizations.of(context)!;
    if (category == null) return l10n.randomCategoriesAll;
    if (category == _favoritesCategory) return l10n.tabFavorites;
    if (category == _recentCategory) return l10n.catalogRecent;
    return mathematicalLabel(context, category);
  }

  void _toggleCategorySection(String category) {
    setState(() {
      if (!_collapsedCategories.add(category)) {
        _collapsedCategories.remove(category);
      }
    });
  }

  List<String?> _categoryChoices(CatalogFilterResult filterResult) {
    // Same list and order as the category rail.
    return [null, ..._visibleCategories(filterResult)];
  }

  /// The rail's categories: the fixed order of every Explore category,
  /// keeping those with matches for the current search and 2D/3D filter,
  /// plus the selected one at its own place even when it has none.
  List<String> _visibleCategories(CatalogFilterResult filterResult) {
    final counts = filterResult.categoryCounts;
    return [
      for (final category in CatalogFilter.sortCategories(
        CatalogFilter.countCategories(_catalog!.exploreEntries),
        selectedCategory: _selectedCategory,
      ))
        if ((counts[category] ?? 0) > 0 || category == _selectedCategory)
          category,
    ];
  }

  /// Reserve the search field, two filter rows and their actual padding.
  /// Grow with text metrics, without leaving a fixed empty panel below them.
  static double _pinnedFilterBarHeight(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final searchHeight = math.max(48.0, scaler.scale(14) * 1.5 + 22);
    final chipHeight = math.max(48.0, scaler.scale(12) * 1.4 + 18);
    // InputDecorator adds theme density on top of the search field metrics.
    final density =
        math.max(0.0, Theme.of(context).visualDensity.baseSizeAdjustment.dy);
    return searchHeight + density + chipHeight * 2 + 16;
  }

  Widget _buildPinnedTopBar(
    AppLocalizations l10n,
    CatalogFilterResult filterResult,
  ) {
    return DecoratedBox(
      key: _filterBarKey,
      decoration: BoxDecoration(
        color: AppColors.background,
        border: Border(
          bottom: BorderSide(color: AppColors.border.withValues(alpha: 0.6)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildSearchAndCollections(l10n, filterResult),
          _buildFilterAndSortBar(l10n, filterResult),
        ],
      ),
    );
  }

  Widget _buildSearchAndCollections(
    AppLocalizations l10n,
    CatalogFilterResult result,
  ) {
    return LayoutBuilder(builder: (context, constraints) {
      final rowWidth = constraints.maxWidth - 2 * AppSpacing.lg;
      final compactDimension = rowWidth < 340;
      return Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildCompactSearchField(l10n),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    key: const Key('catalogCollectionAndDimensionScroll'),
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _DimChip(
                          chipKey: const Key('catalogCollectionChip_explore'),
                          label: l10n.tabExplore,
                          count: _catalog!.exploreEntries.length,
                          selected: _selectedCollection == null,
                          onTap: () => _setSelectedCollection(null),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        _DimChip(
                          chipKey: const Key('catalogCategoryChip_favorites'),
                          label: _categoryDisplayLabel(_favoritesCategory),
                          count: _favoriteCatalogIds.length,
                          selected: _selectedCollection == _favoritesCategory,
                          onTap: () =>
                              _setSelectedCollection(_favoritesCategory),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        _DimChip(
                          chipKey: const Key('catalogCategoryChip_recent'),
                          label: _categoryDisplayLabel(_recentCategory),
                          count: _recentCatalogIds.length,
                          selected: _selectedCollection == _recentCategory,
                          onTap: () => _setSelectedCollection(_recentCategory),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                _buildDimensionMenu(
                  l10n,
                  result,
                  compact: compactDimension &&
                      _dimensionFilter == CatalogDimensionFilter.all,
                ),
              ],
            ),
          ],
        ),
      );
    });
  }

  Widget _buildDimensionMenu(AppLocalizations l10n, CatalogFilterResult result,
      {required bool compact}) {
    // At phone widths the text menu crowds the three collection tabs. Keep the
    // same menu and tooltip, but present it as a single 48-pixel icon there.
    final compactMenu = compact;
    String label(CatalogDimensionFilter filter) => switch (filter) {
          CatalogDimensionFilter.all => l10n.catalogAllDimensions,
          CatalogDimensionFilter.twoD => l10n.dimension2d,
          CatalogDimensionFilter.threeD => l10n.dimension3d,
          // Retained for compatibility, but not a menu choice.
          CatalogDimensionFilter.kaleidoscope => l10n.dimensionKaleidoscope,
        };
    // A choice with no matches can't be picked, unless it is the current
    // one; All always can (#488).
    bool selectable(CatalogDimensionFilter filter) =>
        filter == CatalogDimensionFilter.all ||
        filter == _dimensionFilter ||
        result.countForDimension(filter) > 0;
    final filterName =
        l10n.catalogDimensionFilterLabel(label(_dimensionFilter));
    final menu = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: compactMenu ? 48 : 128),
      child: PopupMenuButton<CatalogDimensionFilter>(
        key: const Key('catalogDimensionMenu'),
        tooltip: filterName,
        initialValue: _dimensionFilter,
        onSelected: (filter) {
          _browseStateRevision++;
          setState(() => _dimensionFilter = filter);
          unawaited(_persistBrowsingState());
        },
        itemBuilder: (context) => [
          // Keep the supported UI domain explicit; legacy decode values are not
          // selectable dimensions.
          for (final filter in const [
            CatalogDimensionFilter.all,
            CatalogDimensionFilter.twoD,
            CatalogDimensionFilter.threeD,
          ])
            CheckedPopupMenuItem(
              key: Key('catalogDimensionChip_${switch (filter) {
                CatalogDimensionFilter.twoD => '2d',
                CatalogDimensionFilter.threeD => '3d',
                _ => 'all',
              }}'),
              value: filter,
              checked: _dimensionFilter == filter,
              enabled: selectable(filter),
              child: Text(
                '${label(filter)} · ${result.countForDimension(filter)}',
                // The default disabled colour (38 % opacity) is below 4.5:1.
                style: selectable(filter)
                    ? null
                    : TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
            ),
        ],
        child: Container(
          constraints:
              BoxConstraints(minHeight: 48, minWidth: compactMenu ? 48 : 72),
          padding: EdgeInsets.symmetric(
              horizontal: compactMenu ? 12 : 8, vertical: 8),
          child: Semantics(
            button: true,
            label: filterName,
            hint: l10n.catalogDimensionFilterHint,
            excludeSemantics: true,
            child: compactMenu
                ? const Center(
                    child: Icon(Icons.layers_outlined,
                        size: 20, color: AppColors.textSecondary),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.layers_outlined,
                          size: 16, color: AppColors.textSecondary),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          _dimensionFilter == CatalogDimensionFilter.all
                              ? l10n.catalogFilterAll
                              : label(_dimensionFilter),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              AppTypography.labelSmall.copyWith(fontSize: 12),
                        ),
                      ),
                      const Icon(Icons.expand_more_rounded,
                          size: 16, color: AppColors.textSecondary),
                    ],
                  ),
          ),
        ),
      ),
    );
    // The tooltip displays the same name without adding a second announcement.
    return TooltipTheme(
      data: TooltipTheme.of(context).copyWith(excludeFromSemantics: true),
      child: menu,
    );
  }

  Widget _buildFilterAndSortBar(
    AppLocalizations l10n,
    CatalogFilterResult filterResult,
  ) {
    final categories = _visibleCategories(filterResult);
    final categoryCounts = filterResult.categoryCounts;
    final totalCategoryCount = filterResult.categoryBaseEntries.length;
    final showLocalActions = widget.toolbarController == null;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          Expanded(
            child: _CategoryFilterRail(
              allCategoriesLabel: l10n.randomCategoriesAll,
              totalCategoryCount: totalCategoryCount,
              categories: categories,
              categoryCounts: categoryCounts,
              selectedCategory: _selectedCategory,
              onSelect: (category) => _setSelectedCategory(
                category == _selectedCategory ? null : category,
              ),
            ),
          ),
          if (showLocalActions) ...[
            const SizedBox(width: AppSpacing.xs),
            _SimpleIconButton(
              buttonKey: const Key('catalogSearchToggleButton'),
              icon: Icons.search_rounded,
              semanticLabel: l10n.catalogSearchHint,
              isActive: _isSearchVisible,
              onTap: _toggleSearch,
            ),
            const SizedBox(width: AppSpacing.xs),
            _SimpleIconButton(
              buttonKey: const Key('catalogViewToggleButton'),
              icon: _viewModeIcon(_viewMode),
              semanticLabel: _viewModeLabel(l10n, _viewMode),
              onTap: _toggleViewMode,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCompactSearchField(AppLocalizations l10n) {
    return Semantics(
      label: l10n.catalogSearchByNameFormulaOrFamily,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        // Only the field follows each keystroke, for its clear button. The
        // catalog rebuilds after the search debounce.
        child: ValueListenableBuilder<TextEditingValue>(
          valueListenable: _searchController,
          builder: (context, value, _) => TextField(
            key: const Key('catalogSearchField'),
            controller: _searchController,
            focusNode: _focusNode,
            // Names and formulas such as z^3+c aren't dictionary words.
            textInputAction: TextInputAction.search,
            autocorrect: false,
            enableSuggestions: false,
            onSubmitted: _onSearchSubmitted,
            style:
                AppTypography.bodyMedium.copyWith(color: AppColors.textPrimary),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: AppColors.surfaceVariant,
              hintText: l10n.catalogNameFormulaOrFamily,
              hintStyle: AppTypography.bodyMedium
                  .copyWith(color: AppColors.textSecondary),
              prefixIcon: Icon(
                Icons.search_rounded,
                color:
                    _isSearchFocused ? AppColors.primary : AppColors.textMuted,
              ),
              // No suffix widget for an empty field: an empty one still changes
              // the field's layout (catalog golden images).
              suffixIcon: value.text.isEmpty
                  ? null
                  : IconButton(
                      key: const ValueKey('clear'),
                      tooltip: l10n.actionClearSearch,
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: _clearSearchInput,
                    ),
              // Keep the resting outline distinct from both the dark bar
              // and the purple focus outline (>3:1 against each).
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
                borderSide: const BorderSide(color: AppColors.textPrimary),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
                borderSide: const BorderSide(color: AppColors.textPrimary),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.inputRadius),
                borderSide:
                    const BorderSide(color: AppColors.primary, width: 2),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildListContentSliver(
    Map<String, List<CatalogEntry>> groupedEntries,
    AppLocalizations l10n,
  ) {
    // Flatten grouped entries into a flat list where each item is either
    // a section header, a card, or spacing.
    final flatItems = <_ListItem>[];
    for (final section in groupedEntries.entries) {
      final collapsed = _collapsedCategories.contains(section.key);
      flatItems.add(_ListItem.header(section.key, section.value.length));
      if (!collapsed) {
        for (final entry in section.value) {
          flatItems.add(_ListItem.card(
            entry,
            startHere: section.key == l10n.catalogStartHere,
          ));
        }
      }
      flatItems.add(_ListItem.spacing());
    }
    // Leave room for the system navigation area only at the end of the list.
    flatItems.add(_ListItem.spacing());
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final item = flatItems[index];
          if (item.isHeader) {
            return _SectionHeader(
              title: item.title!,
              count: item.count!,
              collapsed: _collapsedCategories.contains(item.title!),
              onToggle: () => _toggleCategorySection(item.title!),
            );
          } else if (item.isSpacing) {
            final isLast = index == flatItems.length - 1;
            return SizedBox(height: AppSpacing.lg + (isLast ? bottomInset : 0));
          } else {
            final entry = item.entry!;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: RepaintBoundary(
                child: _ModuleCard(
                  entry: entry,
                  startHere: item.startHere,
                  isFavorite: _favoriteCatalogIds.contains(entry.catalogId),
                  onFavoriteToggle: () => _toggleFavorite(entry.catalogId),
                  onTap: () => _openViewer(
                    context,
                    entry.module,
                    heroTag: entry.catalogId,
                    catalogFamily: entry.family,
                  ),
                  l10n: l10n,
                  shimmerController: _shimmerController,
                ),
              ),
            );
          }
        },
        childCount: flatItems.length,
      ),
    );
  }

  Widget _buildGridContentSliver(
    Map<String, List<CatalogEntry>> groupedEntries,
    AppLocalizations l10n, {
    bool miniatures = false,
  }) {
    return SliverLayoutBuilder(builder: (context, constraints) {
      final width = constraints.crossAxisExtent;
      final available = width - AppSpacing.lg * 2;
      final spacing = miniatures ? AppSpacing.sm : AppSpacing.md;
      const maxMiniatureWidth = 96.0;
      final crossAxisCount = miniatures
          ? math.max(
              1, ((available + spacing) / (maxMiniatureWidth + spacing)).ceil())
          : width >= 1024
              ? 5
              : width >= 840
                  ? 4
                  : width >= 600
                      ? 3
                      : 2;
      final textScale = MediaQuery.textScalerOf(context).scale(13) / 13;
      final accessibleColumns =
          textScale >= 2 ? math.max(1, crossAxisCount ~/ 2) : crossAxisCount;
      final tileWidth =
          (available - (accessibleColumns - 1) * spacing) / accessibleColumns;
      final tileHeight = miniatures
          ? tileWidth
          : math.max(
                tileWidth * 0.9,
                _catalogGridControlSize +
                    _PreviewThumbnail.gridBadgeHeight(context, l10n, tileWidth),
              ) +
              _catalogCaptionHeight(context);
      final children = <Widget>[];
      var sectionIndex = 0;

      for (final section in groupedEntries.entries) {
        final startHere = section.key == l10n.catalogStartHere;
        final sectionKey = startHere
            ? 'start_here'
            : '${slugify(section.key)}_${sectionIndex++}';
        children.add(
          SliverToBoxAdapter(
            child: _SectionHeader(
              title: section.key,
              count: section.value.length,
              collapsed: _collapsedCategories.contains(section.key),
              onToggle: () => _toggleCategorySection(section.key),
            ),
          ),
        );
        if (_collapsedCategories.contains(section.key)) {
          children.add(
            const SliverToBoxAdapter(
              child: SizedBox(height: AppSpacing.sm),
            ),
          );
          continue;
        }
        children.add(
          SliverPadding(
            key: Key('catalogSectionGrid_$sectionKey'),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            sliver: SliverGrid(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final entry = section.value[index];
                  return RepaintBoundary(
                    child: _ModuleGridTile(
                      entry: entry,
                      startHere: startHere,
                      l10n: l10n,
                      isFavorite: _favoriteCatalogIds.contains(entry.catalogId),
                      onFavoriteToggle: () => _toggleFavorite(entry.catalogId),
                      miniatures: miniatures,
                      shimmerController: _shimmerController,
                      onTap: () => _openViewer(
                        context,
                        entry.module,
                        heroTag: entry.catalogId,
                        catalogFamily: entry.family,
                      ),
                    ),
                  );
                },
                childCount: section.value.length,
              ),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: accessibleColumns,
                mainAxisSpacing: spacing,
                crossAxisSpacing: spacing,
                mainAxisExtent: tileHeight,
              ),
            ),
          ),
        );
        children.add(
          const SliverToBoxAdapter(
            child: SizedBox(height: AppSpacing.md),
          ),
        );
      }

      // Add bottom padding
      children.add(
        SliverToBoxAdapter(
          child: SizedBox(height: MediaQuery.of(context).padding.bottom + 100),
        ),
      );

      return SliverMainAxisGroup(slivers: children);
    });
  }

  void _openViewer(
    BuildContext context,
    FractalModule module, {
    String? heroTag,
    CatalogFamily catalogFamily = CatalogFamily.core,
  }) {
    if (heroTag != null) _recordRecentlyViewed(heroTag);
    final controller = context.read<FractalController>();
    controller.selectModule(module, animate: false);
    final preset = module.defaultPreset;
    controller.applyPreset(module.dimension == FractalDimension.threeD
        ? preset.copyWith(
            view: preset.view.fitRayMarchedPortrait(MediaQuery.sizeOf(context)))
        : preset);
    final bounds = FractalController.wholeShapeBoundsFor(module.id);
    if (bounds != null) {
      controller.updateView(fitPlaneBounds(bounds, MediaQuery.sizeOf(context)));
    }
    final normalDuration =
        heroTag != null ? AppAnimations.slow : AppAnimations.normal;
    final duration = context
            .read<AccessibilityService?>()
            ?.getAnimationDuration(context, normalDuration) ??
        (MediaQuery.of(context).disableAnimations
            ? Duration.zero
            : normalDuration);
    // Do not restore search focus (and the keyboard) on return.
    _focusNode.unfocus();
    final onOpenViewer = widget.onOpenViewer;
    if (onOpenViewer != null) {
      onOpenViewer(duration, catalogFamily);
      return;
    }
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: controller),
          ],
          child: FractalViewerScreen(
            catalogFamily: catalogFamily,
            restoreViewerSession: false,
          ),
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curvedAnimation = CurvedAnimation(
            parent: animation,
            curve: AppAnimations.defaultCurve,
          );
          return FadeTransition(
            opacity: curvedAnimation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.05),
                end: Offset.zero,
              ).animate(curvedAnimation),
              child: child,
            ),
          );
        },
        transitionDuration: duration,
        // Preserve PageRouteBuilder's normal return duration.
        reverseTransitionDuration: duration == Duration.zero
            ? Duration.zero
            : const Duration(milliseconds: 300),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Flat list item type for lazy list view rendering
// ---------------------------------------------------------------------------

enum _ListItemType { header, card, spacing }

class _ListItem {
  final _ListItemType type;
  final CatalogEntry? entry;
  final String? title;
  final int? count;
  final bool startHere;

  const _ListItem._({
    required this.type,
    this.entry,
    this.title,
    this.count,
    this.startHere = false,
  });

  factory _ListItem.header(String title, int count) =>
      _ListItem._(type: _ListItemType.header, title: title, count: count);

  factory _ListItem.card(CatalogEntry entry, {required bool startHere}) =>
      _ListItem._(type: _ListItemType.card, entry: entry, startHere: startHere);

  factory _ListItem.spacing() => _ListItem._(type: _ListItemType.spacing);

  bool get isHeader => type == _ListItemType.header;
  bool get isSpacing => type == _ListItemType.spacing;
}
