import 'package:flutter/material.dart';

import 'show_message.dart';

/// A one-time message a Cubit or Bloc asks the page to show.
///
/// Each one is a separate object on purpose (no `const`, no `==`): the same
/// error happening twice is two different states, so it is shown twice.
class Notice {
  Notice(this.title, this.message);

  final String title;
  final String message;

  void show(BuildContext context, {Color? backgroundColor}) =>
      showMessage(context, title, message, backgroundColor: backgroundColor);
}
