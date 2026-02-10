import 'package:get/get.dart';
import '../../domain/entities/processed_item.dart';
import '../../domain/usecases/watch_history_use_case.dart';

// Controller for the Home screen
// Manages home screen logic
// Responsibilities:
// - Expose the list of processed items from local storage
// - Handle navigation to capture, result, and history detail screens
// - React to changes in repositories via use cases
class HomeController extends GetxController {
  HomeController(this._watchHistoryUseCase);

  final WatchHistoryUseCase _watchHistoryUseCase;

  final RxList<ProcessedItem> items = <ProcessedItem>[].obs;

  @override
  void onInit() {
    super.onInit();
    _watchHistoryUseCase().listen(items.assignAll);
  }
}

