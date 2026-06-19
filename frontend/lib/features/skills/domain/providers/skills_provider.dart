import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';
import '../../../auth/domain/providers/auth_provider.dart';

class SkillModel {
  final int id;
  final String name;
  final String? description;
  final String? category;

  SkillModel({required this.id, required this.name, this.description, this.category});

  factory SkillModel.fromJson(Map<String, dynamic> json) {
    return SkillModel(
      id: json['id'] as int,
      name: json['name'] as String,
      description: json['description'] as String?,
      category: json['category'] as String?,
    );
  }
}

class UserSkillModel {
  final int userId;
  final int skillId;
  final String proficiency;
  final String skillName;
  final String? category;
  final DateTime acquiredAt;

  UserSkillModel({
    required this.userId,
    required this.skillId,
    required this.proficiency,
    required this.skillName,
    this.category,
    required this.acquiredAt,
  });

  factory UserSkillModel.fromJson(Map<String, dynamic> json) {
    return UserSkillModel(
      userId: json['user_id'] as int,
      skillId: json['skill_id'] as int,
      proficiency: json['proficiency'] as String,
      skillName: json['skill_name'] as String,
      category: json['category'] as String?,
      acquiredAt: DateTime.parse(json['acquired_at'] as String),
    );
  }
}

// Global Skills Directory Provider
final skillsDirectoryProvider = FutureProvider<List<SkillModel>>((ref) async {
  final dio = ref.watch(dioClientProvider);
  final response = await dio.get('/skills/directory');
  final data = response.data as List;
  return data.map((json) => SkillModel.fromJson(json as Map<String, dynamic>)).toList();
});

// User Skills Provider
final userSkillsProvider =
    StateNotifierProvider<UserSkillsNotifier, AsyncValue<List<UserSkillModel>>>((ref) {
  final dio = ref.watch(dioClientProvider);
  return UserSkillsNotifier(dio);
});

class UserSkillsNotifier extends StateNotifier<AsyncValue<List<UserSkillModel>>> {
  final DioClient _client;

  UserSkillsNotifier(this._client) : super(const AsyncValue.loading()) {
    fetchUserSkills();
  }

  Future<void> fetchUserSkills() async {
    state = const AsyncValue.loading();
    try {
      final response = await _client.get('/skills/');
      final data = response.data as List;
      final skills = data.map((json) => UserSkillModel.fromJson(json as Map<String, dynamic>)).toList();
      state = AsyncValue.data(skills);
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }

  Future<void> addSkill(int skillId, String proficiency) async {
    try {
      final response = await _client.post(
        '/skills/add',
        data: {'skill_id': skillId, 'proficiency': proficiency},
      );
      final newSkill = UserSkillModel.fromJson(response.data);
      
      state.whenData((currentSkills) {
        state = AsyncValue.data([...currentSkills, newSkill]);
      });
    } catch (e) {
      throw Exception('Failed to add skill: $e');
    }
  }

  Future<void> updateProficiency(int skillId, String proficiency) async {
    try {
      final response = await _client.put(
        '/skills/update/$skillId',
        data: {'proficiency': proficiency},
      );
      final updated = UserSkillModel.fromJson(response.data);

      state.whenData((currentSkills) {
        state = AsyncValue.data(
          currentSkills.map((us) => us.skillId == skillId ? updated : us).toList(),
        );
      });
    } catch (e) {
      throw Exception('Failed to update proficiency: $e');
    }
  }
}
