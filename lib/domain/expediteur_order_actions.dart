import '../models/commande_model.dart';
import '../models/parcel_status.dart';

/// Matches web `EDITABLE`: expéditeur may edit/cancel only while En cours / En dépôt.
bool expediteurCanEditOrder(CommandeModel order, {String? userId}) {
  final status = parseParcelStatus(order.status);
  final editableStatus =
      status == ParcelStatus.enCours || status == ParcelStatus.enDepot;
  if (!editableStatus) return false;
  if (userId == null || userId.trim().isEmpty) return true;
  // Own order list/detail is already access-scoped when expediteur_id is absent.
  if (order.expediteurId.trim().isEmpty) return true;
  return order.expediteurId == userId;
}

/// Default cancel motif used by the web expéditeur portal.
const kExpediteurCancelReason = 'Annulation par l’expéditeur';
