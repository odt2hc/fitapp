// ignore_for_file: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:js' as js;

void triggerWebAutoReload({
  required String targetKey,
  String versionLabel = '',
}) {
  try {
    if (js.context.hasProperty('fitappTriggerWebReload')) {
      js.context.callMethod('fitappTriggerWebReload', [targetKey, versionLabel]);
      return;
    }
  } catch (_) {}

  try {
    html.window.location.reload();
  } catch (_) {}
}

void checkWebVersionNow() {
  try {
    if (js.context.hasProperty('fitappCheckWebVersionNow')) {
      js.context.callMethod('fitappCheckWebVersionNow', []);
    }
  } catch (_) {}
}
