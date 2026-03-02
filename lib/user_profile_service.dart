
import 'package:shared_preferences/shared_preferences.dart';


const String _kUserInterestsKey = 'user_interests';

const List<String> availableInterests = [
  'Dining',
  'Study Areas',
  'Academic',
  'Events',
  'Sports & Fitness',
  'Administrative',
  'Historical Sites',
];

class UserProfileService {
  Future<List<String>> getPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_kUserInterestsKey) ?? ['Academic', 'Dining'];
  }


  Future<void> setPreferences(List<String> interests) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kUserInterestsKey, interests);
  }
}