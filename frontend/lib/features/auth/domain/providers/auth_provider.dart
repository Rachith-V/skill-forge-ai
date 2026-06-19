import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;

import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/storage_service.dart';
import '../../data/models/user_model.dart';
import '../../../skills/domain/providers/skills_provider.dart';
import '../../../goals/domain/providers/goals_provider.dart';
import '../../../habits/domain/providers/habits_provider.dart';

// Providers for core configurations
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('SharedPreferences must be overridden in main()');
});

final storageServiceProvider = Provider<StorageService>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return StorageService(prefs);
});

final dioClientProvider = Provider<DioClient>((ref) {
  final storage = ref.watch(storageServiceProvider);
  return DioClient(storage);
});

// Repository Provider
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final dioClient = ref.watch(dioClientProvider);
  final storageService = ref.watch(storageServiceProvider);
  return AuthRepository(dioClient, storageService);
});

// Auth Notifier Provider
final authNotifierProvider =
    StateNotifierProvider<AuthNotifier, AsyncValue<UserModel?>>((ref) {
  final repository = ref.watch(authRepositoryProvider);
  return AuthNotifier(repository, ref);
});


/// Dual-Mode Auth Repository: Uses Firebase if initialized, otherwise falls back to local JWT auth
class AuthRepository {
  final DioClient _client;
  final StorageService _storage;

  AuthRepository(this._client, this._storage);

  /// Checks if Firebase has been initialized successfully
  bool get _isFirebaseEnabled {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Authenticate with Firebase if enabled, otherwise fall back to local JWT endpoint
  Future<UserModel> login(String email, String password) async {
    if (_isFirebaseEnabled) {
      try {
        final credential = await fb.FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );

        final firebaseUser = credential.user;
        if (firebaseUser == null) {
          throw Exception("Firebase login returned null user.");
        }

        final token = await firebaseUser.getIdToken(true);
        if (token == null) {
          throw Exception("Failed to retrieve Firebase ID Token.");
        }

        await _storage.saveToken(token);
        return await getCurrentUser();
      } on fb.FirebaseAuthException catch (e) {
        throw Exception(e.message ?? 'Firebase Login Failed');
      } catch (e) {
        throw Exception(e.toString());
      }
    } else {
      // Local fallback: Call custom backend login
      try {
        final response = await _client.post(
          '/auth/login',
          data: {
            'username': email,
            'password': password,
          },
          options: Options(
            contentType: Headers.formUrlEncodedContentType,
          ),
        );

        final token = response.data['access_token'] as String;
        await _storage.saveToken(token);
        return await getCurrentUser();
      } on DioException catch (e) {
        final message = e.response?.data['detail'] ?? 'Local login failed';
        throw Exception(message);
      }
    }
  }

  /// Register user via Firebase if enabled, otherwise fall back to local database creation
  Future<UserModel> register(
    String email,
    String password,
    String? fullName,
  ) async {
    if (_isFirebaseEnabled) {
      try {
        final credential = await fb.FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );

        final firebaseUser = credential.user;
        if (firebaseUser == null) {
          throw Exception("Firebase registration returned null user.");
        }

        if (fullName != null && fullName.isNotEmpty) {
          await firebaseUser.updateDisplayName(fullName);
        }

        // Send Email Verification link asynchronously as a suggestion, but do NOT block login session
        try {
          await firebaseUser.sendEmailVerification();
        } catch (e) {
          debugPrint("Failed to send verification email: $e");
        }

        final token = await firebaseUser.getIdToken();
        if (token == null) {
          throw Exception("Failed to retrieve Firebase ID Token.");
        }

        await _storage.saveToken(token);

        // Tell backend to create/sync this user record
        final response = await _client.post(
          '/auth/register',
          data: {
            'email': email,
            'password': 'firebase-managed-auth',
            'full_name': fullName ?? firebaseUser.displayName,
          },
        );

        return UserModel.fromJson(response.data);
      } on fb.FirebaseAuthException catch (e) {
        throw Exception(e.message ?? 'Firebase Sign Up Failed');
      } catch (e) {
        throw Exception(e.toString());
      }
    } else {
      // Local fallback: Call custom backend register
      try {
        final response = await _client.post(
          '/auth/register',
          data: {
            'email': email,
            'password': password,
            'full_name': fullName,
          },
        );
        return UserModel.fromJson(response.data);
      } on DioException catch (e) {
        final message = e.response?.data['detail'] ?? 'Local sign up failed';
        throw Exception(message);
      }
    }
  }

  /// Retrieve authenticated user profile from local FastAPI backend using the current Firebase session token
  Future<UserModel> getCurrentUser() async {
    try {
      if (_isFirebaseEnabled) {
        final firebaseUser = fb.FirebaseAuth.instance.currentUser;
        if (firebaseUser != null) {
          final token = await firebaseUser.getIdToken();
          if (token != null) {
            await _storage.saveToken(token);
          }
        }
      }

      final response = await _client.get('/auth/me');
      return UserModel.fromJson(response.data);
    } on DioException catch (e) {
      final message = e.response?.data['detail'] ?? 'Failed to load backend session';
      throw Exception(message);
    } catch (e) {
      throw Exception(e.toString());
    }
  }

  /// Logout execution
  Future<void> logout() async {
    if (_isFirebaseEnabled) {
      await fb.FirebaseAuth.instance.signOut();
    }
    await _storage.clearToken();
  }
}


/// Auth state notifier keeping track of current logged-in user
class AuthNotifier extends StateNotifier<AsyncValue<UserModel?>> {
  final AuthRepository _repository;
  final Ref _ref;

  AuthNotifier(this._repository, this._ref) : super(const AsyncValue.data(null)) {
    checkAuthSession();
  }

  /// Checks if a session token exists and fetches user details if valid
  Future<void> checkAuthSession() async {
    state = const AsyncValue.loading();
    try {
      final user = await _repository.getCurrentUser();
      state = AsyncValue.data(user);
    } catch (e, stack) {
      state = AsyncValue.data(null);
    }
  }

  /// Login execution
  Future<void> login(String email, String password) async {
    state = const AsyncValue.loading();
    try {
      final user = await _repository.login(email, password);
      state = AsyncValue.data(user);
    } catch (e, stack) {
      state = const AsyncValue.data(null);
      rethrow;
    }
  }

  /// Registration execution
  Future<void> register(
    String email,
    String password,
    String? fullName,
  ) async {
    state = const AsyncValue.loading();
    try {
      final user = await _repository.register(email, password, fullName);
      state = AsyncValue.data(user);
    } catch (e, stack) {
      state = const AsyncValue.data(null);
      rethrow;
    }
  }

  /// Logout execution (Invalidates user specific providers to clear local cache)
  Future<void> logout() async {
    state = const AsyncValue.loading();
    try {
      await _repository.logout();
      
      // Invalidate providers to force them to reload on next login
      _ref.invalidate(userSkillsProvider);
      _ref.invalidate(goalsProvider);
      _ref.invalidate(habitsProvider);
      
      state = const AsyncValue.data(null);
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }
}
