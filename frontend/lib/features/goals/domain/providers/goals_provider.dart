import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';
import '../../../auth/domain/providers/auth_provider.dart';

class GoalModel {
  final int id;
  final String title;
  final DateTime targetDate;
  final String status;
  final int progress;
  final int userId;
  final int? skillId;

  GoalModel({
    required this.id,
    required this.title,
    required this.targetDate,
    required this.status,
    required this.progress,
    required this.userId,
    this.skillId,
  });

  factory GoalModel.fromJson(Map<String, dynamic> json) {
    return GoalModel(
      id: json['id'] as int,
      title: json['title'] as String,
      targetDate: DateTime.parse(json['target_date'] as String),
      status: json['status'] as String,
      progress: json['progress'] as int,
      userId: json['user_id'] as int,
      skillId: json['skill_id'] as int?,
    );
  }
}

// User Goals Provider
final goalsProvider =
    StateNotifierProvider<GoalsNotifier, AsyncValue<List<GoalModel>>>((ref) {
  final dio = ref.watch(dioClientProvider);
  return GoalsNotifier(dio);
});

class GoalsNotifier extends StateNotifier<AsyncValue<List<GoalModel>>> {
  final DioClient _client;

  GoalsNotifier(this._client) : super(const AsyncValue.loading()) {
    fetchGoals();
  }

  Future<void> fetchGoals() async {
    state = const AsyncValue.loading();
    try {
      final response = await _client.get('/goals/');
      final data = response.data as List;
      final goals = data.map((json) => GoalModel.fromJson(json as Map<String, dynamic>)).toList();
      state = AsyncValue.data(goals);
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }

  Future<void> updateGoalProgress(int goalId, int progress, {String? status}) async {
    try {
      final response = await _client.put(
        '/goals/update/$goalId',
        data: {'progress': progress, 'status': status},
      );
      final updated = GoalModel.fromJson(response.data);

      state.whenData((currentGoals) {
        state = AsyncValue.data(
          currentGoals.map((g) => g.id == goalId ? updated : g).toList(),
        );
      });
    } catch (e) {
      throw Exception('Failed to update goal: $e');
    }
  }

  Future<void> enrollInRoadmap(String topic, List<String> steps) async {
    try {
      final response = await _client.post(
        '/goals/enroll',
        data: {
          'topic': topic,
          'steps': steps,
          'duration_days_per_step': 5,
        },
      );
      
      final data = response.data as List;
      final newGoals = data.map((json) => GoalModel.fromJson(json as Map<String, dynamic>)).toList();

      state.whenData((currentGoals) {
        state = AsyncValue.data([...currentGoals, ...newGoals]);
      });
    } catch (e) {
      throw Exception('Failed to enroll in roadmap: $e');
    }
  }
}
