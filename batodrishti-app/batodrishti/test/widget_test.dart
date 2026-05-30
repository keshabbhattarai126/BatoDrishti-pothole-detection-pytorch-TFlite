import 'package:flutter_test/flutter_test.dart';

void main() {
  test('schema smoke test', () {
    const roles = {'government_officer', 'field_worker'};
    const statuses = {'assigned', 'in_progress', 'completed'};

    expect(roles.contains('field_worker'), isTrue);
    expect(statuses.contains('completed'), isTrue);
  });
}
