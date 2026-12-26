import 'package:flutter/material.dart';

import '../../core/localization/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../services/location/yemen_location_service.dart';

/// Reusable offline-first hierarchical Yemen location selector shared by
/// My Farms (`my_farms_page.dart`) and My Account (`my_account_page.dart`).
///
/// Behavior:
/// - First picker lists all 22 Yemen governorates (including Amanat Al-Asimah)
///   with live Arabic/English search.
/// - Second picker lists ONLY the official districts belonging to the selected
///   governorate (333 total across Yemen) with live Arabic/English search.
/// - Changing the governorate automatically clears the selected district.
/// - Preserves legacy saved free-text labels if they don't match an official
///   entry, without silently reassigning or wiping existing data.
class YemenLocationPicker extends StatefulWidget {
  const YemenLocationPicker({
    super.key,
    required this.initialGovernorate,
    required this.initialDistrict,
    required this.onChanged,
    this.isRequired = false,
    this.locationService,
    this.governorateFieldKey = const Key('yemen_governorate_picker'),
    this.districtFieldKey = const Key('yemen_district_picker'),
  });

  final String initialGovernorate;
  final String initialDistrict;
  final void Function(
    YemenGovernorate? governorate,
    YemenDistrict? district,
  ) onChanged;
  final bool isRequired;
  final YemenLocationService? locationService;
  final Key governorateFieldKey;
  final Key districtFieldKey;

  @override
  State<YemenLocationPicker> createState() => _YemenLocationPickerState();
}

class _YemenLocationPickerState extends State<YemenLocationPicker> {
  YemenLocationService? _service;
  YemenGovernorate? _selectedGov;
  YemenDistrict? _selectedDist;
  bool _loadFailed = false;
  bool _hasUnmatchedLegacyGov = false;
  bool _hasUnmatchedLegacyDist = false;

  @override
  void initState() {
    super.initState();
    if (widget.locationService != null) {
      _applyService(widget.locationService!);
    } else {
      _loadAsset();
    }
  }

  Future<void> _loadAsset() async {
    try {
      final svc = await YemenLocationService.load();
      if (!mounted) return;
      setState(() => _applyService(svc));
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadFailed = true);
    }
  }

  void _applyService(YemenLocationService svc) {
    _service = svc;
    final matchedGov = svc.findGovernorateByName(widget.initialGovernorate);
    _selectedGov = matchedGov;
    _hasUnmatchedLegacyGov =
        widget.initialGovernorate.trim().isNotEmpty && matchedGov == null;

    final matchedDist = svc.findDistrictByName(
      governorateId: matchedGov?.id,
      rawName: widget.initialDistrict,
    );
    _selectedDist = matchedDist;
    _hasUnmatchedLegacyDist =
        widget.initialDistrict.trim().isNotEmpty && matchedDist == null;
  }

  Future<void> _openGovernorateSheet() async {
    final svc = _service;
    if (svc == null) return;
    final strings = AppStrings.of(context);
    final chosen = await _showSearchablePickerSheet<YemenGovernorate>(
      context: context,
      title: strings.selectGovernorateTitle,
      searchHint: strings.searchGovernorateHint,
      items: svc.governorates,
      selectedId: _selectedGov?.id,
      idOf: (g) => g.id,
      labelOf: (g) => g.displayName(strings.isAr),
      secondaryLabelOf: (g) => g.displayName(!strings.isAr),
      filter: (query) => svc.searchGovernorates(query),
      emptyText: strings.noMatchingResults,
      listKeyPrefix: 'gov_option',
    );
    if (chosen == null || !mounted) return;
    if (chosen.id == _selectedGov?.id) return;

    setState(() {
      _selectedGov = chosen;
      _selectedDist = null; // Changing governorate MUST clear district.
      _hasUnmatchedLegacyGov = false;
      _hasUnmatchedLegacyDist = false;
    });
    widget.onChanged(chosen, null);
  }

  Future<void> _openDistrictSheet() async {
    final svc = _service;
    final gov = _selectedGov;
    if (svc == null || gov == null) return;
    final strings = AppStrings.of(context);
    final chosen = await _showSearchablePickerSheet<YemenDistrict>(
      context: context,
      title:
          '${strings.selectDistrictTitle} — ${gov.displayName(strings.isAr)}',
      searchHint: strings.searchDistrictHint,
      items: svc.districtsForGovernorate(gov.id),
      selectedId: _selectedDist?.id,
      idOf: (d) => d.id,
      labelOf: (d) => d.displayName(strings.isAr),
      secondaryLabelOf: (d) => d.displayName(!strings.isAr),
      filter: (query) =>
          svc.searchDistricts(governorateId: gov.id, query: query),
      emptyText: strings.noMatchingResults,
      listKeyPrefix: 'dist_option',
    );
    if (chosen == null || !mounted) return;

    setState(() {
      _selectedDist = chosen;
      _hasUnmatchedLegacyDist = false;
    });
    widget.onChanged(_selectedGov, chosen);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;
    final fillColor = isDark
        ? AppColors.onSurface
        : AppColors.surfaceContainerLow;
    final borderColor = isDark
        ? AppColors.onSurfaceVariant
        : AppColors.outlineVariant.withValues(alpha: 0.7);

    if (_loadFailed) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.errorSoftBackground,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          strings.locationDatasetLoadError,
          style: AppTextStyles.bodySm.copyWith(color: AppColors.error),
        ),
      );
    }

    final isLoading = _service == null;
    final reqStar = widget.isRequired ? ' *' : '';

    final govLabel = _selectedGov != null
        ? _selectedGov!.displayName(strings.isAr)
        : (_hasUnmatchedLegacyGov
              ? widget.initialGovernorate.trim()
              : strings.selectGovernorateHint);
    final govIsPlaceholder = _selectedGov == null && !_hasUnmatchedLegacyGov;

    final distLabel = _selectedDist != null
        ? _selectedDist!.displayName(strings.isAr)
        : (_hasUnmatchedLegacyDist
              ? widget.initialDistrict.trim()
              : (_selectedGov == null
                    ? strings.selectGovernorateFirstHint
                    : strings.selectDistrictHint));
    final distIsPlaceholder = _selectedDist == null && !_hasUnmatchedLegacyDist;

    final distCount = _selectedGov != null && _service != null
        ? _service!.districtsForGovernorate(_selectedGov!.id).length
        : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${strings.governorateLabel}$reqStar',
          style: AppTextStyles.labelMd.copyWith(
            color: textColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          key: widget.governorateFieldKey,
          borderRadius: BorderRadius.circular(12),
          onTap: isLoading ? null : _openGovernorateSheet,
          child: InputDecorator(
            decoration: InputDecoration(
              filled: true,
              fillColor: fillColor,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 13,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: borderColor),
              ),
              suffixIcon: isLoading
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : Icon(Icons.keyboard_arrow_down_rounded, color: subColor),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.location_city_outlined,
                  size: 18,
                  color: govIsPlaceholder
                      ? subColor
                      : AppColors.primaryContainer,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    govLabel,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodyMd.copyWith(
                      color: govIsPlaceholder ? subColor : textColor,
                      fontWeight: govIsPlaceholder
                          ? FontWeight.w400
                          : FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_hasUnmatchedLegacyGov) ...[
          const SizedBox(height: 4),
          Text(
            strings.legacyLocationUnmatchedHint,
            style: AppTextStyles.labelSm.copyWith(
              color: AppColors.secondary,
              fontSize: 11,
            ),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                '${strings.districtLabel}$reqStar',
                style: AppTextStyles.labelMd.copyWith(
                  color: textColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (_selectedGov != null)
              Text(
                strings.isAr
                    ? AppStrings.tr('$distCount مديرية')
                    : '$distCount districts',
                style: AppTextStyles.labelSm.copyWith(
                  color: subColor,
                  fontSize: 11,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        InkWell(
          key: widget.districtFieldKey,
          borderRadius: BorderRadius.circular(12),
          onTap: (isLoading || _selectedGov == null) ? null : _openDistrictSheet,
          child: InputDecorator(
            decoration: InputDecoration(
              filled: true,
              fillColor: _selectedGov == null
                  ? fillColor.withValues(alpha: 0.6)
                  : fillColor,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 13,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: borderColor),
              ),
              suffixIcon: Icon(
                Icons.keyboard_arrow_down_rounded,
                color: _selectedGov == null
                    ? subColor.withValues(alpha: 0.45)
                    : subColor,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.place_outlined,
                  size: 18,
                  color: distIsPlaceholder
                      ? subColor
                      : AppColors.primaryContainer,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    distLabel,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodyMd.copyWith(
                      color: distIsPlaceholder ? subColor : textColor,
                      fontWeight: distIsPlaceholder
                          ? FontWeight.w400
                          : FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

Future<T?> _showSearchablePickerSheet<T>({
  required BuildContext context,
  required String title,
  required String searchHint,
  required List<T> items,
  required int? selectedId,
  required int Function(T) idOf,
  required String Function(T) labelOf,
  required String Function(T) secondaryLabelOf,
  required List<T> Function(String query) filter,
  required String emptyText,
  required String listKeyPrefix,
}) async {
  final strings = AppStrings.of(context);
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final bgColor = isDark
      ? AppColors.inverseSurface
      : AppColors.surfaceContainerLowest;
  final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
  final subColor = isDark
      ? AppColors.outlineVariant
      : AppColors.onSurfaceVariant;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: bgColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      return _SearchablePickerSheet<T>(
        title: title,
        searchHint: searchHint,
        items: items,
        selectedId: selectedId,
        idOf: idOf,
        labelOf: labelOf,
        secondaryLabelOf: secondaryLabelOf,
        filter: filter,
        emptyText: emptyText,
        listKeyPrefix: listKeyPrefix,
        strings: strings,
        textColor: textColor,
        subColor: subColor,
      );
    },
  );
}

class _SearchablePickerSheet<T> extends StatefulWidget {
  const _SearchablePickerSheet({
    required this.title,
    required this.searchHint,
    required this.items,
    required this.selectedId,
    required this.idOf,
    required this.labelOf,
    required this.secondaryLabelOf,
    required this.filter,
    required this.emptyText,
    required this.listKeyPrefix,
    required this.strings,
    required this.textColor,
    required this.subColor,
  });

  final String title;
  final String searchHint;
  final List<T> items;
  final int? selectedId;
  final int Function(T) idOf;
  final String Function(T) labelOf;
  final String Function(T) secondaryLabelOf;
  final List<T> Function(String query) filter;
  final String emptyText;
  final String listKeyPrefix;
  final AppStrings strings;
  final Color textColor;
  final Color subColor;

  @override
  State<_SearchablePickerSheet<T>> createState() =>
      _SearchablePickerSheetState<T>();
}

class _SearchablePickerSheetState<T> extends State<_SearchablePickerSheet<T>> {
  final TextEditingController _searchCtrl = TextEditingController();
  late List<T> _filtered;

  @override
  void initState() {
    super.initState();
    _filtered = widget.items;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.78;
    return Directionality(
      textDirection: widget.strings.textDirection,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 14,
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: AppTextStyles.headlineSm.copyWith(
                        color: widget.textColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: widget.strings.closeLabel,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, color: widget.subColor),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                key: Key('${widget.listKeyPrefix}_search_field'),
                controller: _searchCtrl,
                onChanged: (q) {
                  setState(() {
                    _filtered = widget.filter(q);
                  });
                },
                decoration: InputDecoration(
                  hintText: widget.searchHint,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchCtrl.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {
                              _filtered = widget.filter('');
                            });
                          },
                        ),
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: _filtered.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            widget.emptyText,
                            style: AppTextStyles.bodyMd.copyWith(
                              color: widget.subColor,
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: _filtered.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final item = _filtered[index];
                          final isSelected =
                              widget.idOf(item) == widget.selectedId;
                          return ListTile(
                            key: Key(
                              '${widget.listKeyPrefix}_${widget.idOf(item)}',
                            ),
                            dense: true,
                            title: Text(
                              widget.labelOf(item),
                              style: AppTextStyles.bodyMd.copyWith(
                                color: isSelected
                                    ? AppColors.primaryContainer
                                    : widget.textColor,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                            subtitle: Text(
                              widget.secondaryLabelOf(item),
                              style: AppTextStyles.labelSm.copyWith(
                                color: widget.subColor,
                              ),
                            ),
                            trailing: isSelected
                                ? const Icon(
                                    Icons.check_circle,
                                    color: AppColors.primaryContainer,
                                  )
                                : null,
                            onTap: () => Navigator.of(context).pop(item),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
