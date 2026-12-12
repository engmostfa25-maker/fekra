import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';


class AdminPanelScreen extends ConsumerStatefulWidget {
  const AdminPanelScreen({Key? key}) : super(key: key);

  static Future<void> show(BuildContext context) {
    return Navigator.of(context).push(
      CupertinoPageRoute(builder: (_) => const AdminPanelScreen()),
    );
  }

  @override
  ConsumerState<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends ConsumerState<AdminPanelScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  bool _isLoading = true;
  String? _errorMessage;

  // Stats
  int _totalUsers = 0;
  int _founderProCount = 0;
  int _activeProCount = 0;
  int _unusedCodesCount = 0;
  int _usedCodesCount = 0;
  List<Map<String, dynamic>> _codes = [];

  // Code Generation Form
  int _selectedDurationDays = 30;
  final TextEditingController _noteCtrl = TextEditingController();
  bool _isGenerating = false;
  Map<String, dynamic>? _lastGeneratedCode;

  // Search & Filter
  final TextEditingController _searchCodeCtrl = TextEditingController();
  final TextEditingController _searchUserCtrl = TextEditingController();
  List<Map<String, dynamic>> _searchedUsers = [];
  bool _isSearchingUsers = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadDashboardData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _noteCtrl.dispose();
    _searchCodeCtrl.dispose();
    _searchUserCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDashboardData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final res = await Supabase.instance.client.rpc(
        'admin_get_dashboard_data',
      );

      if (res is Map && res['success'] == true) {
        setState(() {
          _totalUsers = res['total_users'] ?? 0;
          _founderProCount = res['founder_pro_count'] ?? 0;
          _activeProCount = res['active_pro_count'] ?? 0;
          _unusedCodesCount = res['total_unused_codes'] ?? 0;
          _usedCodesCount = res['total_used_codes'] ?? 0;
          final rawCodes = res['codes'] as List? ?? [];
          _codes = rawCodes.map((c) => Map<String, dynamic>.from(c as Map)).toList();
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = res is Map ? res['error']?.toString() : 'تعذر تحميل بيانات الإدارة';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'تعذر الاتصال بخادم الإدارة في Supabase.\nتأكد من الإنترنت وتنفيذ ملف SQL للوحة الإدارة ثم أعد المحاولة.';
        });
      }
    }
  }

  Future<void> _generatePromoCode() async {
    setState(() => _isGenerating = true);
    final note = _noteCtrl.text.trim();

    try {
      final res = await Supabase.instance.client.rpc(
        'admin_generate_promo_code',
        params: {
          'p_duration_days': _selectedDurationDays,
          'p_note': note.isNotEmpty ? note : null,
        },
      );

      if (res is Map && res['success'] == true) {
        setState(() {
          _lastGeneratedCode = Map<String, dynamic>.from(res);
          _noteCtrl.clear();
        });
        HapticFeedback.heavyImpact();
        // Reload list in background
        _loadDashboardData();
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('خطأ في توليد الكود: ${res['error']}'),
              backgroundColor: const Color(0xFFEF4444),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذر توليد الكود على الخادم. تأكد من اتصالك بالإنترنت وتفعيل دالة التوليد في Supabase.'),
            backgroundColor: Color(0xFFEF4444),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  Future<void> _searchUsers() async {
    final query = _searchUserCtrl.text.trim();
    setState(() => _isSearchingUsers = true);

    try {
      final res = await Supabase.instance.client.rpc(
        'admin_search_and_manage_users',
        params: {
          'search_query': query,
          'action': 'search',
        },
      );

      if (res is Map && res['success'] == true) {
        final rawUsers = res['users'] as List? ?? [];
        setState(() {
          _searchedUsers = rawUsers.map((u) => Map<String, dynamic>.from(u as Map)).toList();
        });
      }
    } catch (e) {
      debugPrint('Search users warning: $e');
    } finally {
      if (mounted) setState(() => _isSearchingUsers = false);
    }
  }

  Future<void> _manuallyGrantPro(String userId, int days) async {
    try {
      await Supabase.instance.client.rpc(
        'admin_search_and_manage_users',
        params: {
          'search_query': '',
          'action': 'grant_pro',
          'target_user_id': userId,
          'grant_days': days,
        },
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم منح $days يوم بنجاح للمستخدم'),
          backgroundColor: const Color(0xFF10B981),
        ),
      );

      _searchUsers();
      _loadDashboardData();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('مقدرتش أمنح الاشتراك. جرّب تاني.'),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
    }
  }

  void _copy(String text, String message) {
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontFamily: 'Cairo')),
        backgroundColor: const Color(0xFF10B981),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _shareCodeToWhatsApp(String code, int durationDays) async {
    final durationLabel = durationDays >= 36500
        ? 'مدى الحياة (Lifetime)'
        : durationDays >= 365
            ? 'سنة كاملة (365 يوم)'
            : '$durationDays يوم';

    final text = '''
أهلاً بك في فكرة Pro! 🌟
تم تأكيد اشتراكك واستلام التحويل بنجاح.

كود التفعيل الخاص بك هو:
💎 $code 💎
المدة: $durationLabel

طريقة التفعيل:
1. افتح تطبيق فكرة
2. ادخل على الإعدادات -> باقة فكرة Pro
3. ضع الكود في خانة لديك كود تفعيل؟ واضغط تفعيل الآن.

استمتع بكافة مزايا الذكاء الاصطناعي والمكالمات الصوتية غير المحدودة! 🚀
''';

    final url = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}');
    try {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      await launchUrl(url, mode: LaunchMode.platformDefault);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: theme.colorScheme.surface,
          elevation: 0.5,
          leading: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () => Navigator.pop(context),
            child: const Icon(CupertinoIcons.back, size: 24),
          ),
          centerTitle: true,
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(CupertinoIcons.shield_lefthalf_fill, color: Color(0xFF007AFF), size: 20),
              SizedBox(width: 8),
              Flexible(
                child: Text(
                  'لوحة تحكم المالك • Admin Panel',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(CupertinoIcons.refresh),
              onPressed: _loadDashboardData,
              tooltip: 'تحديث البيانات',
            ),
          ],
          bottom: TabBar(
            controller: _tabController,
            labelColor: const Color(0xFF007AFF),
            unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
            indicatorColor: const Color(0xFF007AFF),
            indicatorWeight: 3,
            labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Cairo', fontSize: 13),
            tabs: const [
              Tab(text: 'الإحصائيات والتوليد'),
              Tab(text: 'سجل الأكواد'),
              Tab(text: 'إدارة المستخدمين'),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CupertinoActivityIndicator(radius: 14))
            : _errorMessage != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(CupertinoIcons.exclamationmark_triangle_fill, color: Color(0xFFEF4444), size: 48),
                          const SizedBox(height: 12),
                          Text(
                            _errorMessage!,
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: theme.colorScheme.onSurface),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          CupertinoButton.filled(
                            onPressed: _loadDashboardData,
                            child: const Text('إعادة المحاولة', style: TextStyle(fontFamily: 'Cairo')),
                          ),
                        ],
                      ),
                    ),
                  )
                : TabBarView(
                    controller: _tabController,
                    children: [
                      // Tab 1: Stats & Generator
                      _buildStatsAndGeneratorTab(theme, isDark),
                      // Tab 2: Codes List
                      _buildCodesListTab(theme, isDark),
                      // Tab 3: Users Management
                      _buildUsersTab(theme, isDark),
                    ],
                  ),
      ),
    );
  }

  Widget _buildStatsAndGeneratorTab(ThemeData theme, bool isDark) {
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        // Live Stats Grid
        Text(
          'الإحصائيات الحية للمنظومة 📊',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: theme.colorScheme.onSurface),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                title: 'إجمالي المسجلين',
                value: '$_totalUsers',
                icon: CupertinoIcons.person_3_fill,
                color: const Color(0xFF007AFF),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatCard(
                title: 'مشتركو Pro النشطين',
                value: '$_activeProCount',
                icon: CupertinoIcons.star_fill,
                color: const Color(0xFF10B981),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                title: 'المؤسسون (Founder)',
                value: '$_founderProCount / 50',
                icon: CupertinoIcons.rosette,
                color: const Color(0xFFFF9500),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatCard(
                title: 'أكواد متاحة / مستخدمة',
                value: '$_unusedCodesCount / $_usedCodesCount',
                icon: CupertinoIcons.ticket_fill,
                color: const Color(0xFF8B5CF6),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),

        // Quick Code Generator Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: isDark ? const Color(0xFF2E333D) : const Color(0xFFE5E7EB),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: const [
                  Icon(CupertinoIcons.wand_rays_inverse, color: Color(0xFF007AFF), size: 20),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'توليد كود تفعيل فوري (Promo Code)',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text('مدة التفعيل:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _DurationChip(
                    label: 'شهر (30 يوم)',
                    days: 30,
                    selected: _selectedDurationDays == 30,
                    onTap: () => setState(() => _selectedDurationDays = 30),
                  ),
                  _DurationChip(
                    label: 'سنة (365 يوم)',
                    days: 365,
                    selected: _selectedDurationDays == 365,
                    onTap: () => setState(() => _selectedDurationDays = 365),
                  ),
                  _DurationChip(
                    label: 'مدى الحياة',
                    days: 36500,
                    selected: _selectedDurationDays == 36500,
                    onTap: () => setState(() => _selectedDurationDays = 36500),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text('ملاحظة أو اسم العميل (اختياري للتعقب):', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 8),
              TextField(
                controller: _noteCtrl,
                decoration: InputDecoration(
                  hintText: 'مثال: مصطفى - فودافون كاش 010... (خطة سنوية)',
                  hintStyle: TextStyle(fontSize: 12, color: Colors.grey.shade400),
                  filled: true,
                  fillColor: theme.colorScheme.surfaceContainerHighest,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: CupertinoButton(
                  color: const Color(0xFF007AFF),
                  borderRadius: BorderRadius.circular(16),
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                  onPressed: _isGenerating ? null : _generatePromoCode,
                  child: _isGenerating
                      ? const CupertinoActivityIndicator(color: Colors.white)
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(CupertinoIcons.plus_circle_fill, color: Colors.white, size: 20),
                            SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'توليد كود التفعيل الآن',
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14, fontFamily: 'Cairo'),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),

        // Generated Code Popup Card
        if (_lastGeneratedCode != null) ...[
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.4), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF38BDF8).withValues(alpha: 0.15),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Icon(CupertinoIcons.sparkles, color: Color(0xFF38BDF8), size: 18),
                    SizedBox(width: 8),
                    Text(
                      'تم إنشاء كود التفعيل بنجاح! 🚀',
                      style: TextStyle(color: Color(0xFF38BDF8), fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: SelectableText(
                    _lastGeneratedCode!['code'] ?? '',
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: 2,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'المدة: ${_lastGeneratedCode!["duration_days"]} يوم'
                  '${_lastGeneratedCode!["note"] != null ? " • ${_lastGeneratedCode!["note"]}" : ""}',
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: CupertinoButton(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        onPressed: () => _copy(_lastGeneratedCode!['code'], 'تم نسخ كود التفعيل'),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(CupertinoIcons.doc_on_doc, color: Colors.white, size: 16),
                            SizedBox(width: 6),
                            Text('نسخ الكود', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13, fontFamily: 'Cairo')),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: CupertinoButton(
                        color: const Color(0xFF25D366),
                        borderRadius: BorderRadius.circular(12),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        onPressed: () => _shareCodeToWhatsApp(
                          _lastGeneratedCode!['code'],
                          _lastGeneratedCode!['duration_days'] ?? 30,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(CupertinoIcons.share, color: Colors.white, size: 16),
                            SizedBox(width: 6),
                            Text('إرسال للعميل', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13, fontFamily: 'Cairo')),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCodesListTab(ThemeData theme, bool isDark) {
    final search = _searchCodeCtrl.text.trim().toLowerCase();
    final filtered = _codes.where((c) {
      if (search.isEmpty) return true;
      final code = (c['code'] ?? '').toString().toLowerCase();
      final note = (c['note'] ?? '').toString().toLowerCase();
      final userName = (c['used_by_name'] ?? '').toString().toLowerCase();
      return code.contains(search) || note.contains(search) || userName.contains(search);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: TextField(
            controller: _searchCodeCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'ابحث بالكود، أو اسم العميل، أو الملاحظة...',
              hintStyle: TextStyle(fontSize: 12.5, color: Colors.grey.shade400),
              prefixIcon: const Icon(CupertinoIcons.search, size: 18),
              filled: true,
              fillColor: theme.colorScheme.surface,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    'لا توجد أكواد مطابقة للبحث',
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                  ),
                )
              : ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final item = filtered[i];
                    final isUsed = item['is_used'] == true;
                    final code = item['code'] ?? '';
                    final durationDays = item['duration_days'] ?? 30;
                    final note = item['note'];
                    final usedByName = item['used_by_name'];
                    final dateStr = (item['created_at'] ?? '').toString().split('T').first;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isDark ? const Color(0xFF2E333D) : const Color(0xFFE5E7EB),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: isUsed
                                  ? Colors.grey.withValues(alpha: 0.15)
                                  : const Color(0xFF10B981).withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              isUsed ? CupertinoIcons.check_mark_circled_solid : CupertinoIcons.ticket_fill,
                              color: isUsed ? Colors.grey : const Color(0xFF10B981),
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      code,
                                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 1),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: isUsed
                                            ? Colors.grey.withValues(alpha: 0.2)
                                            : const Color(0xFF10B981).withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        isUsed ? 'مُستخدم' : 'متاح للربط',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: isUsed ? Colors.grey : const Color(0xFF10B981),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '$durationDays يوم • أُنشئ $dateStr'
                                  '${note != null ? " • $note" : ""}'
                                  '${usedByName != null ? " • استُخدم بواسطة: $usedByName" : ""}',
                                  style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          if (!isUsed) ...[
                            IconButton(
                              icon: const Icon(CupertinoIcons.doc_on_doc, size: 18),
                              onPressed: () => _copy(code, 'تم نسخ الكود'),
                              tooltip: 'نسخ الكود',
                            ),
                            IconButton(
                              icon: const Icon(CupertinoIcons.share, size: 18, color: Color(0xFF25D366)),
                              onPressed: () => _shareCodeToWhatsApp(code, durationDays),
                              tooltip: 'مشاركة عبر واتساب',
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildUsersTab(ThemeData theme, bool isDark) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchUserCtrl,
                  decoration: InputDecoration(
                    hintText: 'ابحث بالاسم أو البريد أو رقم الموبايل...',
                    hintStyle: TextStyle(fontSize: 12.5, color: Colors.grey.shade400),
                    prefixIcon: const Icon(CupertinoIcons.search, size: 18),
                    filled: true,
                    fillColor: theme.colorScheme.surface,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                  onSubmitted: (_) => _searchUsers(),
                ),
              ),
              const SizedBox(width: 8),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                color: const Color(0xFF007AFF),
                borderRadius: BorderRadius.circular(14),
                onPressed: _searchUsers,
                child: _isSearchingUsers
                    ? const CupertinoActivityIndicator(color: Colors.white)
                    : const Text('بحث', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13, fontFamily: 'Cairo')),
              ),
            ],
          ),
        ),
        Expanded(
          child: _searchedUsers.isEmpty
              ? Center(
                  child: Text(
                    'قم بإدخال بريد أو رقم موبايل للبحث وإدارة الحساب',
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 13),
                  ),
                )
              : ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
                  itemCount: _searchedUsers.length,
                  itemBuilder: (ctx, i) {
                    final u = _searchedUsers[i];
                    final userId = u['id'] ?? '';
                    final fullName = u['full_name'] ?? 'بدون اسم';
                    final email = u['email'] ?? u['phone'] ?? 'غير محدد';
                    final tier = u['subscription_tier'] ?? 'free';
                    final expiresAt = (u['subscription_expires_at'] ?? '').toString().split('T').first;
                    final voiceCount = u['daily_voice_count'] ?? 0;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isDark ? const Color(0xFF2E333D) : const Color(0xFFE5E7EB),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: const Color(0xFF007AFF).withValues(alpha: 0.15),
                                child: Text(fullName.isNotEmpty ? fullName[0] : 'U', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF007AFF))),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(fullName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                    Text(email, style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant)),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: tier == 'pro' || tier == 'founder_pro'
                                      ? const Color(0xFF10B981).withValues(alpha: 0.15)
                                      : Colors.grey.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  tier.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: tier == 'pro' || tier == 'founder_pro' ? const Color(0xFF10B981) : Colors.grey,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'تاريخ الانتهاء: ${expiresAt.isNotEmpty ? expiresAt : "غير محدد"} • استخدام الصوت اليومي: $voiceCount',
                            style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: CupertinoButton(
                                  color: const Color(0xFF007AFF).withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  onPressed: () => _manuallyGrantPro(userId, 30),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.add,
                                          size: 13, color: Color(0xFF007AFF)),
                                      Text('منح شهر Pro',
                                          style: TextStyle(
                                              color: Color(0xFF007AFF),
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12,
                                              fontFamily: 'Cairo')),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: CupertinoButton(
                                  color: const Color(0xFF10B981).withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  onPressed: () => _manuallyGrantPro(userId, 365),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.add,
                                          size: 13, color: Color(0xFF10B981)),
                                      Text('منح سنة Pro',
                                          style: TextStyle(
                                              color: Color(0xFF10B981),
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12,
                                              fontFamily: 'Cairo')),
                                    ],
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
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? const Color(0xFF2E333D) : const Color(0xFFE5E7EB),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  title,
                  style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant, fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 16),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
          ),
        ],
      ),
    );
  }
}

class _DurationChip extends StatelessWidget {
  final String label;
  final int days;
  final bool selected;
  final VoidCallback onTap;

  const _DurationChip({
    required this.label,
    required this.days,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF007AFF) : Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.bold,
                fontSize: 11.5,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
