import 'package:flutter_test/flutter_test.dart';
import 'package:untaxpoint_admin/format.dart';

void main() {
  test('money formats integer cents', () {
    expect(money(0), '\$0.00');
    expect(money(123456), '\$1,234.56');
    expect(money(-5), '-\$0.05');
  });

  test('humanize turns snake_case into words', () {
    expect(humanize('capacity_reached'), 'Capacity reached');
  });
}
