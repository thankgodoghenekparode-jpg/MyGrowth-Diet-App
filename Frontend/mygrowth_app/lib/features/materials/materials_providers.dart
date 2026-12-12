import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/config/app_config.dart';
import '../../core/models/material_models.dart';
import '../../core/network/api_client.dart';
import '../../core/network/provider_cache.dart';
import '../../core/widgets/pagination.dart';
import '../programme/programme_providers.dart';

/// Search / filter / sort state for the Study Materials library.
class MaterialsFilters {
  const MaterialsFilters({
    this.search = '',
    this.category,
    this.month,
    this.sort = 'newest',
    this.page = 1,
  });

  final String search;
  final String? category;
  final int? month;
  final String sort; // newest | title
  final int page;

  MaterialsFilters copyWith({
    String? search,
    bool clearCategory = false,
    String? category,
    bool clearMonth = false,
    int? month,
    String? sort,
    int? page,
  }) {
    return MaterialsFilters(
      search: search ?? this.search,
      category: clearCategory ? null : (category ?? this.category),
      month: clearMonth ? null : (month ?? this.month),
      sort: sort ?? this.sort,
      page: page ?? this.page,
    );
  }
}

class MaterialsFiltersNotifier extends Notifier<MaterialsFilters> {
  @override
  MaterialsFilters build() => const MaterialsFilters();

  void setSearch(String value) =>
      state = state.copyWith(search: value, page: 1);

  void setCategory(String? value) => value == null
      ? state = state.copyWith(clearCategory: true, page: 1)
      : state = state.copyWith(category: value, page: 1);

  void setMonth(int? value) => value == null
      ? state = state.copyWith(clearMonth: true, page: 1)
      : state = state.copyWith(month: value, page: 1);

  void setSort(String value) => state = state.copyWith(sort: value, page: 1);

  void goToPage(int page) => state = state.copyWith(page: page);

  void reset() => state = const MaterialsFilters();
}

final materialsFiltersProvider =
    NotifierProvider<MaterialsFiltersNotifier, MaterialsFilters>(
  MaterialsFiltersNotifier.new,
);

/// Sensible default categories; the UI also surfaces any extra categories
/// the API returns on the current page.
const defaultMaterialCategories = <String>[
  'PDF',
  'AUDIO',
  'VIDEO',
  'STUDY_NOTES',
  'LITERATURE',
  'PRAYER_GUIDE',
  'SCRIPTURE_LINK',
  'CONFESSION',
  'OTHER',
];

/// The library page. [saved] is true for the "My Reading List" tab.
final materialsListProvider = FutureProvider.autoDispose
    .family<PagedResult<MaterialItem>, bool>(
  (ref, saved) async {
    keepProviderAliveFor(ref);
    ref.watch(authControllerProvider.select((state) => state.user?.id));
    final filters = ref.watch(materialsFiltersProvider);
    final client = ref.watch(apiClientProvider);
    final data = await client.get('/materials', query: {
      'page': '${filters.page}',
      'pageSize': '20',
      if (filters.search.trim().isNotEmpty)
        'search': filters.search.trim(),
      if (filters.category != null) 'category': filters.category!,
      if (filters.month != null) 'month': '${filters.month}',
      'sort': filters.sort,
      if (saved) 'saved': 'true',
    });
    return _parsePaged(data);
  },
);

/// Resources assigned in published monthly plans, surfaced without requiring
/// admins to create a separate library record for every entry.
final programmeLibraryResourcesProvider =
    FutureProvider.autoDispose<List<MaterialItem>>((ref) async {
  final programme = await ref.watch(currentProgrammeProvider.future);
  if (programme == null) return const [];

  final plans = await ref.watch(monthlyPlansProvider(programme.year).future);
  final items = <MaterialItem>[];
  var index = 0;
  String nextId() => 'programme-resource-${programme.year}-${index++}';
  const monthNames = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  for (final plan in plans) {
    final period = '${monthNames[plan.month - 1]} ${programme.year}';
    final theme = plan.theme?.trim();
    final themeText = theme == null || theme.isEmpty ? period : theme;
    final lines = plan.literatureList
        ?.split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty) ??
        const <String>[];
    for (final line in lines) {
      final parts = line.split(RegExp(r'\s+[—–]\s+'));
      final title = parts.first.trim();
      if (title.isEmpty) continue;
      final author = parts.length > 1
          ? parts.skip(1).join(' — ').trim()
          : null;
      final januaryUrl = programme.year == 2027 && plan.month == 1
          ? switch (title.toLowerCase()) {
              'plans, purposes & pursuits' =>
                '${AppConfig.libraryContentBaseUrl}/2027-01/plans-purposes-pursuits.pdf',
              'atomic habits' =>
                '${AppConfig.libraryContentBaseUrl}/2027-01/atomic-habits.epub',
              _ => null,
            }
          : null;
      items.add(
        MaterialItem(
          id: nextId(),
          title: title,
          category: 'LITERATURE',
          description: 'Assigned reading for $themeText.',
          author: author,
          externalUrl: januaryUrl,
          month: plan.month,
          year: programme.year,
          isAssignedProgrammeResource: true,
        ),
      );
    }

    final audioLines = plan.audioMessageList
            ?.split(RegExp(r'\r?\n'))
            .map((line) => line.trim())
            .where((line) => line.isNotEmpty) ??
        const <String>[];
    for (final line in audioLines) {
      final title = programme.year == 2027 && plan.month == 1
          ? line.replaceAll(RegExp(r'\s+by\s+.*$', caseSensitive: false), '').trim()
          : line;
      items.add(MaterialItem(
        id: nextId(),
        title: title,
        category: 'AUDIO',
        description: 'Audio message assigned for $themeText.',
        author: line.contains(' by ') ? line.split(' by ').last.trim() : null,
        month: plan.month,
        year: programme.year,
        isAssignedProgrammeResource: true,
      ));
    }

    void addText(String? value, String title, String category) {
      final content = value?.trim();
      if (content == null || content.isEmpty) return;
      items.add(MaterialItem(
        id: nextId(),
        title: title,
        category: category,
        description: content,
        month: plan.month,
        year: programme.year,
        isAssignedProgrammeResource: true,
      ));
    }

    addText(plan.confession, '$period Confession', 'CONFESSION');
    addText(plan.bibleReadingGuidance, '$period Bible Reading', 'SCRIPTURE_LINK');
    addText(plan.prayerFocus, '$period Prayer Focus', 'PRAYER_GUIDE');
    addText(plan.fastingGuidance, '$period Fasting Guide', 'PRAYER_GUIDE');
    addText(
      plan.reflectionQuestions.isEmpty
          ? null
          : plan.reflectionQuestions.map((q) => '• $q').join('\n'),
      '$period Reflection Questions',
      'STUDY_NOTES',
    );
    addText(plan.goalsGuidance, '$period Goals Guide', 'STUDY_NOTES');
  }
  return items;
});

/// A single material for the detail screen.
final materialDetailProvider =
    FutureProvider.autoDispose.family<MaterialItem?, String>(
  (ref, id) async {
    if (id.startsWith('programme-resource-')) {
      final items = await ref.watch(programmeLibraryResourcesProvider.future);
      for (final item in items) {
        if (item.id == id) return item;
      }
      return null;
    }
    final client = ref.watch(apiClientProvider);
    final data = await client.get('/materials/$id');
    if (data is Map<String, dynamic>) return MaterialItem.fromJson(data);
    return null;
  },
);

/// Tolerant parser: the envelope may arrive intact or already unwrapped to
/// a bare list by [ApiClient].
PagedResult<MaterialItem> _parsePaged(dynamic data) {
  if (data is List) {
    return PagedResult.fromList(data, MaterialItem.fromJson);
  }
  if (data is Map<String, dynamic>) {
    return PagedResult.fromJson(data, MaterialItem.fromJson);
  }
  return const PagedResult(
    items: [],
    page: 1,
    pageSize: 0,
    total: 0,
    totalPages: 1,
  );
}
