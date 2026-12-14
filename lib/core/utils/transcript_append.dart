/// ضم جزء جديد من الكلام على اللي قبله، مش استبداله.
///
/// المتعرّف على الصوت بيقفل الجزء الأول من الجملة ويرجع الجزء اللي بعده في
/// نتيجة جديدة لوحدها. أي مكان بيعمل `text = result.recognizedWords` بيمسح
/// أول الجملة، وده اللي كان بيحصل في الشات والصوت والفقاعة العائمة.
String appendTranscript(String existing, String segment) {
  final e = existing.trim();
  final s = segment.trim();
  if (s.isEmpty) return e;
  if (e.isEmpty) return s;
  return '$e $s';
}
