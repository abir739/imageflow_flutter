import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'app_routes.dart';

extension PopOrHome on BuildContext {
  /// Goes back, or home when this is the first screen (for example after
  /// opening its address directly on the web).
  void popOrHome() => canPop() ? pop() : go(AppRoutes.home);
}
