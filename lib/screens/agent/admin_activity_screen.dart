import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../l10n/l10n.dart';
import '../../models/activity_model.dart';
import '../../services/activity_api_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_banner.dart';
import 'commande_details_screen.dart';

/// Admin activity feed — mirrors web `/admin-portal/activite`.
class AdminActivityScreen extends StatefulWidget {
  const AdminActivityScreen({super.key});

  @override
  State<AdminActivityScreen> createState() => _AdminActivityScreenState();
}

class _AdminActivityScreenState extends State<AdminActivityScreen> {
  final ActivityApiService _service = ActivityApiService();

  static const _pageSize = ActivityApiService.defaultPageSize;

  String _filter = 'all';
  int _page = 0;
  List<ActivityModel> _rows = [];
  int _total = 0;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _rows = [];
      _total = 0;
    });
    try {
      final result = await _service.list(
        role: _filter,
        page: _page,
        pageSize: _pageSize,
      );
      if (!mounted) return;
      setState(() {
        _rows = result.rows;
        _total = result.total;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _rows = [];
        _total = 0;
        _error = context.s.cannotLoadActivity;
      });
    }
  }

  void _setFilter(String id) {
    if (_filter == id) return;
    setState(() {
      _filter = id;
      _page = 0;
    });
    _load();
  }

  void _goPage(int next) {
    final pages = _pageCount;
    if (next < 0 || next >= pages || next == _page) return;
    setState(() => _page = next);
    _load();
  }

  int get _pageCount =>
      _total <= 0 ? 1 : ((_total + _pageSize - 1) / _pageSize).floor();

  Color _roleChipBg(String? role) {
    switch (role) {
      case 'admin':
        return AppColors.espresso.withValues(alpha: 0.1);
      case 'agent':
        return const Color(0xFFF0F9FF);
      case 'business_client':
        return const Color(0xFFFFF7ED);
      case 'delivery_person':
        return const Color(0xFFECFDF5);
      default:
        return AppColors.field;
    }
  }

  Color _roleChipFg(String? role) {
    switch (role) {
      case 'admin':
        return AppColors.espresso;
      case 'agent':
        return const Color(0xFF075985);
      case 'business_client':
        return const Color(0xFF9A3412);
      case 'delivery_person':
        return const Color(0xFF065F46);
      default:
        return AppColors.textMedium;
    }
  }

  String _formatWhen(String raw) {
    final dt = DateTime.tryParse(raw);
    if (dt == null) return raw;
    return DateFormat('dd/MM/yyyy HH:mm').format(dt.toLocal());
  }

  Future<void> _openOrder(ActivityModel row) async {
    final id = row.orderId;
    if (id == null || id.isEmpty || row.action == 'deleted') return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CommandeDetailsScreen(commandeId: id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final filters = <({String id, String label})>[
      (id: 'all', label: s.filterAll),
      (id: 'business_client', label: s.roleSenders),
      (id: 'agent', label: s.roleAgents),
      (id: 'delivery_person', label: s.roleDrivers),
      (id: 'admin', label: s.roleAdmin),
    ];
    final from = _total == 0 ? 0 : _page * _pageSize + 1;
    final to = _total == 0
        ? 0
        : (_page + 1) * _pageSize > _total
            ? _total
            : (_page + 1) * _pageSize;

    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        title: Text(s.activity),
        actions: [
          IconButton(
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Text(
              s.activityHint,
              style: const TextStyle(
                color: AppColors.textMedium,
                fontSize: 13,
                height: 1.35,
              ),
            ),
          ),
          SizedBox(
            height: 52,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final item = filters[i];
                final selected = _filter == item.id;
                return FilterChip(
                  selected: selected,
                  label: Text(item.label),
                  selectedColor: AppColors.espresso,
                  checkmarkColor: Colors.white,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : AppColors.espresso,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                  backgroundColor: Colors.white,
                  side: BorderSide(
                    color: Colors.black.withValues(alpha: 0.1),
                  ),
                  onSelected: (_) => _setFilter(item.id),
                );
              },
            ),
          ),
          Expanded(child: _buildBody(s, from, to)),
        ],
      ),
    );
  }

  Widget _buildBody(AppStrings s, int from, int to) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _rows.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ErrorBanner(message: _error!, onRetry: _load),
        ),
      );
    }
    if (_rows.isEmpty) {
      return EmptyState(
        message: s.noActivity,
        icon: Icons.history_rounded,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Container(
            decoration: WebSurfaces.card(radius: 20),
            child: Column(
              children: [
                for (var i = 0; i < _rows.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      color: Colors.black.withValues(alpha: 0.05),
                    ),
                  _ActivityTile(
                    row: _rows[i],
                    when: _formatWhen(_rows[i].createdAt),
                    roleLabel: _rows[i].actorRole == null
                        ? null
                        : s.roleSingular(_rows[i].actorRole!),
                    chipBg: _roleChipBg(_rows[i].actorRole),
                    chipFg: _roleChipFg(_rows[i].actorRole),
                    onTap: () => _openOrder(_rows[i]),
                  ),
                ],
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          s.activityPageRange(from, to, _total),
                          style: const TextStyle(
                            color: AppColors.textMedium,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed:
                            _page == 0 ? null : () => _goPage(_page - 1),
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Text(
                        '${_page + 1} / $_pageCount',
                        style: const TextStyle(
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      IconButton(
                        onPressed: _page + 1 >= _pageCount
                            ? null
                            : () => _goPage(_page + 1),
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({
    required this.row,
    required this.when,
    required this.roleLabel,
    required this.chipBg,
    required this.chipFg,
    required this.onTap,
  });

  final ActivityModel row;
  final String when;
  final String? roleLabel;
  final Color chipBg;
  final Color chipFg;
  final VoidCallback onTap;

  bool get _tappable =>
      row.orderId != null &&
      row.orderId!.isNotEmpty &&
      row.action != 'deleted';

  @override
  Widget build(BuildContext context) {
    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                row.actorName.isEmpty ? '—' : row.actorName,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.espresso,
                ),
              ),
              if (roleLabel != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: chipBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    roleLabel!,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: chipFg,
                    ),
                  ),
                ),
              Text(
                when,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textLight,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            row.summary,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textDark,
              height: 1.35,
            ),
          ),
        ],
      ),
    );

    if (!_tappable) return body;
    return InkWell(onTap: onTap, child: body);
  }
}
