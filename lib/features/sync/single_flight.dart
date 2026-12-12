/// عملية واحدة في نفس الوقت.
///
/// النداء اللي بييجي والعمليه شغالة بيستنى نفس العملية وبياخد نتيجتها
/// الحقيقية، بدل ما يرجع حالة قديمة من نص الطريق. اللي كان بيحصل قبل كده:
/// شاشة الدخول كانت بتسأل مزامنة تانية وهي شغالة، فتاخد false وتقول للمستخدم
/// "مش قادرين نجيب بيانات حسابك" رغم إن المزامنة نجحت.
class SingleFlight<T> {
  Future<T>? _running;

  bool get isRunning => _running != null;

  Future<T> run(Future<T> Function() body) {
    final running = _running;
    if (running != null) return running;
    final started = Future<T>.sync(body);
    _running = started.whenComplete(() {
      _running = null;
    });
    return _running!;
  }
}
