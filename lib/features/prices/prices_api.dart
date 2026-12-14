import 'package:supabase_flutter/supabase_flutter.dart';

import 'prices_models.dart';

/// آخر لقطة أسعار. الشاشة بتقرا المخزّن على السيرفر، مش بتطلب من الـAPI.
abstract class PricesApi {
  Future<PriceSnapshot?> latest();
}

class SupabasePricesApi implements PricesApi {
  SupabasePricesApi([SupabaseClient? client])
      : supabase = client ?? Supabase.instance.client;

  final SupabaseClient supabase;

  @override
  Future<PriceSnapshot?> latest() async {
    final row = await supabase
        .from('price_snapshots')
        .select()
        .order('day', ascending: false)
        .limit(1)
        .maybeSingle();
    if (row == null) return null;
    return PriceSnapshot.fromRow(Map<String, dynamic>.from(row));
  }
}
