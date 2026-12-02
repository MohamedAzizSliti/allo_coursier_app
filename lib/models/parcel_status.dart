/// Canonical parcel statuses used by `/api/mobile`.
enum ParcelStatus {
  enCours,
  enDepot,
  enRoute,
  livrer,
  relivrer,
  retour,
  annuler,
}

extension ParcelStatusX on ParcelStatus {
  String get apiValue {
    switch (this) {
      case ParcelStatus.enCours:
        return 'En cours';
      case ParcelStatus.enDepot:
        return 'En dépôt';
      case ParcelStatus.enRoute:
        return 'En route';
      case ParcelStatus.livrer:
        return 'Livrer';
      case ParcelStatus.relivrer:
        return 'Relivrer';
      case ParcelStatus.retour:
        return 'Retour';
      case ParcelStatus.annuler:
        return 'Annuler';
    }
  }

  String get label {
    switch (this) {
      case ParcelStatus.livrer:
        return 'Livré';
      case ParcelStatus.annuler:
        return 'Annulé';
      default:
        return apiValue;
    }
  }
}

ParcelStatus? parseParcelStatus(String? raw) {
  switch (raw?.trim()) {
    case 'En cours':
    case 'CREATED':
      return ParcelStatus.enCours;
    case 'En dépôt':
    case 'IN_DEPOT':
      return ParcelStatus.enDepot;
    case 'En route':
    case 'IN_ROUTE':
      return ParcelStatus.enRoute;
    case 'Livrer':
    case 'Livré':
    case 'DELIVERED':
      return ParcelStatus.livrer;
    case 'Relivrer':
    case 'REDELIVER':
      return ParcelStatus.relivrer;
    case 'Retour':
    case 'RETURN':
      return ParcelStatus.retour;
    case 'Annuler':
    case 'Annulé':
    case 'REJECTED':
      return ParcelStatus.annuler;
    default:
      return null;
  }
}

const shipmentFilters = [
  'Tous',
  'En cours',
  'En dépôt',
  'En route',
  'Relivrer',
  'Retour',
  'Livré',
  'Payé',
  'Annuler',
];

/// Livreur En route outcomes — Relivrer only after a prior Retour (`had_retour`).
List<String> livreurOutcomeActions({required bool hadRetour}) {
  if (hadRetour) {
    return const ['Livrer', 'Retour', 'Relivrer', 'Annuler'];
  }
  return const ['Livrer', 'Retour', 'Annuler'];
}

bool livreurOutcomeShowsMotif(String action) {
  return action == 'Retour' || action == 'Relivrer' || action == 'Annuler';
}
