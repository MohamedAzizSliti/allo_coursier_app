/// Who may open the create-account screen for [role].
///
/// Admin creates drivers, agents, and expéditeurs. An agent creates expéditeurs
/// and other agents. Nobody creates an admin from this screen.
bool canCreateAccount(String? actorRole, String role) {
  if (role == 'delivery_person') return actorRole == 'admin';
  if (role == 'agent' || role == 'business_client') {
    return actorRole == 'admin' || actorRole == 'agent';
  }
  return false;
}

/// Admin may ban/delete agents, expéditeurs and drivers.
/// Agent may ban/delete expéditeurs and drivers only.
/// Never self, admin, or agent→agent.
bool canBanOrDeleteAccount({
  required String? actorRole,
  required String targetRole,
  required String actorId,
  required String targetId,
}) {
  if (actorId.isEmpty || targetId.isEmpty || actorId == targetId) return false;
  if (targetRole == 'admin') return false;
  if (actorRole == 'admin') {
    return targetRole == 'agent' ||
        targetRole == 'business_client' ||
        targetRole == 'delivery_person';
  }
  if (actorRole == 'agent') {
    return targetRole == 'business_client' || targetRole == 'delivery_person';
  }
  return false;
}

/// Odoo built-in logins. They have no `staff_roles` row, so the web directory
/// omits them. The phone applies the same cut when the API still returns them.
bool isOdooSystemAccount(String name) {
  final folded = name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  return folded == 'odoobot' ||
      folded == 'public user' ||
      folded == 'default user template' ||
      folded == 'portal user template';
}

/// Only an admin may reset the password of an agent, expéditeur, or driver.
/// Never their own account, and never another admin.
bool canSetUserPassword({
  required String? actorRole,
  required String targetRole,
  required String actorId,
  required String targetId,
}) {
  if (actorId.isEmpty || targetId.isEmpty || actorId == targetId) return false;
  if (actorRole != 'admin') return false;
  return targetRole == 'agent' ||
      targetRole == 'business_client' ||
      targetRole == 'delivery_person';
}
