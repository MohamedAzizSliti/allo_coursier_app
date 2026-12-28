import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/api_client.dart';
import '../services/places_api_service.dart';
import '../theme/app_theme.dart';

/// A ville from the référentiel, with labels stored on the order row.
class PickedVille {
  const PickedVille({
    required this.categoryId,
    required this.villeId,
    required this.gouvernorat,
    required this.ville,
    required this.tarif,
    this.weekdays = const [],
  });

  final String categoryId;
  final String villeId;
  final String gouvernorat;
  final String ville;
  /// Delivery base fee from référentiel (`GouvernoratPlace.tarif`).
  final double tarif;
  /// ISO weekdays 1=Mon…7=Sun from the gouvernorat category (web `place.weekdays`).
  final List<int> weekdays;
}

/// Gouvernorat → searchable ville, same flow as web `VillePicker`.
class VillePicker extends StatefulWidget {
  const VillePicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.errorText,
    this.api,
  });

  final PickedVille? value;
  final ValueChanged<PickedVille?> onChanged;
  final String? errorText;
  final PlacesApiService? api;

  @override
  State<VillePicker> createState() => _VillePickerState();
}

class _VillePickerState extends State<VillePicker> {
  late final PlacesApiService _api = widget.api ?? PlacesApiService();
  final _searchController = TextEditingController();
  final _villeFocus = FocusNode();

  List<GouvernoratPlace> _gouvernorats = [];
  List<SecteurPlace> _secteurs = [];
  List<VillePlace> _villes = [];
  VillePlace? _picked;
  int _villeTotal = 0;

  String? _categoryId;
  bool _loadingGov = true;
  bool _loadingVilles = false;
  bool _listOpen = false;
  String? _loadError;
  int _villesRequestId = 0;

  @override
  void initState() {
    super.initState();
    final seed = widget.value;
    if (seed != null) {
      _categoryId = seed.categoryId;
      if (seed.villeId.isNotEmpty) {
        _picked = VillePlace(
          id: seed.villeId,
          name: seed.ville,
          categoryId: seed.categoryId,
        );
        _searchController.text = seed.ville;
      }
    }
    _loadCatalog();
  }

  @override
  void didUpdateWidget(covariant VillePicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Parent only stores a full PickedVille. null means "no ville yet", not
    // "clear gouvernorat" — except after a full reset of the same category
    // (e.g. form submit). Changing gouvernorat calls onChanged(null) while
    // _categoryId is already the new id; wiping it left the progress bar stuck.
    final next = widget.value;
    final prev = oldWidget.value;
    if (next == null && prev != null) {
      setState(() {
        _picked = null;
        _searchController.clear();
        _listOpen = false;
        if (_categoryId == prev.categoryId) {
          _categoryId = null;
          _villes = [];
          _villeTotal = 0;
          _loadingVilles = false;
        }
      });
      return;
    }
    if (next != null &&
        (next.categoryId != prev?.categoryId ||
            next.villeId != prev?.villeId ||
            next.categoryId != _categoryId ||
            next.villeId != (_picked?.id ?? ''))) {
      _applyExternalValue(next);
    }
  }

  void _applyExternalValue(PickedVille place) {
    setState(() {
      _categoryId = place.categoryId.isEmpty ? null : place.categoryId;
      if (place.villeId.isEmpty) {
        _picked = null;
        if (_searchController.text.trim().isEmpty && place.ville.isNotEmpty) {
          _searchController.text = place.ville;
        }
      } else {
        _picked = VillePlace(
          id: place.villeId,
          name: place.ville,
          categoryId: place.categoryId,
        );
        _searchController.text = place.ville;
        _listOpen = false;
      }
    });
    if (!_loadingGov && _categoryId != null && _categoryId!.isNotEmpty) {
      unawaited(_loadVilles());
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _villeFocus.dispose();
    super.dispose();
  }

  Future<void> _loadCatalog() async {
    setState(() {
      _loadingGov = true;
      _loadError = null;
    });
    try {
      // Secteurs are optional labels — don't block gouvernorat/ville pick.
      final secteursFuture = _api.listSecteurs().catchError((_) => <SecteurPlace>[]);
      final all = await _api.listGouvernorats();
      final secteurs = await secteursFuture;
      if (!mounted) return;
      setState(() {
        _gouvernorats = all.where((g) => g.active).toList()
          ..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
        _secteurs = secteurs;
        _loadingGov = false;
      });
      final seed = widget.value;
      if (seed != null && seed.categoryId.isNotEmpty) {
        _applyExternalValue(seed);
      } else if (_categoryId != null && _categoryId!.isNotEmpty) {
        await _loadVilles();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingGov = false;
        _loadError = e is AlloException
            ? e.message
            : context.s.cannotLoadReference;
      });
    }
  }

  Future<void> _loadVilles() async {
    final categoryId = _categoryId;
    if (categoryId == null || categoryId.isEmpty) {
      setState(() {
        _villes = [];
        _villeTotal = 0;
        _loadingVilles = false;
      });
      return;
    }

    final requestId = ++_villesRequestId;
    setState(() => _loadingVilles = true);
    try {
      final page = await _api.listAllVilles(categoryId: categoryId);
      if (!mounted) return;
      if (requestId != _villesRequestId) return;
      if (categoryId != _categoryId) {
        setState(() => _loadingVilles = false);
        return;
      }
      setState(() {
        _villes = page.rows;
        _villeTotal = page.total;
        _loadingVilles = false;
        _loadError = null;
      });
    } catch (_) {
      if (!mounted || requestId != _villesRequestId) return;
      setState(() {
        _villes = [];
        _villeTotal = 0;
        _loadingVilles = false;
        _loadError = context.s.cannotLoadReference;
      });
    }
  }

  String get _filterQuery {
    final text = _searchController.text.trim();
    if (_picked != null && text == _picked!.name) return '';
    return text.toLowerCase();
  }

  List<VillePlace> get _filtered {
    final q = _filterQuery;
    if (q.isEmpty) return _villes;
    return [
      for (final ville in _villes)
        if (ville.name.toLowerCase().contains(q)) ville,
    ];
  }

  void _onCategoryChanged(String? id) {
    setState(() {
      _categoryId = id;
      _picked = null;
      _searchController.clear();
      _villes = [];
      _villeTotal = 0;
      _loadError = null;
      _listOpen = false;
    });
    widget.onChanged(null);
    if (id != null && id.isNotEmpty) _loadVilles();
  }

  PickedVille? _categoryOnlyPlace() {
    final category = _gouvernorats.where((g) => g.id == _categoryId).firstOrNull;
    if (category == null) return null;
    return PickedVille(
      categoryId: category.id,
      villeId: '',
      gouvernorat: category.label,
      ville: '',
      tarif: category.tarif,
      weekdays: List<int>.from(category.weekdays),
    );
  }

  void _onVilleTyped(String text) {
    final hadPick = _picked != null && text.trim() != _picked!.name;
    setState(() {
      _listOpen = true;
      if (hadPick) _picked = null;
    });
    if (hadPick) widget.onChanged(_categoryOnlyPlace());
  }

  void _pickVille(VillePlace ville) {
    final category = _gouvernorats.where((g) => g.id == _categoryId).firstOrNull;
    if (category == null) return;
    setState(() {
      _picked = ville;
      _searchController.text = ville.name;
      _listOpen = false;
    });
    _villeFocus.unfocus();
    widget.onChanged(
      PickedVille(
        categoryId: category.id,
        villeId: ville.id,
        gouvernorat: category.label,
        ville: ville.name,
        tarif: category.tarif,
        weekdays: List<int>.from(category.weekdays),
      ),
    );
  }

  String? _secteurName(VillePlace? ville) {
    final id = ville?.secteurId;
    if (id == null || id.isEmpty) return null;
    return _secteurs.where((s) => s.id == id).map((s) => s.name).firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    if (_loadingGov) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_loadError != null && _gouvernorats.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_loadError!, style: const TextStyle(color: AppColors.error)),
          TextButton(onPressed: _loadCatalog, child: Text(s.retry)),
        ],
      );
    }

    final hidden = (_villeTotal - _villes.length).clamp(0, 1 << 30);
    final secteur = _secteurName(_picked);
    final detail = _picked == null
        ? null
        : [
            if (secteur != null) '${s.secteursTab} $secteur' else s.noSecteur,
            if (_picked!.ordre != null) '#${_picked!.ordre}',
          ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          key: ValueKey('gov-$_categoryId'),
          isExpanded: true,
          initialValue: _categoryId,
          decoration: InputDecoration(
            labelText: s.governorate,
            prefixIcon: const Icon(Icons.map_outlined),
          ),
          items: [
            for (final g in _gouvernorats)
              DropdownMenuItem(value: g.id, child: Text(g.label)),
          ],
          onChanged: _onCategoryChanged,
          validator: (_) => _categoryId == null || _categoryId!.isEmpty
              ? (widget.errorText ?? s.requiredField)
              : null,
        ),
        const SizedBox(height: 12),
        TapRegion(
          onTapOutside: (_) {
            if (_listOpen) setState(() => _listOpen = false);
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _searchController,
                focusNode: _villeFocus,
                enabled: _categoryId != null && _categoryId!.isNotEmpty,
                scrollPadding: const EdgeInsets.only(bottom: 260),
                decoration: InputDecoration(
                  labelText: s.city,
                  hintText: _categoryId == null || _categoryId!.isEmpty
                      ? s.chooseGovernorateFirst
                      : s.searchVilleHint,
                  prefixIcon: const Icon(Icons.location_city_outlined),
                  errorText: widget.errorText,
                ),
                onTap: () => setState(() => _listOpen = true),
                onChanged: _onVilleTyped,
                validator: (_) =>
                    widget.value == null || widget.value!.villeId.isEmpty
                        ? (widget.errorText ?? s.villeRequired)
                        : null,
              ),
              if (_listOpen && _categoryId != null && _categoryId!.isNotEmpty) ...[
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 240),
                  child: Material(
                    color: Theme.of(context).colorScheme.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: Colors.grey.shade300),
                    ),
                    child: _loadingVilles
                        ? Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(s.loading),
                          )
                        : _filtered.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.all(12),
                                child: Text(s.noVilles),
                              )
                            : ListView.builder(
                                shrinkWrap: true,
                                itemCount: _filtered.length,
                                itemBuilder: (context, index) {
                                  final ville = _filtered[index];
                                  return ListTile(
                                    dense: true,
                                    title: Text(ville.name),
                                    selected: ville.id == _picked?.id,
                                    onTap: () => _pickVille(ville),
                                  );
                                },
                              ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (_loadingVilles) ...[
          const SizedBox(height: 8),
          const LinearProgressIndicator(minHeight: 2),
        ],
        if (_loadError != null && _gouvernorats.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(_loadError!, style: const TextStyle(color: AppColors.error)),
          TextButton(onPressed: _loadVilles, child: Text(s.retry)),
        ],
        if (hidden > 0) ...[
          const SizedBox(height: 6),
          Text(
            s.moreVillesHint(hidden),
            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
          ),
        ],
        if (detail != null && detail.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            detail,
            style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
          ),
        ],
      ],
    );
  }
}
