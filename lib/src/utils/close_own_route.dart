import 'package:material_ui/material_ui.dart';

/// Closes the screen [context] belongs to, and only that one.
///
/// `Navigator.pop` closes whatever is on top. A call screen closes itself from
/// events that can arrive when another screen covers it: the screen of a call
/// answered and ended on the iPhone's own call page is built only when the app
/// comes back to the front, under the screen of the next call. Popping there
/// closed the new call and left the dead one on screen, its buttons ignored.
void closeOwnRoute(BuildContext context) {
  final route = ModalRoute.of(context);
  if (route == null || !route.isActive || route.isFirst) return;
  final navigator = Navigator.of(context);
  if (route.isCurrent) {
    navigator.pop();
  } else {
    navigator.removeRoute(route);
  }
}
