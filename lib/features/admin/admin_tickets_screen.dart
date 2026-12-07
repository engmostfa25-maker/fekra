import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// صف من admin_list_support_tickets.
class AdminTicket {
  final String id;
  final String userId;
  final String email;
  final String message;
  final String appVersion;
  final String platform;
  final String status;
  final DateTime? createdAt;
  final DateTime? handledAt;

  const AdminTicket({
    required this.id,
    required this.userId,
    required this.email,
    required this.message,
    required this.appVersion,
    required this.platform,
    required this.status,
    this.createdAt,
    this.handledAt,
  });

  bool get isHandled => status == 'handled';

  static DateTime? _date(Object? v) =>
      v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

  factory AdminTicket.fromMap(Map<String, dynamic> m) => AdminTicket(
        id: (m['id'] ?? '').toString(),
        userId: (m['user_id'] ?? '').toString(),
        email: (m['email'] ?? '')?.toString() ?? '',
        message: (m['message'] ?? '').toString(),
        appVersion: (m['app_version'] ?? '')?.toString() ?? '',
        platform: (m['platform'] ?? '')?.toString() ?? '',
        status: (m['status'] ?? 'open').toString(),
        createdAt: _date(m['created_at']),
        handledAt: _date(m['handled_at']),
      );
}

/// تذاكر الدعم: القراءة والتحديث من دوال السيرفر اللي بتتحقق من الأدمن،
/// مفيش مفتاح خدمة في التطبيق.
class AdminTicketsScreen extends StatefulWidget {
  const AdminTicketsScreen({Key? key}) : super(key: key);

  @override
  State<AdminTicketsScreen> createState() => _AdminTicketsScreenState();
}

class _AdminTicketsScreenState extends State<AdminTicketsScreen> {
  List<AdminTicket> _tickets = const [];
  bool _loading = true;
  String? _error;
  String _filter = 'open';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await Supabase.instance.client.rpc(
        'admin_list_support_tickets',
        params: {'p_status': _filter == 'all' ? '' : _filter, 'p_limit': 200},
      );
      final rows = (data as List)
          .map((e) => AdminTicket.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (!mounted) return;
      setState(() {
        _tickets = rows;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is PostgrestException && e.message.contains('not_admin')
            ? 'الحساب ده مش أدمن.'
            : 'مش قادر أجيب التذاكر دلوقتي.';
      });
    }
  }

  Future<void> _setStatus(AdminTicket t, String status) async {
    try {
      await Supabase.instance.client.rpc(
        'admin_set_ticket_status',
        params: {'p_id': t.id, 'p_status': status},
      );
      await _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('مش قادر أحدّث التذكرة.')),
      );
    }
  }

  String _when(DateTime? d) {
    if (d == null) return '';
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('تذاكر الدعم'),
        actions: [
          IconButton(
            icon: const Icon(CupertinoIcons.refresh),
            onPressed: _load,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: Row(
              children: [
                for (final f in const [
                  ('open', 'مفتوحة'),
                  ('handled', 'اتظبطت'),
                  ('all', 'الكل'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text(f.$2),
                      selected: _filter == f.$1,
                      onSelected: (_) {
                        setState(() => _filter = f.$1);
                        _load();
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CupertinoActivityIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(_error!, textAlign: TextAlign.center),
                        ),
                      )
                    : _tickets.isEmpty
                        ? Center(
                            child: Text(
                              _filter == 'open' ? 'مفيش تذاكر مفتوحة' : 'مفيش تذاكر هنا',
                              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                            itemCount: _tickets.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, i) {
                              final t = _tickets[i];
                              return Container(
                                padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.surface,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: t.isHandled
                                        ? theme.colorScheme.onSurface.withValues(alpha: 0.08)
                                        : const Color(0xFFFF9500).withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            t.email.isEmpty ? t.userId : t.email,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: theme.colorScheme.onSurface,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          t.isHandled ? 'اتظبطت' : 'مفتوحة',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: t.isHandled
                                                ? const Color(0xFF34C759)
                                                : const Color(0xFFFF9500),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      t.message,
                                      style: TextStyle(
                                        fontSize: 13,
                                        height: 1.5,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${_when(t.createdAt)} • ${t.platform} ${t.appVersion}',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              color: theme.colorScheme.onSurfaceVariant,
                                            ),
                                          ),
                                        ),
                                        CupertinoButton(
                                          padding: const EdgeInsets.symmetric(horizontal: 10),
                                          minSize: 0,
                                          onPressed: () => _setStatus(
                                              t, t.isHandled ? 'open' : 'handled'),
                                          child: Text(
                                            t.isHandled ? 'رجّعها مفتوحة' : 'اتظبطت',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFF007AFF),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
