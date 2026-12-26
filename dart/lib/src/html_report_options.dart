/// Customizations for a standalone Cucumber HTML report.
///
/// CSS and JavaScript are trusted source code inserted without escaping.
/// The [title] and [icon] are escaped for their HTML contexts.
final class HtmlReportOptions {
  /// Creates options with the default report title and assets.
  const HtmlReportOptions({
    this.title = 'Cucumber',
    this.icon,
    this.css,
    this.customCss = '',
    this.script,
    this.customScript = '',
  });

  /// The page title as plain text.
  final String title;

  /// Favicon URL or data URL. Null uses the bundled icon.
  final String? icon;

  /// Replacement stylesheet. Null uses the bundled CSS.
  final String? css;

  /// Additional CSS inserted after the report stylesheet.
  final String customCss;

  /// Replacement script. Null uses the bundled renderer.
  final String? script;

  /// Additional JavaScript inserted after the renderer.
  final String customScript;
}
