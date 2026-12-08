import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'admin_mfa.dart';
import 'admin_users_screen.dart';

/// One row of the admin user list (from the admin_list_users RPC).
class AdminUserRow {
  final String id;
  final String email;
  final DateTime? createdAt;
  final DateTime? lastSignIn;
  final int monthCalls;
  final double monthCents;
  final bool blocked;
  final double? capCents;
  final String tier;
  final String planInterval;
  final DateTime? tierExpiresAt;
  final int paidMessages;
  final int freeMessages;
  const AdminUserRow({
    required this.id,
    required this.email,
    this.createdAt,
    this.lastSignIn,
    this.monthCalls = 0,
    this.monthCents = 0,
    this.blocked = false,
    this.capCents,
    this.tier = 'free',
    this.planInterval = 'monthly',
    this.tierExpiresAt,
    this.paidMessages = 0,
    this.freeMessages = 0,
  });

  bool get isPaid => tier == 'pro' || tier == 'founder_pro';

  factory AdminUserRow.fromJson(Map<String, dynamic> j) => AdminUserRow(
        id: j['user_id'].toString(),
        email: (j['email'] ?? '').toString(),
        createdAt: DateTime.tryParse('${j['created_at']}'),
        lastSignIn: DateTime.tryParse('${j['last_sign_in_at']}'),
        monthCalls: (j['month_calls'] as num?)?.toInt() ?? 0,
        monthCents: double.tryParse('${j['month_cents']}') ?? 0,
        blocked: j['blocked'] == true,
        capCents: j['monthly_cap_cents'] == null ? null : double.tryParse('${j['monthly_cap_cents']}'),
        tier: (j['tier'] ?? 'free').toString(),
        planInterval: (j['plan_interval'] ?? 'monthly').toString(),
        tierExpiresAt: j['tier_expires_at'] == null ? null : DateTime.tryParse('${j['tier_expires_at']}'),
        paidMessages: (j['paid_messages'] as num?)?.toInt() ?? 0,
        freeMessages: (j['free_messages'] as num?)?.toInt() ?? 0,
      );
}

/// Owner console. Everything is checked on the server (admin_users table);
/// the app holds no PIN or secret.
class AdminConsoleScreen extends StatefulWidget {
  const AdminConsoleScreen({Key? key}) : super(key: key);

  @override
  State<AdminConsoleScreen> createState() => _AdminConsoleScreenState();
}

class _AdminConsoleScreenState extends State<AdminConsoleScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _stats = {};
  List<AdminUserRow> _users = [];
  bool _hasFactor = true;
  final _search = TextEditingController();

  SupabaseClient get _db => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // Second factor: if this account has one and the session is not upgraded yet, ask for the code.
      final ms = await AdminMfa.state();
      if (ms['needs_code'] == true) {
        final ok = mounted && await AdminMfa.verify(context);
        if (!ok) {
          if (!mounted) return;
          setState(() {
            _loading = false;
            _error = 'لازم كود التحقق عشان تفتح لوحة المالك.';
          });
          return;
        }
      }
      _hasFactor = ms['has_factor'] == true || ms['needs_code'] == true;
      final d = await _db.rpc('admin_dashboard');
      final u = await _db.rpc('admin_list_users', params: {'p_search': _search.text.trim(), 'p_limit': 100});
      if (!mounted) return;
      setState(() {
        _stats = Map<String, dynamic>.from(d as Map);
        _users = [for (final r in (u as List)) AdminUserRow.fromJson(Map<String, dynamic>.from(r as Map))];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final msg = '$e';
      setState(() {
        _loading = false;
        _error = msg.contains('not_admin') || msg.contains('42501')
            ? 'الحساب ده مش أدمن.'
            : 'مقدرتش أحمّل البيانات. اتأكد إن السيرفر متظبط وجرّب تاني.';
      });
    }
  }

  Future<void> _save(AdminUserRow u, bool blocked, double? cap) async {
    try {
      await _db.rpc('admin_set_user_limit', params: {'p_user': u.id, 'p_blocked': blocked, 'p_cap_cents': cap});
      if (!blocked) {
        // فك الإيقاف لازم يشيل البان من المصادقة كمان، وإلا العلم يتفك والدخول يفضل مقفول.
        try {
          await _db.functions.invoke('account-status', body: {'action': 'resume', 'user_id': u.id});
        } catch (_) {}
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتحفظ')));
      }
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e'.contains('cannot_block_self') ? 'متقدرش توقف نفسك.' : 'مقدرتش أحفظ التعديل.')),
      );
    }
  }

  Future<void> _setPlan(AdminUserRow u, String tier, String interval) async {
    try {
      await _db.rpc('admin_set_subscription', params: {
        'p_user': u.id,
        'p_tier': tier,
        'p_expires_at': tier == 'free'
            ? null
            : DateTime.now().toUtc().add(Duration(days: interval == 'yearly' ? 365 : 30)).toIso8601String(),
        'p_plan_interval': interval,
        'p_reason': 'من لوحة المالك',
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tier == 'free' ? 'الباقة اتوقفت' : 'الباقة اتفعّلت')),
        );
      }
      _load();
    } catch (e) {
      if (!mounted) return;
      final m = '$e';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(m.contains('cannot_downgrade_self')
            ? 'متقدرش توقف باقة حسابك انت.'
            : m.contains('mfa_required')
                ? 'لازم كود التحقق الأول.'
                : 'مقدرتش أغيّر الباقة.'),
      ));
    }
  }

  void _edit(AdminUserRow u) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AdminUserEditor(
          user: u,
          onSave: (b, c) {
            Navigator.pop(ctx);
            _save(u, b, c);
          },
          onPlan: (tier, interval) {
            Navigator.pop(ctx);
            _setPlan(u, tier, interval);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AdminConsoleView(
      onEnableMfa: _hasFactor || _loading || _error != null
          ? null
          : () async {
              final ok = await AdminMfa.enrol(context);
              if (ok) _load();
            },
      loading: _loading,
      error: _error,
      stats: _stats,
      users: _users,
      searchController: _search,
      onSearch: _load,
      onRefresh: _load,
      onTapUser: _edit,
    );
  }
}

/// Pure view (also used for the preview renders).
class AdminConsoleView extends StatelessWidget {
  final bool loading;
  final String? error;
  final Map<String, dynamic> stats;
  final List<AdminUserRow> users;
  final TextEditingController? searchController;
  final VoidCallback? onSearch, onRefresh;
  final void Function(AdminUserRow)? onTapUser;
  final VoidCallback? onEnableMfa;
  const AdminConsoleView({
    this.onEnableMfa,
    Key? key,
    this.loading = false,
    this.error,
    this.stats = const {},
    this.users = const [],
    this.searchController,
    this.onSearch,
    this.onRefresh,
    this.onTapUser,
  }) : super(key: key);

  String _n(String k) => '${(stats[k] as num?)?.round() ?? 0}';

  Widget _stat(BuildContext c, IconData icon, String label, String value, Color color) {
    final t = Theme.of(c);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.colorScheme.outlineVariant),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Expanded(child: Text(label, style: TextStyle(fontSize: 12, color: t.colorScheme.onSurfaceVariant))),
        ]),
        const SizedBox(height: 6),
        Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
      ]),
    );
  }

  String _ago(DateTime? d) {
    if (d == null) return 'لسه';
    final diff = DateTime.now().difference(d.toLocal());
    if (diff.inMinutes < 60) return 'من شوية';
    if (diff.inHours < 24) return 'من ${diff.inHours} ساعة';
    return 'من ${diff.inDays} يوم';
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cents = (stats['month_cents'] as num?)?.toDouble() ?? 0;
    final total = (stats['total_users'] as num?)?.toInt() ?? 0;
    final perUser = total > 0 ? cents / total : 0.0;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('لوحة المالك'),
          actions: [
            if (onEnableMfa != null)
              TextButton.icon(onPressed: onEnableMfa, icon: const Icon(Icons.shield_outlined, size: 18), label: const Text('فعّل التحقق بخطوتين')),
            IconButton(
              tooltip: 'مستخدميني',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AdminUsersScreen()),
              ),
              icon: const Icon(Icons.people_alt_outlined),
            ),
            IconButton(onPressed: onRefresh, icon: const Icon(Icons.refresh)),
          ],
        ),
        body: loading
            ? const Center(child: CupertinoActivityIndicator(radius: 14))
            : error != null
                ? Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(error!, textAlign: TextAlign.center)))
                : ListView(padding: const EdgeInsets.all(16), children: [
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 1.9,
                      children: [
                        _stat(context, Icons.people_alt_rounded, 'كل اليوزرز', _n('total_users'), const Color(0xFF007AFF)),
                        _stat(context, Icons.person_add_alt_1_rounded, 'جداد النهارده', _n('new_today'), const Color(0xFF22C55E)),
                        _stat(context, Icons.bolt_rounded, 'دخلوا النهارده', _n('active_today'), const Color(0xFFF59E0B)),
                        _stat(context, Icons.block_rounded, 'موقوفين', _n('blocked'), const Color(0xFFEF4444)),
                        _stat(context, Icons.payments_rounded, 'تكلفة الشهر (سنت)', cents.toStringAsFixed(2), const Color(0xFF5856D6)),
                        _stat(context, Icons.chat_bubble_rounded, 'رسايل موديل / محلي', '${_n('month_calls')} / ${_n('month_local')}', const Color(0xFF06B6D4)),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('متوسط التكلفة للمستخدم: ${perUser.toStringAsFixed(2)} سنت في الشهر',
                          style: TextStyle(fontSize: 12.5, color: t.colorScheme.onSurfaceVariant)),
                    ),
                    _todayLine(context),
                    const SizedBox(height: 16),
                    TextField(
                      controller: searchController,
                      onSubmitted: (_) => onSearch?.call(),
                      decoration: InputDecoration(
                        hintText: 'دور بالإيميل',
                        prefixIcon: const Icon(Icons.search),
                        filled: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final u in users) _userTile(context, u),
                  ]),
      ),
    );
  }

  Widget _userTile(BuildContext context, AdminUserRow u) {
    final t = Theme.of(context);
    final over = u.capCents != null && u.monthCents >= u.capCents!;
    return GestureDetector(
      onTap: onTapUser == null ? null : () => onTapUser!(u),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: t.colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: u.blocked ? const Color(0xFFEF4444) : t.colorScheme.outlineVariant),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(u.email.isEmpty ? u.id.substring(0, 8) : u.email, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5))),
            if (u.blocked) _chip('موقوف', const Color(0xFFEF4444)),
            if (!u.blocked && over) _chip('وصل للحد', const Color(0xFFF59E0B)),
            if (u.isPaid) _chip('Pro', const Color(0xFF22C55E)),
          ]),
          const SizedBox(height: 6),
          Text('آخر دخول ${_ago(u.lastSignIn)}', style: TextStyle(fontSize: 12, color: t.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('${u.monthCents.toStringAsFixed(2)} سنت', style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF5856D6))),
            Text('${u.monthCalls} رسالة', style: const TextStyle(fontSize: 13)),
            Text(u.capCents == null ? 'من غير حد' : 'الحد ${u.capCents!.toStringAsFixed(0)} سنت', style: TextStyle(fontSize: 12.5, color: t.colorScheme.onSurfaceVariant)),
          ]),
          const SizedBox(height: 6),
          Row(children: [
            const Icon(Icons.smart_toy_outlined, size: 14, color: Color(0xFF5856D6)),
            const SizedBox(width: 4),
            Text('مدفوع ${u.paidMessages}', style: const TextStyle(fontSize: 12.5)),
            const SizedBox(width: 12),
            const Icon(Icons.offline_bolt_outlined, size: 14, color: Color(0xFF06B6D4)),
            const SizedBox(width: 4),
            Text('محلي مجاني ${u.freeMessages}', style: const TextStyle(fontSize: 12.5)),
          ]),
        ]),
      ),
    );
  }

  /// Today's model calls against the project's daily ceiling, so the cliff is
  /// visible before it is hit.
  Widget _todayLine(BuildContext context) {
    final t = Theme.of(context);
    final calls = (stats['today_calls'] as num?)?.toInt() ?? 0;
    final ceiling = (stats['today_ceiling'] as num?)?.toInt() ?? 500;
    final users = (stats['today_users'] as num?)?.toInt() ?? 0;
    final cap = (stats['daily_cap'] as num?)?.toInt() ?? 20;
    final ratio = ceiling > 0 ? calls / ceiling : 0.0;
    final color = ratio >= 0.9
        ? const Color(0xFFEF4444)
        : ratio >= 0.7
            ? const Color(0xFFF59E0B)
            : t.colorScheme.onSurfaceVariant;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Row(children: [
        Icon(Icons.speed_rounded, size: 16, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'النهارده على السيرفر: $calls من $ceiling رسالة • $users حساب • حد الحساب $cap رسالة',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color),
          ),
        ),
      ]),
    );
  }

  Widget _chip(String s, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: c.withOpacity(0.14), borderRadius: BorderRadius.circular(9)),
        child: Text(s, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: c)),
      );
}

/// Bottom sheet: block switch and monthly cap in USD cents.
class AdminUserEditor extends StatefulWidget {
  final AdminUserRow user;
  final void Function(bool blocked, double? capCents) onSave;
  final void Function(String tier, String interval)? onPlan;
  const AdminUserEditor({Key? key, required this.user, required this.onSave, this.onPlan}) : super(key: key);

  @override
  State<AdminUserEditor> createState() => _AdminUserEditorState();
}

class _AdminUserEditorState extends State<AdminUserEditor> {
  late bool _blocked = widget.user.blocked;
  late final TextEditingController _cap =
      TextEditingController(text: widget.user.capCents == null ? '' : widget.user.capCents!.toStringAsFixed(0));

  @override
  void dispose() {
    _cap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.user.email, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('الشهر ده: ${widget.user.monthCents.toStringAsFixed(2)} سنت • ${widget.user.monthCalls} رسالة',
            style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 4),
        Text(
          widget.user.isPaid
              ? 'الباقة: ${widget.user.tier == 'founder_pro' ? 'مؤسس' : 'Pro'} ${widget.user.planInterval == 'yearly' ? 'سنوي' : 'شهري'}'
                  '${widget.user.tierExpiresAt == null ? ' (من غير تاريخ انتهاء)' : ' لحد ${widget.user.tierExpiresAt!.toLocal().toString().split(' ').first}'}'
              : 'الباقة: مجانية',
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
        ),
        Text('مدفوع ${widget.user.paidMessages} رسالة • محلي مجاني ${widget.user.freeMessages} رسالة',
            style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        if (widget.onPlan != null) ...[
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: widget.user.isPaid ? null : () => widget.onPlan!('pro', 'monthly'),
                child: const Text('فعّل شهر'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: widget.user.isPaid ? null : () => widget.onPlan!('pro', 'yearly'),
                child: const Text('فعّل سنة'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: widget.user.isPaid ? () => widget.onPlan!('free', 'monthly') : null,
                style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFEF4444)),
                child: const Text('وقّف الباقة'),
              ),
            ),
          ]),
          const SizedBox(height: 4),
          Text('التفعيل أو التوقف بيتسجل باسمك في سجل الحركة.',
              style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('إيقاف اليوزر'),
          subtitle: const Text('الشات بالموديل يتوقف. التسجيل المحلي يفضل شغال.'),
          value: _blocked,
          onChanged: (v) => setState(() => _blocked = v),
        ),
        TextField(
          controller: _cap,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'حد شهري بالسنت (سيبه فاضي = من غير حد)'),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () => widget.onSave(_blocked, double.tryParse(_cap.text.trim())),
            child: const Text('حفظ'),
          ),
        ),
      ]),
    );
  }
}
