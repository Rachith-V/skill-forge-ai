import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';
import '../../../auth/domain/providers/auth_provider.dart';

class HabitModel {
  final int id;
  final String name;
  final String frequency;
  final int streak;
  final DateTime? lastCompletedAt;
  final int userId;

  HabitModel({
    required this.id,
    required this.name,
    required this.frequency,
    required this.streak,
    this.lastCompletedAt,
    required this.userId,
  });

  factory HabitModel.fromJson(Map<String, dynamic> json) {
    return HabitModel(
      id: json['id'] as int,
      name: json['name'] as String,
      frequency: json['frequency'] as String,
      streak: json['streak'] as int,
      lastCompletedAt: json['last_completed_at'] != null
          ? DateTime.parse(json['last_completed_at'] as String)
          : null,
      userId: json['user_id'] as int,
    );
  }

  bool get isCompletedToday {
    if (lastCompletedAt == null) return false;
    final now = DateTime.now().toUtc();
    final difference = now.difference(lastCompletedAt!.toUtc());
    // Checked in less than 12 hours ago
    return difference.inHours < 12;
  }
}

// User Habits Provider
final habitsProvider =
    StateNotifierProvider<HabitsNotifier, AsyncValue<List<HabitModel>>>((ref) {
  final dio = ref.watch(dioClientProvider);
  return HabitsNotifier(dio);
});

class HabitsNotifier extends StateNotifier<AsyncValue<List<HabitModel>>> {
  final DioClient _client;

  HabitsNotifier(this._client) : super(const AsyncValue.loading()) {
    fetchHabits();
  }

  Future<void> fetchHabits() async {
    state = const AsyncValue.loading();
    try {
      final response = await _client.get('/habits/');
      final data = response.data as List;
      final habits = data.map((json) => HabitModel.fromJson(json as Map<String, dynamic>)).toList();
      state = AsyncValue.data(habits);
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }

  Future<void> createHabit(String name) async {
    try {
      final response = await _client.post(
        '/habits/',
        data: {'name': name, 'frequency': 'daily'},
      );
      final newHabit = HabitModel.fromJson(response.data);

      state.whenData((currentHabits) {
        state = AsyncValue.data([...currentHabits, newHabit]);
      });
    } catch (e) {
      throw Exception('Failed to create habit: $e');
    }
  }

  Future<void> checkIn(int habitId) async {
    try {
      final response = await _client.post('/habits/check-in/$habitId');
      final updated = HabitModel.fromJson(response.data);

      state.whenData((currentHabits) {
        state = AsyncValue.data(
          currentHabits.map((h) => h.id == habitId ? updated : h).toList(),
        );
      });
    } catch (e) {
      throw Exception('Failed check-in: $e');
    }
  }
}
