import 'package:flutter/foundation.dart';

class LeaderBoardDateItem extends ChangeNotifier {
  final List<String> timeFilters = ['24h', '7d', '30d', 'All'];
  int selected = 0;

  void toggle(int index) {
    selected = index;
    notifyListeners();
  }

  String get selectedFilter => timeFilters[selected];

}
