import '../models/commande_model.dart';
import '../models/parcel_status.dart';

bool _expediteurOwnsOrder(CommandeModel order, {String? userId}) {
  if (userId == null || userId.trim().isEmpty) return false;
  // Own order list/detail is already access-scoped when expediteur_id is absent.
  if (order.expediteurId.trim().isEmpty) return true;
  return order.expediteurId == userId;
}

/// Matches web `EDITABLE`: expéditeur may edit only while En cours / En dépôt.
bool expediteurCanEditOrder(CommandeModel order, {String? userId}) {
  final status = parseParcelStatus(order.status);
  final editableStatus =
      status == ParcelStatus.enCours || status == ParcelStatus.enDepot;
  if (!editableStatus) return false;
  return _expediteurOwnsOrder(order, userId: userId);
}

/// En cours parcels are removed; they are not cancelled.
bool expediteurCanDeleteOrder(CommandeModel order, {String? userId}) {
  if (parseParcelStatus(order.status) != ParcelStatus.enCours) return false;
  return _expediteurOwnsOrder(order, userId: userId);
}

/// Once the parcel is En dépôt, the expéditeur cancels instead of deleting.
bool expediteurCanCancelOrder(CommandeModel order, {String? userId}) {
  if (parseParcelStatus(order.status) != ParcelStatus.enDepot) return false;
  return _expediteurOwnsOrder(order, userId: userId);
}

/// Default cancel motif used by the web expéditeur portal.
const kExpediteurCancelReason = 'Annulation par l’expéditeur';
