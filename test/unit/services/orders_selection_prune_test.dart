import 'package:allo_coursier_app/models/commande_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// Mirrors business-client prune: keep only ids still visible after a filter.
Set<String> pruneSelection(Set<String> selected, List<CommandeModel> visible) {
  final ids = visible.map((r) => r.id).toSet();
  return selected.where(ids.contains).toSet();
}

void main() {
  test('pruneSelection drops ids hidden by a filter', () {
    const visible = [
      CommandeModel(id: '1'),
      CommandeModel(id: '3'),
    ];
    final next = pruneSelection({'1', '2', '3'}, visible);
    expect(next, {'1', '3'});
  });

  test('printable intersection is empty when all selected ids are filtered out', () {
    const visible = [CommandeModel(id: '9')];
    final next = pruneSelection({'1', '2'}, visible);
    expect(next, isEmpty);
  });
}
