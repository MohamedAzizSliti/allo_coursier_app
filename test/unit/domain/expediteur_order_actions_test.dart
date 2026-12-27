import 'package:allo_coursier_app/domain/expediteur_order_actions.dart';
import 'package:allo_coursier_app/models/commande_model.dart';
import 'package:flutter_test/flutter_test.dart';

CommandeModel _order({
  String status = 'En cours',
  String expediteurId = 'u-exp',
}) {
  return CommandeModel(
    id: '42',
    expediteurId: expediteurId,
    status: status,
  );
}

void main() {
  test('allows edit while En cours or En dépôt for owner', () {
    expect(expediteurCanEditOrder(_order(), userId: 'u-exp'), isTrue);
    expect(
      expediteurCanEditOrder(_order(status: 'En dépôt'), userId: 'u-exp'),
      isTrue,
    );
  });

  test('blocks edit once En route / Livrer / Annuler', () {
    expect(
      expediteurCanEditOrder(_order(status: 'En route'), userId: 'u-exp'),
      isFalse,
    );
    expect(
      expediteurCanEditOrder(_order(status: 'Livrer'), userId: 'u-exp'),
      isFalse,
    );
    expect(
      expediteurCanEditOrder(_order(status: 'Annuler'), userId: 'u-exp'),
      isFalse,
    );
  });

  test('blocks edit for another expéditeur', () {
    expect(expediteurCanEditOrder(_order(), userId: 'other'), isFalse);
  });

  test('blocks actions when the session user is missing', () {
    expect(expediteurCanEditOrder(_order()), isFalse);
    expect(expediteurCanDeleteOrder(_order()), isFalse);
    expect(
      expediteurCanCancelOrder(_order(status: 'En dépôt'), userId: ''),
      isFalse,
    );
  });

  test('allows delete only while En cours for the owner', () {
    expect(expediteurCanDeleteOrder(_order(), userId: 'u-exp'), isTrue);
    expect(
      expediteurCanDeleteOrder(_order(status: 'En dépôt'), userId: 'u-exp'),
      isFalse,
    );
    expect(
      expediteurCanDeleteOrder(_order(status: 'En route'), userId: 'u-exp'),
      isFalse,
    );
    expect(expediteurCanDeleteOrder(_order(), userId: 'other'), isFalse);
  });

  test('allows cancel only while En dépôt for the owner', () {
    expect(
      expediteurCanCancelOrder(_order(status: 'En dépôt'), userId: 'u-exp'),
      isTrue,
    );
    expect(expediteurCanCancelOrder(_order(), userId: 'u-exp'), isFalse);
    expect(
      expediteurCanCancelOrder(_order(status: 'En route'), userId: 'u-exp'),
      isFalse,
    );
  });
}
