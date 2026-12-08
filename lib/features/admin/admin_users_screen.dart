import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'admin_tickets_screen.dart';
import '../../core/utils/iso_time.dart';

/// صف واحد من admin_list_user_profiles: البروفايل اللي المستخدم مكمّله
/// نفسه، جنب بيانات الباقة والاستخدام.
class AdminUserProfileRow {
  final String id;
  final String email;
  final DateTime? createdAt;
  final DateTime? lastSignIn;
  final int monthCalls;
  final double monthCents;
  final bool blocked;
  final double? capCents;
  final String fullName;
  final String profession;
  final String specialization;
  final String avatarUrl;
  final int? graduationYear;
  final int? yearsExperience;
  final bool hasCv;
  final String? cvPath;

  /// المدينة/المحافظة من الموقع اللي المستخدم سمح بيه لمواقيت الصلاة.
  /// فاضية يعني مفيش موقع خالص، والتطبيق بيعرض «غير معروف».
  final String region;

  const AdminUserProfileRow({
    required this.id,
    required this.email,
    this.createdAt,
    this.lastSignIn,
    this.monthCalls = 0,
    this.monthCents = 0,
    this.blocked = false,
    this.capCents,
    this.fullName = '',
    this.profession = '',
    this.specialization = '',
    this.avatarUrl = '',
    this.graduationYear,
    this.yearsExperience,
    this.hasCv = false,
    this.cvPath,
    this.region = '',
  });

  String get displayName => fullName.trim().isNotEmpty ? fullName.trim() : email;

  /// اللي مالوش موقع بيظهر «غير معروف» بدل أي تخمين من الـIP.
  String get regionLabel => region.trim().isEmpty ? 'غير معروف' : region.trim();

  /// «موقعي الحالي (قرب القاهرة)» -> «القاهرة»، وأي اسم تاني زي ما هو.
  static String _normalizeRegion(Object? raw) {
    var v = (raw ?? '').toString().trim();
    if (v.isEmpty) return '';
    final m = RegExp(r'\(قرب\s*(.+?)\)').firstMatch(v);
    if (m != null) v = m.group(1)!.trim();
    return v;
  }

  bool get profileIncomplete =>
      fullName.trim().isEmpty && specialization.trim().isEmpty;

  factory AdminUserProfileRow.fromJson(Map<String, dynamic> j) {
    int? asInt(Object? v) => v == null ? null : int.tryParse(v.toString());
    double? asDouble(Object? v) => v == null ? null : double.tryParse(v.toString());
    return AdminUserProfileRow(
      id: j['user_id'].toString(),
      email: (j['email'] ?? '').toString(),
      createdAt: parseIsoLocal(j['created_at']),
      lastSignIn: parseIsoLocal(j['last_sign_in_at']),
      monthCalls: asInt(j['month_calls']) ?? 0,
      monthCents: asDouble(j['month_cents']) ?? 0,
      blocked: j['blocked'] == true,
      capCents: asDouble(j['monthly_cap_cents']),
      fullName: (j['full_name'] ?? '').toString(),
      profession: (j['profession'] ?? '').toString(),
      specialization: (j['specialization'] ?? '').toString(),
      avatarUrl: (j['avatar_url'] ?? '').toString(),
      graduationYear: asInt(j['graduation_year']),
      yearsExperience: asInt(j['years_experience']),
      hasCv: j['has_cv'] == true,
      cvPath: (j['cv_path'] as String?)?.trim().isEmpty == true ? null : j['cv_path'] as String?,
      region: _normalizeRegion(j['region']),
    );
  }
}

enum _SortMode { newest, lastActive, name }

/// قايمة المستخدمين للأدمن: بروفايل كل واحد، بحث، وترتيب.
class AdminUsersScreen extends StatefulWidget {
  /// صفوف جاهزة للمعاينة/الاختبار؛ في التطبيق بتتجاب من السيرفر.
  final List<AdminUserProfileRow>? seededRows;
  const AdminUsersScreen({Key? key, this.seededRows}) : super(key: key);

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _search = TextEditingController();
  bool _loading = true;
  String? _error;
  List<AdminUserProfileRow> _rows = const [];
  _SortMode _sort = _SortMode.newest;

  @override
  void initState() {
    super.initState();
    final seeded = widget.seededRows;
    if (seeded != null) {
      _rows = _sorted(seeded);
      _loading = false;
    } else {
      _load();
    }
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
      final data = await Supabase.instance.client.rpc(
        'admin_list_user_profiles',
        params: {'p_search': _search.text.trim(), 'p_limit': 200},
      );
      final list = (data as List)
          .map((e) => AdminUserProfileRow.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (!mounted) return;
      setState(() {
        _rows = _sorted(list);
        _loading = false;
      });
    } catch (e) {
      final msg = e.toString();
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = msg.contains('not_admin') || msg.contains('42501')
            ? 'الحساب ده مش أدمن، مفيش صلاحية لعرض المستخدمين.'
            : 'مش قادر يجيب المستخدمين دلوقتي.';
      });
    }
  }

  List<AdminUserProfileRow> _sorted(List<AdminUserProfileRow> input) {
    final list = List<AdminUserProfileRow>.from(input);
    switch (_sort) {
      case _SortMode.newest:
        list.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
      case _SortMode.lastActive:
        list.sort((a, b) => (b.lastSignIn ?? DateTime(0)).compareTo(a.lastSignIn ?? DateTime(0)));
      case _SortMode.name:
        list.sort((a, b) => a.displayName.compareTo(b.displayName));
    }
    return list;
  }

  void _setSort(_SortMode mode) {
    setState(() {
      _sort = mode;
      _rows = _sorted(_rows);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('مستخدميني'),
        actions: [
          IconButton(
            icon: const Icon(CupertinoIcons.tray_full),
            tooltip: 'تذاكر الدعم',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AdminTicketsScreen()),
            ),
          ),
          PopupMenuButton<_SortMode>(
            icon: const Icon(CupertinoIcons.sort_down),
            tooltip: 'ترتيب',
            onSelected: _setSort,
            itemBuilder: (_) => const [
              PopupMenuItem(value: _SortMode.newest, child: Text('الأحدث تسجيلًا')),
              PopupMenuItem(value: _SortMode.lastActive, child: Text('آخر نشاط')),
              PopupMenuItem(value: _SortMode.name, child: Text('الاسم')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: CupertinoSearchTextField(
              controller: _search,
              placeholder: 'دور بالاسم أو التخصص أو الإيميل',
              onSubmitted: (_) => _load(),
              onSuffixTap: () {
                _search.clear();
                _load();
              },
            ),
          ),
          Expanded(child: _body(theme)),
        ],
      ),
    );
  }

  Widget _body(ThemeData theme) {
    if (_loading) return const Center(child: CupertinoActivityIndicator(radius: 14));
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 12),
              CupertinoButton(onPressed: _load, child: const Text('جرّب تاني')),
            ],
          ),
        ),
      );
    }
    if (_rows.isEmpty) {
      return Center(
        child: Text(
          'مفيش مستخدمين مطابقين للبحث ده.',
          style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant),
        ),
      );
    }
    final counts = <String, int>{};
    for (final r in _rows) {
      counts[r.regionLabel] = (counts[r.regionLabel] ?? 0) + 1;
    }
    final regions = counts.entries.toList()
      ..sort((a, b) {
        if (a.key == 'غير معروف') return 1;
        if (b.key == 'غير معروف') return -1;
        return b.value.compareTo(a.value);
      });
    return Column(
      children: [
        _RegionSummary(regions: regions, total: _rows.length),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
            itemCount: _rows.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) => _UserTile(
              row: _rows[i],
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => AdminUserDetailScreen(user: _rows[i])),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// توزيع المستخدمين على المناطق: عدّاد بسيط من نفس الصفوف اللي فوق، من غير
/// أي طلب زيادة للسيرفر.
class _RegionSummary extends StatelessWidget {
  final List<MapEntry<String, int>> regions;
  final int total;
  const _RegionSummary({required this.regions, required this.total});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(14, 4, 14, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'المستخدمين حسب المنطقة ($total)',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final e in regions)
                _Chip(
                  text: '${e.key} ${e.value}',
                  color: e.key == 'غير معروف' ? const Color(0xFF8E8E93) : const Color(0xFF007AFF),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UserTile extends StatelessWidget {
  final AdminUserProfileRow row;
  final VoidCallback onTap;
  const _UserTile({required this.row, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtitle = row.profileIncomplete
        ? 'لسه مكمّلش'
        : [row.specialization, row.profession].where((e) => e.trim().isNotEmpty).join(' · ');
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              _Avatar(url: row.avatarUrl, name: row.displayName, radius: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            row.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: theme.colorScheme.onSurface),
                          ),
                        ),
                        if (row.blocked) ...[
                          const SizedBox(width: 6),
                          const _Chip(text: 'موقوف', color: Color(0xFFFF3B30)),
                        ],
                        if (row.region.trim().isNotEmpty) ...[
                          const SizedBox(width: 6),
                          _Chip(text: row.regionLabel, color: const Color(0xFF007AFF)),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: row.profileIncomplete ? const Color(0xFFFF9500) : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'آخر نشاط: ${_lastActive(row.lastSignIn)}',
                      style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const Icon(CupertinoIcons.chevron_back, size: 14),
            ],
          ),
        ),
      ),
    );
  }
}

class AdminUserDetailScreen extends StatefulWidget {
  final AdminUserProfileRow user;
  const AdminUserDetailScreen({Key? key, required this.user}) : super(key: key);

  @override
  State<AdminUserDetailScreen> createState() => _AdminUserDetailScreenState();
}

class _AdminUserDetailScreenState extends State<AdminUserDetailScreen> {
  bool _openingCv = false;

  Future<void> _openCv() async {
    setState(() => _openingCv = true);
    try {
      final res = await Supabase.instance.client.functions.invoke(
        'admin-user-cv',
        body: {'user_id': widget.user.id, 'seconds': 120},
      );
      final data = res.data;
      final url = (data is Map) ? data['url']?.toString() : null;
      if (url == null || url.isEmpty) {
        _toast('مفيش رابط للـ CV دلوقتي.');
        return;
      }
      final opened = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      if (!opened) _toast('مش قادر يفتح الـ CV على الجهاز ده.');
    } catch (e) {
      _toast('مش قادر يفتح الـ CV دلوقتي.');
    } finally {
      if (mounted) setState(() => _openingCv = false);
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final u = widget.user;
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(title: const Text('بروفايل المستخدم')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: theme.colorScheme.surface, borderRadius: BorderRadius.circular(22)),
            child: Column(
              children: [
                _Avatar(url: u.avatarUrl, name: u.displayName, radius: 40),
                const SizedBox(height: 10),
                Text(u.displayName, textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: theme.colorScheme.onSurface)),
                const SizedBox(height: 2),
                Text(u.email, style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
                if (u.specialization.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _Chip(text: u.specialization, color: const Color(0xFF007AFF)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          _Card(
            title: 'البروفايل',
            rows: [
              ('المنطقة', u.regionLabel),
              ('التخصص', u.specialization.trim().isEmpty ? 'لسه مكمّلش' : u.specialization),
              ('المسمى الوظيفي', u.profession.trim().isEmpty ? 'لسه مكمّلش' : u.profession),
              ('سنة التخرج', u.graduationYear?.toString() ?? 'لسه مكمّلش'),
              ('سنين الخبرة', u.yearsExperience?.toString() ?? 'لسه مكمّلش'),
            ],
          ),
          const SizedBox(height: 12),
          _Card(
            title: 'الخطة والاستخدام',
            rows: [
              ('الحالة', u.blocked ? 'موقوف' : 'شغال'),
              ('حد الاستخدام', u.capCents == null ? 'مفيش حد' : '${(u.capCents! / 100).toStringAsFixed(0)} دولار/شهر'),
              ('رسايل الشهر', '${u.monthCalls}'),
              ('تكلفة الشهر', '${(u.monthCents / 100).toStringAsFixed(2)} دولار'),
              ('اتسجل في', _date(u.createdAt)),
              ('آخر نشاط', _lastActive(u.lastSignIn)),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: theme.colorScheme.surface, borderRadius: BorderRadius.circular(18)),
            child: Row(
              children: [
                Icon(
                  u.hasCv ? CupertinoIcons.checkmark_seal_fill : CupertinoIcons.doc_text,
                  size: 20,
                  color: u.hasCv ? const Color(0xFF34C759) : theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    u.hasCv ? 'الـ CV مرفوع' : 'لسه مرفعش CV',
                    style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurface),
                  ),
                ),
                if (u.hasCv)
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    minSize: 0,
                    onPressed: _openingCv ? null : _openCv,
                    child: _openingCv
                        ? const CupertinoActivityIndicator(radius: 8)
                        : const Text('فتح', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  final String url;
  final String name;
  final double radius;
  const _Avatar({required this.url, required this.name, required this.radius});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? '؟' : trimmed.characters.first;
    return CircleAvatar(
      radius: radius,
      backgroundColor: theme.colorScheme.onSurface.withValues(alpha: 0.08),
      backgroundImage: url.trim().isEmpty ? null : NetworkImage(url),
      onBackgroundImageError: url.trim().isEmpty ? null : (_, __) {},
      child: url.trim().isEmpty
          ? Text(initial, style: TextStyle(fontSize: radius * 0.7, fontWeight: FontWeight.w700, color: theme.colorScheme.onSurfaceVariant))
          : null,
    );
  }
}

class _Chip extends StatelessWidget {
  final String text;
  final Color color;
  const _Chip({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
      child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
    );
  }
}

class _Card extends StatelessWidget {
  final String title;
  final List<(String, String)> rows;
  const _Card({required this.title, required this.rows});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: theme.colorScheme.surface, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: theme.colorScheme.onSurface)),
          const SizedBox(height: 8),
          for (final (label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(child: Text(label, style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant))),
                  Text(value, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

String _date(DateTime? d) {
  if (d == null) return 'مش معروف';
  final l = d.toLocal();
  return '${l.year}/${l.month.toString().padLeft(2, '0')}/${l.day.toString().padLeft(2, '0')}';
}

String _lastActive(DateTime? d) {
  if (d == null) return 'لسه مفتحش';
  final diff = DateTime.now().difference(d.toLocal());
  if (diff.inMinutes < 60) return 'من ${diff.inMinutes} دقيقة';
  if (diff.inHours < 24) return 'من ${diff.inHours} ساعة';
  if (diff.inDays < 30) return 'من ${diff.inDays} يوم';
  return _date(d);
}
