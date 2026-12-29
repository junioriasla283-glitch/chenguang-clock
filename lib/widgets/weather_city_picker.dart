import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/weather_city.dart';
import '../services/weather_city_repository.dart';

/// 全球天气城市选择器：支持内置常用城市、在线全球城市搜索，以及直接按城市名查询。
class WeatherCityPickerDialog extends StatefulWidget {
  final String selectedName;

  const WeatherCityPickerDialog({super.key, required this.selectedName});

  static Future<WeatherCity?> show(
    BuildContext context, {
    required String selectedName,
  }) {
    return showDialog<WeatherCity>(
      context: context,
      builder: (_) => WeatherCityPickerDialog(selectedName: selectedName),
    );
  }

  @override
  State<WeatherCityPickerDialog> createState() =>
      _WeatherCityPickerDialogState();
}

class _WeatherCityPickerDialogState extends State<WeatherCityPickerDialog> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  List<WeatherCity> _online = const <WeatherCity>[];
  bool _searching = false;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    final q = value.trim();
    _debounce?.cancel();
    setState(() {
      _query = q;
      if (q.isEmpty) {
        _online = const <WeatherCity>[];
        _searching = false;
      } else {
        _searching = true;
      }
    });
    if (q.isEmpty) return;
    _debounce = Timer(const Duration(milliseconds: 420), () async {
      final results = await WeatherCityRepository.searchOnline(q);
      if (!mounted || _query != q) return;
      setState(() {
        _online = results;
        _searching = false;
      });
    });
  }

  void _select(WeatherCity city) => Navigator.of(context).pop(city);

  Widget _cityTile(WeatherCity city) {
    final selected = city.name == widget.selectedName;
    return ListTile(
      dense: true,
      leading: Icon(
        selected ? Icons.check_circle_rounded : Icons.location_city_outlined,
        size: 20,
        color: selected ? const Color(0xFF38BDF8) : null,
      ),
      title: Text(city.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: city.region.isEmpty
          ? null
          : Text(
              city.region,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
      trailing: city.hasCoords
          ? null
          : Text(AppStrings.of(context).t('pk_by_name'), style: TextStyle(fontSize: 11)),
      onTap: () => _select(city),
    );
  }

  List<WeatherCity> _mergeResults() {
    final merged = <WeatherCity>[];
    final seen = <String>{};
    for (final city in [
      ...WeatherCityRepository.searchLocal(_query),
      ..._online,
    ]) {
      final key = city.hasCoords
          ? '${city.name}|${city.lat.toStringAsFixed(2)}|${city.lon.toStringAsFixed(2)}'
          : '${city.name}|name';
      if (seen.add(key)) merged.add(city);
    }
    return merged;
  }

  Widget _buildResults() {
    if (_query.isEmpty) {
      return ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Text(
              AppStrings.of(context).t('pk_hot_cities'),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          ...kPresetCities.take(30).map(_cityTile),
          Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 20),
            child: Text(
              AppStrings.of(context).t('pk_global_hint'),
              style: TextStyle(fontSize: 12, height: 1.4),
            ),
          ),
        ],
      );
    }

    final results = _mergeResults();
    return ListView(
      shrinkWrap: true,
      children: [
        if (results.isEmpty && !_searching)
          Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Text(
              AppStrings.of(context).t('pk_no_match'),
              style: TextStyle(fontSize: 12),
            ),
          ),
        ...results.map(_cityTile),
        if (_searching)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
        ListTile(
          dense: true,
          leading: const Icon(Icons.travel_explore_rounded, size: 20),
          title: Text(AppStrings.of(context).t('pk_query_by_name', <String, String>{'q': _query}), maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            AppStrings.of(context).t('pk_query_by_name_sub'),
            style: TextStyle(fontSize: 12),
          ),
          onTap: () => _select(WeatherCity.byName(_query)),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.78;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 520, maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 8, 4),
              child: Row(
                children: [
                  const Icon(Icons.public_rounded, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      AppStrings.of(context).t('pk_title'),
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                  ),
                  IconButton(
                    tooltip: AppStrings.of(context).t('pk_close'),
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: TextField(
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  hintText: AppStrings.of(context).t('pk_search_hint'),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () {
                            _controller.clear();
                            _onQueryChanged('');
                          },
                        ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onChanged: _onQueryChanged,
              ),
            ),
            const Divider(height: 1),
            Flexible(child: _buildResults()),
          ],
        ),
      ),
    );
  }
}
