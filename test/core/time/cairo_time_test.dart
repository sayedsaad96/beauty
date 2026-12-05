import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/core/time/date_formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(initializeTimeFormatting);

  test('AT-17 renders Cairo spring DST transition from UTC instants', () {
    expect(
      formatBranchDateTime(
        DateTime.utc(2026, 4, 23, 21, 59),
        pattern: 'yyyy-MM-dd HH:mm',
      ),
      '٢٠٢٦-٠٤-٢٣ ٢٣:٥٩',
    );
    expect(
      formatBranchDateTime(
        DateTime.utc(2026, 4, 23, 22),
        pattern: 'yyyy-MM-dd HH:mm',
      ),
      '٢٠٢٦-٠٤-٢٤ ٠١:٠٠',
    );
  });

  test('AT-17 renders Cairo autumn DST transition from UTC instants', () {
    expect(
      formatBranchDateTime(
        DateTime.utc(2026, 10, 29, 20, 59),
        pattern: 'yyyy-MM-dd HH:mm',
      ),
      '٢٠٢٦-١٠-٢٩ ٢٣:٥٩',
    );
    expect(
      formatBranchDateTime(
        DateTime.utc(2026, 10, 29, 21),
        pattern: 'yyyy-MM-dd HH:mm',
      ),
      '٢٠٢٦-١٠-٢٩ ٢٣:٠٠',
    );
  });

  test('renders in the named branch zone, independent of device zone', () {
    expect(
      formatBranchDateTime(
        DateTime.utc(2026, 4, 23, 22),
        timeZone: 'Asia/Tokyo',
        pattern: 'yyyy-MM-dd HH:mm',
      ),
      '٢٠٢٦-٠٤-٢٤ ٠٧:٠٠',
    );
  });

  test('rejects non-UTC inputs and unknown zones', () {
    expect(() => toBranchTime(DateTime(2026)), throwsArgumentError);
    expect(
      () => toBranchTime(DateTime.utc(2026), timeZone: 'Invalid/Zone'),
      throwsA(isA<Object>()),
    );
  });
}
