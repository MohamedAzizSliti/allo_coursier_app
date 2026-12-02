/// One row in the admin activity feed (web `ActivityRow` / `app_activity`).
class ActivityModel {
  const ActivityModel({
    required this.id,
    required this.createdAt,
    required this.actorName,
    required this.action,
    required this.summary,
    this.actorId,
    this.actorRole,
    this.orderId,
  });

  final String id;
  final String createdAt;
  final String? actorId;
  final String actorName;
  final String? actorRole;
  final String action;
  final String? orderId;
  final String summary;

  factory ActivityModel.fromJson(Map<String, dynamic> json) {
    return ActivityModel(
      id: json['id']?.toString() ?? '',
      createdAt: json['createdAt']?.toString() ??
          json['created_at']?.toString() ??
          '',
      actorId: json['actorId']?.toString() ?? json['actor_id']?.toString(),
      actorName: json['actorName']?.toString() ??
          json['actor_name']?.toString() ??
          '',
      actorRole: json['actorRole']?.toString() ?? json['actor_role']?.toString(),
      action: json['action']?.toString() ?? '',
      orderId: json['orderId']?.toString() ?? json['order_id']?.toString(),
      summary: json['summary']?.toString() ?? '',
    );
  }
}

class ActivityPage {
  const ActivityPage({required this.rows, required this.total});

  final List<ActivityModel> rows;
  final int total;
}
