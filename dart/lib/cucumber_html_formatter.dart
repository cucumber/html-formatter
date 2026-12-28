/// Renders Cucumber Messages as a standalone HTML report.
///
/// Write each envelope to a `MessagesToHtmlWriter`, then call `close()`
/// to finish the report without closing the underlying [StringSink].
library;

export 'src/html_report_options.dart';
export 'src/messages_to_html_writer.dart';
