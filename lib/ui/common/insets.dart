import 'package:material_ui/material_ui.dart';

/// The bottom system inset (gesture bar / 3-button nav) the app draws under
/// because edge-to-edge is on. Scaffold removes the part its own
/// bottomNavigationBar covers, so this is only what is left to clear.
double bottomInset(BuildContext context) =>
    MediaQuery.viewPaddingOf(context).bottom;

/// [base] with the bottom system inset added. Use it for every scrollable's
/// explicit `padding` (an explicit padding replaces the automatic one).
EdgeInsets withBottomInset(BuildContext context, EdgeInsets base) =>
    base.copyWith(bottom: base.bottom + bottomInset(context));
