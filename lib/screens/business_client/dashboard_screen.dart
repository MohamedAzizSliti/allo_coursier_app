import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../models/tarif_model.dart';
import '../../services/api_client.dart';
import '../../services/auth_api_service.dart';
import '../../services/commande_api_service.dart';
import '../../services/session_controller.dart';
import '../../services/tarif_api_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/error_banner.dart';
import 'widget/WeeklyPlanWidget.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    this.onSeeAll,
    this.onAdd,
    this.onMoney,
  });

  final VoidCallback? onSeeAll;
  final VoidCallback? onAdd;
  final VoidCallback? onMoney;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final CommandeApiService _commandeService = CommandeApiService();
  final TarifApiService _tarifService = TarifApiService();

  List<TarifModel> _tarifs = [];
  Map<String, int> _counts = const {};
  int _total = 0;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<String?> _resolveUserId() async {
    final sessionId = SessionController.instance.user?.id;
    if (sessionId != null && sessionId.isNotEmpty) return sessionId;
    final stored = await AlloApi.instance.getStoredUserId();
    if (stored != null && stored.isNotEmpty) return stored;
    try {
      final me = await AuthApiService().getCurrentUser();
      SessionController.instance.rememberUser(me);
      if (me.id.isNotEmpty) return me.id;
    } catch (_) {}
    return null;
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    final userId = await _resolveUserId();
    if (!mounted) return;
    if (userId == null) {
      setState(() {
        _isLoading = false;
        _error = context.s.cannotLoadDashboard;
      });
      return;
    }

    String? colisError;
    try {
      final counts = await _commandeService.shipmentTotalsForUser(userId);
      if (!mounted) return;
      _counts = counts;
      _total = counts['Tous'] ?? 0;
    } on AlloException catch (e) {
      if (e.isUnauthorized) {
        await SessionController.instance.signedOut();
        return;
      }
      colisError = e.message;
    } catch (_) {
      colisError = context.s.cannotLoadDashboard;
    }

    try {
      _tarifs = await _tarifService.listTarifs();
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _error = colisError;
    });
  }

  int _countStatus(String status) => _counts[status] ?? 0;

  int get _livre => _countStatus('Livré');

  int get _paye => _countStatus('Payé');

  int get _circulation =>
      _countStatus('En cours') +
      _countStatus('En dépôt') +
      _countStatus('En route');

  List<Widget> _activeStatusRows(AppStrings s, int total) {
    final rows = <({String label, Color color, int count})>[
      (label: s.inProgress, color: AppColors.warning, count: _countStatus('En cours')),
      (label: s.inDepot, color: AppColors.depot, count: _countStatus('En dépôt')),
      (label: s.inRoute, color: AppColors.info, count: _countStatus('En route')),
      (label: s.retourStatus, color: AppColors.retour, count: _countStatus('Retour')),
      (label: s.redeliver, color: AppColors.relivrer, count: _countStatus('Relivrer')),
      (label: s.delivered, color: AppColors.success, count: _livre),
      (label: s.paid, color: AppColors.mocha, count: _paye),
      (label: s.cancelled, color: AppColors.error, count: _countStatus('Annuler')),
    ].where((r) => r.count > 0).toList();

    if (rows.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            s.noActiveParcels,
            style: const TextStyle(color: AppColors.textMedium),
          ),
        ),
      ];
    }

    return [
      for (final r in rows)
        _StatusRow(
          label: r.label,
          color: r.color,
          count: r.count,
          total: total,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final total = _total;
    final dateLabel = MaterialLocalizations.of(context).formatFullDate(
      DateTime.now(),
    );

    return Scaffold(
      backgroundColor: AppColors.beige,
      body: RefreshIndicator(
        onRefresh: _fetchData,
        color: AppColors.brand,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (_isLoading) const LinearProgressIndicator(minHeight: 2),
            if (_error != null) ErrorBanner(message: _error!, onRetry: _fetchData),
            ListenableBuilder(
              listenable: SessionController.instance,
              builder: (context, _) {
                final raw = SessionController.instance.user?.name.trim();
                final name =
                    (raw != null && raw.isNotEmpty) ? raw : s.roleSender;
                return SenderHeroCard(
                  dateLabel: dateLabel,
                  greeting: s.helloName(name),
                  total: total,
                  circulation: _circulation,
                  delivered: _livre + _paye,
                  deliveredPct: s.percentOf(_pct(_livre + _paye, total)),
                  paid: _paye,
                  paidPct: s.percentOf(_pct(_paye, total)),
                );
              },
            ),
            const SizedBox(height: 12),
            _QuickActionsRow(
              onAdd: widget.onAdd,
              onOrders: widget.onSeeAll,
              onMoney: widget.onMoney,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: WebSurfaces.card(radius: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          s.distribution,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: AppColors.espresso,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: widget.onSeeAll,
                        child: Text(s.seeAll),
                      ),
                    ],
                  ),
                  ..._activeStatusRows(s, total),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              s.moreInfo,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.4,
                color: AppColors.textMedium,
              ),
            ),
            const SizedBox(height: 8),
            _ExpandableHomeSection(
              title: s.newRules,
              rtl: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RuleItem(text: s.rulePacked),
                  RuleItem(text: s.rulePayConfirm),
                  RuleItem(text: s.ruleReturnFees),
                ],
              ),
            ),
            const SizedBox(height: 12),
            WeeklyPlanWidget(),
            const SizedBox(height: 12),
            _ExpandableHomeSection(
              title: s.tarifs,
              child: Column(
                children: [
                  for (final tarif in _tarifs)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(
                            color: Colors.black.withValues(alpha: 0.05),
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: const BoxDecoration(
                              color: AppColors.cream,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.local_shipping_outlined,
                              color: AppColors.brand,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tarif.type,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.espresso,
                                  ),
                                ),
                                Text(
                                  s.priceReturn(
                                    '${tarif.prix} DT',
                                    '${tarif.prixRetour} DT',
                                  ),
                                  style: const TextStyle(
                                    color: AppColors.textMedium,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static double _pct(int part, int total) {
    if (total <= 0) return 0;
    return (part / total) * 100;
  }
}

class SenderHeroCard extends StatelessWidget {
  const SenderHeroCard({
    super.key,
    required this.dateLabel,
    required this.greeting,
    required this.total,
    required this.circulation,
    required this.delivered,
    required this.deliveredPct,
    required this.paid,
    required this.paidPct,
  });

  final String dateLabel;
  final String greeting;
  final int total;
  final int circulation;
  final int delivered;
  final String deliveredPct;
  final int paid;
  final String paidPct;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.espresso,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            dateLabel.toUpperCase(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 11,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            greeting,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '$total',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 36,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            s.parcelsTotal,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
          ),
          const SizedBox(height: 16),
          Divider(color: Colors.white.withValues(alpha: 0.12)),
          const SizedBox(height: 12),
          Row(
            children: [
              _metric(s.inCirculation, '$circulation'),
              _metric(s.deliveredShare, '$delivered', subtitle: deliveredPct),
              _metric(s.paidShare, '$paid', subtitle: paidPct),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metric(String label, String value, {String? subtitle}) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (subtitle != null)
            Text(
              subtitle,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.55),
                fontSize: 11,
              ),
            ),
        ],
      ),
    );
  }
}

class _QuickActionsRow extends StatelessWidget {
  const _QuickActionsRow({
    this.onAdd,
    this.onOrders,
    this.onMoney,
  });

  final VoidCallback? onAdd;
  final VoidCallback? onOrders;
  final VoidCallback? onMoney;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Row(
      children: [
        Expanded(
          child: _QuickActionChip(
            icon: Icons.add_box_outlined,
            label: s.addOrder,
            onTap: onAdd,
            emphasized: true,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _QuickActionChip(
            icon: Icons.inventory_2_outlined,
            label: s.myOrders,
            onTap: onOrders,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _QuickActionChip(
            icon: Icons.payments_outlined,
            label: s.myMoney,
            onTap: onMoney,
          ),
        ),
      ],
    );
  }
}

class _QuickActionChip extends StatelessWidget {
  const _QuickActionChip({
    required this.icon,
    required this.label,
    this.onTap,
    this.emphasized = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final bg = emphasized ? AppColors.brand : Colors.white;
    final fg = emphasized ? Colors.white : AppColors.espresso;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: emphasized
                ? null
                : Border.all(color: Colors.black.withValues(alpha: 0.06)),
            boxShadow: emphasized
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: Column(
            children: [
              Icon(icon, color: fg, size: 22),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.label,
    required this.color,
    required this.count,
    required this.total,
  });

  final String label;
  final Color color;
  final int count;
  final int total;

  @override
  Widget build(BuildContext context) {
    final pct = total <= 0 ? 0.0 : (count / total) * 100;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w500,
                color: AppColors.espresso,
              ),
            ),
          ),
          Text(
            '$count',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: AppColors.espresso,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            context.s.percentOf(pct),
            style: const TextStyle(fontSize: 12, color: AppColors.textMedium),
          ),
        ],
      ),
    );
  }
}

class RuleItem extends StatelessWidget {
  const RuleItem({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.check_circle, color: Color(0xFF16A34A), size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14))),
        ],
      ),
    );
  }
}

class _ExpandableHomeSection extends StatefulWidget {
  const _ExpandableHomeSection({
    required this.title,
    required this.child,
    this.rtl = false,
  });

  final String title;
  final Widget child;
  final bool rtl;

  @override
  State<_ExpandableHomeSection> createState() => _ExpandableHomeSectionState();
}

class _ExpandableHomeSectionState extends State<_ExpandableHomeSection> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      decoration: WebSurfaces.card(radius: 24),
      child: Column(
        children: [
          Semantics(
            button: true,
            expanded: _open,
            label: widget.title,
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () => setState(() => _open = !_open),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: AppColors.espresso,
                        ),
                      ),
                    ),
                    Icon(
                      _open ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                      color: AppColors.textMedium,
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 250),
            crossFadeState:
                _open ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            firstChild: const SizedBox(width: double.infinity),
            secondChild: widget.child,
          ),
        ],
      ),
    );
    if (!widget.rtl) return content;
    return Directionality(textDirection: TextDirection.rtl, child: content);
  }
}
