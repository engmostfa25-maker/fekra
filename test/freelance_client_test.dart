import 'package:flutter_test/flutter_test.dart';
import 'package:fekra/models/fekra_models.dart';

void main() {
  test('fuzzy client match', () {
    expect(sameClientName('مصطفى بالدهب', 'مصطفي بالدهب'), true);
    expect(sameClientName('مصطفى', 'مصطفى بالدهب'), true);
    expect(sameClientName('أحمد', 'احمد'), true);
    expect(sameClientName('أحمد', 'محمد'), false);
    expect(sameClientName('مصطفى بالدهب', 'مصطفى علي'), false);
  });
  test('grouping and totals', () {
    final d = DateTime(2026, 12, 5);
    FreelanceProject p(String id, String c, double t, double r) => FreelanceProject(
        id: id, client: c, title: 't$id', startDate: d, dueDate: d.add(const Duration(days: 3)), totalAmount: t, receivedAmount: r);
    final g = groupProjectsByClient([p('1', 'مصطفى بالدهب', 5000, 2000), p('2', 'مصطفي بالدهب', 3000, 1000), p('3', 'سامي', 800, 0)]);
    expect(g.length, 2);
    expect(g.first.projects.length, 2);
    expect(g.first.total, 8000);
    expect(g.first.remaining, 5000);
  });
}
