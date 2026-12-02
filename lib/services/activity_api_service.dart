import '../models/activity_model.dart';
import 'api_client.dart';

/// Admin activity feed — `GET /api/mobile/activity` (web `/admin-portal/activite`).
class ActivityApiService {
  ActivityApiService([AlloApi? api]) : _api = api ?? AlloApi.instance;

  final AlloApi _api;

  static const defaultPageSize = 25;

  Future<ActivityPage> list({
    String? role,
    int page = 0,
    int pageSize = defaultPageSize,
  }) async {
    final query = <String, dynamic>{
      'page': page,
      'pageSize': pageSize.clamp(1, 50),
    };
    if (role != null && role.isNotEmpty && role != 'all') {
      query['role'] = role;
    }
    final result = await _api.getPage('/activity', query, true);
    return ActivityPage(
      rows: [
        for (final row in result.rows)
          if (row is Map) ActivityModel.fromJson(Map<String, dynamic>.from(row)),
      ],
      total: result.total,
    );
  }
}
