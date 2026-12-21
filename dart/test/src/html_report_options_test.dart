import 'package:cucumber_html_formatter/src/html_report_options.dart';
import 'package:test/test.dart';

void main() {
  test('uses the default title and bundled assets', () {
    const options = HtmlReportOptions();
    expect(options.title, 'Cucumber');
    expect(options.icon, isNull);
    expect(options.css, isNull);
    expect(options.script, isNull);
    expect(options.customCss, isEmpty);
    expect(options.customScript, isEmpty);
  });
}
