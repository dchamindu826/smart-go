import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/sample_data.dart';
import '../services/smart_search.dart';
import '../services/trips.dart';
import '../theme.dart';

/// What the place picker returns.
sealed class PlaceChoice {
  const PlaceChoice();
}

class ChoseWhere extends PlaceChoice {
  const ChoseWhere(this.where);
  final Where where;
}

class ChoseAnywhere extends PlaceChoice {
  const ChoseAnywhere();
}

class ChoseMyLocation extends PlaceChoice {
  const ChoseMyLocation();
}

/// Bottom sheet to pick a district, town or station, in English or Sinhala.
Future<PlaceChoice?> showPlacePicker(BuildContext context, {required String title, bool allowAnywhere = false}) {
  return showModalBottomSheet<PlaceChoice>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.88,
      child: _PlacePicker(title: title, allowAnywhere: allowAnywhere),
    ),
  );
}

class _PlacePicker extends StatefulWidget {
  const _PlacePicker({required this.title, required this.allowAnywhere});

  final String title;
  final bool allowAnywhere;

  @override
  State<_PlacePicker> createState() => _PlacePickerState();
}

class _PlacePickerState extends State<_PlacePicker> {
  final _field = TextEditingController();

  @override
  void initState() {
    super.initState();
    _field.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    final si = s.isSi;
    final p = Palette.of(context);
    final q = _field.text.trim();

    final List<District> foundDistricts;
    final List<Place> foundPlaces;
    if (q.isEmpty) {
      foundDistricts = districts;
      foundPlaces = places;
    } else {
      final ds = [for (final d in districts) (d, nameMatch(q, d.name))]..removeWhere((e) => e.$2 <= 0);
      ds.sort((a, b) => b.$2.compareTo(a.$2));
      final ps = [for (final pl in places) (pl, nameMatch(q, pl.name))]..removeWhere((e) => e.$2 <= 0);
      ps.sort((a, b) => b.$2.compareTo(a.$2));
      foundDistricts = [for (final d in ds) d.$1];
      foundPlaces = [for (final pl in ps) pl.$1];
    }

    Widget header(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
          child: Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.ink3)),
        );

    Widget tile({required IconData icon, required Color color, required String title, String? sub, required VoidCallback onTap}) =>
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 22),
          ),
          title: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          subtitle: sub == null ? null : Text(sub, style: TextStyle(color: p.ink3, fontSize: 13)),
          onTap: onTap,
        );

    void pick(PlaceChoice c) => Navigator.of(context).pop(c);

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(widget.title, style: headingStyle(s.lang, size: 20)),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: TextField(
          controller: _field,
          autofocus: true,
          textInputAction: TextInputAction.search,
          style: const TextStyle(fontSize: 16),
          decoration: InputDecoration(
            hintText: s.t('searchPlace'),
            prefixIcon: Icon(Icons.search_rounded, color: p.brandText),
            suffixIcon: q.isEmpty
                ? null
                : IconButton(tooltip: s.t('clear'), onPressed: _field.clear, icon: const Icon(Icons.close_rounded)),
            filled: true,
            fillColor: p.card,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
          ),
        ),
      ),
      Expanded(
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            if (q.isEmpty) ...[
              const SizedBox(height: 8),
              tile(
                icon: Icons.my_location_rounded,
                color: Brand.blue,
                title: s.t('useMyLocation'),
                onTap: () => pick(const ChoseMyLocation()),
              ),
              if (widget.allowAnywhere)
                tile(
                  icon: Icons.all_inclusive_rounded,
                  color: Brand.purple,
                  title: s.t('anyPlace'),
                  sub: s.t('anyPlaceSub'),
                  onTap: () => pick(const ChoseAnywhere()),
                ),
            ],
            if (foundDistricts.isNotEmpty) header(s.t('districts')),
            for (final d in foundDistricts)
              tile(
                icon: Icons.map_outlined,
                color: Brand.navy,
                title: d.name.of(si),
                sub: s.t('districtSub'),
                onTap: () => pick(ChoseWhere(Where.district(d.id))),
              ),
            if (foundPlaces.isNotEmpty) header(s.t('townsStations')),
            for (final pl in foundPlaces)
              tile(
                icon: pl.station ? Icons.train_rounded : Icons.place_outlined,
                color: pl.station ? Brand.purple : Brand.blue,
                title: pl.name.of(si),
                sub: districtById(pl.district).name.of(si),
                onTap: () => pick(ChoseWhere(Where.place(pl.id))),
              ),
            if (q.isNotEmpty && foundDistricts.isEmpty && foundPlaces.isEmpty)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Text(s.t('noResults'), textAlign: TextAlign.center, style: TextStyle(color: p.ink2)),
              ),
          ],
        ),
      ),
    ]);
  }
}
