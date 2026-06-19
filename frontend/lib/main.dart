import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';

import 'features/auth/domain/providers/auth_provider.dart';
import 'features/auth/data/models/user_model.dart';
import 'features/skills/domain/providers/skills_provider.dart';
import 'features/goals/domain/providers/goals_provider.dart';
import 'features/habits/domain/providers/habits_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint("Firebase initialization info/error: $e");
  }

  final sharedPreferences = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sharedPreferences),
      ],
      child: const SkillForgeApp(),
    ),
  );
}

class SkillForgeApp extends ConsumerWidget {
  const SkillForgeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authNotifierProvider);

    return MaterialApp(
      title: 'SkillForge',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        fontFamily: 'Roboto',
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6366F1), // Indigo
          secondary: const Color(0xFFEC4899), // Pink
          tertiary: const Color(0xFF10B981), // Emerald
          background: const Color(0xFF0F172A), // Slate 900
          surface: const Color(0xFF1E293B), // Slate 800
          brightness: Brightness.dark,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF1E293B),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFF334155), width: 1.5),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFF818CF8), width: 2.0),
          ),
          labelStyle: const TextStyle(color: Color(0xFF94A3B8)),
          floatingLabelStyle: const TextStyle(color: Color(0xFF818CF8)),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF6366F1),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            elevation: 4,
          ),
        ),
      ),
      home: authState.when(
        data: (user) {
          if (user != null) {
            return DashboardScreen(userEmail: user.email, fullName: user.fullName);
          }
          return const LoginScreen();
        },
        loading: () => const Scaffold(
          body: Center(
            child: CircularProgressIndicator(color: Color(0xFF6366F1)),
          ),
        ),
        error: (error, _) => Scaffold(
          body: Center(
            child: Text('Initialization Error: $error'),
          ),
        ),
      ),
    );
  }
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _fullNameController = TextEditingController();
  
  bool _isSignUp = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _fullNameController.dispose();
    super.dispose();
  }

  void _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final fullName = _fullNameController.text.trim();

    try {
      if (_isSignUp) {
        await ref.read(authNotifierProvider.notifier).register(email, password, fullName.isEmpty ? null : fullName);
        if (mounted) {
          await showDialog(
            context: context,
            builder: (context) => AlertDialog(
              backgroundColor: const Color(0xFF1E293B),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: Color(0xFF334155)),
              ),
              title: const Row(
                children: [
                  Icon(Icons.mark_email_read_rounded, color: Color(0xFF10B981)),
                  SizedBox(width: 10),
                  Text('Verification Sent', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                ],
              ),
              content: Text(
                'Your account was created successfully! We have sent a verification email to $email. You can verify it whenever you get a chance.',
                style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: const Text(
                    'OK',
                    style: TextStyle(color: Color(0xFF818CF8), fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          );
        }
      } else {
        await ref.read(authNotifierProvider.notifier).login(email, password);
      }
    } catch (e) {
      if (mounted) {
        final errorStr = e.toString().toLowerCase();
        if (errorStr.contains('already exists') ||
            errorStr.contains('already in use') ||
            errorStr.contains('email-already-in-use')) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (context) => AlertDialog(
              backgroundColor: const Color(0xFF1E293B),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: Color(0xFF334155)),
              ),
              title: const Row(
                children: [
                  Icon(Icons.info_outline_rounded, color: Color(0xFF818CF8)),
                  SizedBox(width: 10),
                  Text('Account Exists', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                ],
              ),
              content: const Text(
                'This email address is already registered. Please navigate to the sign-in screen to log in.',
                style: TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    setState(() {
                      _isSignUp = false;
                    });
                  },
                  child: const Text(
                    'Go to Sign In',
                    style: TextStyle(color: Color(0xFF818CF8), fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          );
        } else {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              backgroundColor: const Color(0xFF1E293B),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: Color(0xFF334155)),
              ),
              title: const Row(
                children: [
                  Icon(Icons.error_outline_rounded, color: Colors.redAccent),
                  SizedBox(width: 10),
                  Text('Authentication Error', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                ],
              ),
              content: Text(
                e.toString().replaceAll('Exception:', '').trim(),
                style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(
                    'OK',
                    style: TextStyle(color: Color(0xFF818CF8), fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF0F172A),
                    Color(0xFF1E1B4B),
                    Color(0xFF311042),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: -150,
            left: -150,
            child: Container(
              width: 400,
              height: 400,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF6366F1).withOpacity(0.15),
                    blurRadius: 120,
                    spreadRadius: 80,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: -100,
            right: -100,
            child: Container(
              width: 400,
              height: 400,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFEC4899).withOpacity(0.15),
                    blurRadius: 120,
                    spreadRadius: 80,
                  ),
                ],
              ),
            ),
          ),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.insights_rounded, size: 64, color: Color(0xFF818CF8)),
                      const SizedBox(height: 16),
                      Text(
                        'SkillForge',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.5,
                          foreground: Paint()
                            ..shader = const LinearGradient(
                              colors: [Color(0xFF818CF8), Color(0xFFEC4899)],
                            ).createShader(const Rect.fromLTWH(0.0, 0.0, 200.0, 70.0)),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Personal Learning & Project Space for Developers',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFF94A3B8), fontSize: 14, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 32),
                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E293B).withOpacity(0.65),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: const Color(0xFF334155).withOpacity(0.5), width: 1.5),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.3),
                              blurRadius: 24,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              _isSignUp ? 'Create Account' : 'Sign In',
                              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                            const SizedBox(height: 24),
                            if (_isSignUp) ...[
                              TextFormField(
                                controller: _fullNameController,
                                decoration: const InputDecoration(
                                  labelText: 'Full Name',
                                  prefixIcon: Icon(Icons.person_outline, color: Color(0xFF64748B)),
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            TextFormField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              validator: (val) {
                                if (val == null || val.isEmpty) return 'Please enter email';
                                final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
                                if (!emailRegex.hasMatch(val.trim())) {
                                  return 'Please enter a valid email address (e.g. user@domain.com)';
                                }
                                return null;
                              },
                              decoration: const InputDecoration(
                                labelText: 'Email Address',
                                prefixIcon: Icon(Icons.email_outlined, color: Color(0xFF64748B)),
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              validator: (val) {
                                if (val == null || val.isEmpty) return 'Please enter password';
                                if (val.length < 6) return 'Password must be at least 6 characters';
                                return null;
                              },
                              decoration: InputDecoration(
                                labelText: 'Password',
                                prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF64748B)),
                                suffixIcon: IconButton(
                                  icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility, color: const Color(0xFF64748B)),
                                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                ),
                              ),
                            ),
                            const SizedBox(height: 28),
                            ElevatedButton(
                              onPressed: authState.isLoading ? null : _submit,
                              child: authState.isLoading
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                                    )
                                  : Text(_isSignUp ? 'Sign Up' : 'Log In', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                            ),
                            if (!_isSignUp) ...[
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF312E81).withOpacity(0.3),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: const Color(0xFF4338CA).withOpacity(0.4), width: 1),
                                ),
                                child: const Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Quick Demo Account:', style: TextStyle(color: Color(0xFFC7D2FE), fontSize: 12, fontWeight: FontWeight.bold)),
                                    SizedBox(height: 2),
                                    Text('Email: demo@skillforge.com\nPassword: Password123', style: TextStyle(color: Color(0xFFA5B4FC), fontSize: 11)),
                                  ],
                                ),
                              ),
                            ]
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      TextButton(
                        onPressed: () => setState(() {
                          _isSignUp = !_isSignUp;
                          _formKey.currentState?.reset();
                        }),
                        child: Text(_isSignUp ? 'Already have an account? Sign In' : "Don't have an account? Sign Up", style: const TextStyle(color: Color(0xFF818CF8), fontWeight: FontWeight.w600)),
                      ),
                      if (authState.hasError) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF991B1B).withOpacity(0.35),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFDC2626).withOpacity(0.5)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline, color: Color(0xFFFCA5A5)),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text('Auth Error: ${authState.error.toString().replaceAll('Exception:', '')}', style: const TextStyle(color: Color(0xFFFEE2E2), fontSize: 13)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DashboardScreen extends ConsumerStatefulWidget {
  final String userEmail;
  final String? fullName;

  const DashboardScreen({super.key, required this.userEmail, this.fullName});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 600;

    // Dynamic navigation tabs
    final List<Widget> screens = [
      _buildDashboardHome(isMobile),
      _buildAIRoadmaps(isMobile),
      _buildSkillsBoard(isMobile),
      _buildGoalsScreen(),
      _buildHabitsScreen(),
    ];

    if (isMobile) {
      return Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        body: SafeArea(child: screens[_selectedIndex]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) => setState(() => _selectedIndex = index),
          backgroundColor: const Color(0xFF1E293B),
          indicatorColor: const Color(0xFF818CF8).withOpacity(0.2),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Dashboard'),
            NavigationDestination(icon: Icon(Icons.rocket_outlined), selectedIcon: Icon(Icons.rocket_launch), label: 'AI Coach'),
            NavigationDestination(icon: Icon(Icons.star_outline), selectedIcon: Icon(Icons.star), label: 'Skills'),
            NavigationDestination(icon: Icon(Icons.checklist_outlined), selectedIcon: Icon(Icons.checklist), label: 'Goals'),
            NavigationDestination(icon: Icon(Icons.check_circle_outline), selectedIcon: Icon(Icons.check_circle), label: 'Habits'),
          ],
        ),
      );
    } else {
      return Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        body: Row(
          children: [
            // Sidebar Navigation Rail (Sleek design)
            NavigationRail(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (index) => setState(() => _selectedIndex = index),
              backgroundColor: const Color(0xFF1E293B),
              labelType: NavigationRailLabelType.all,
              selectedIconTheme: const IconThemeData(color: Color(0xFF818CF8)),
              selectedLabelTextStyle: const TextStyle(color: Color(0xFF818CF8), fontWeight: FontWeight.bold, fontSize: 12),
              unselectedIconTheme: const IconThemeData(color: Color(0xFF64748B)),
              unselectedLabelTextStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 11),
              trailing: Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 24.0),
                    child: IconButton(
                      icon: const Icon(Icons.logout_rounded, color: Color(0xFFEF4444)),
                      tooltip: 'Logout',
                      onPressed: () => ref.read(authNotifierProvider.notifier).logout(),
                    ),
                  ),
                ),
              ),
              destinations: const [
                NavigationRailDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: Text('Dashboard')),
                NavigationRailDestination(icon: Icon(Icons.rocket_outlined), selectedIcon: Icon(Icons.rocket_launch), label: Text('AI Coach')),
                NavigationRailDestination(icon: Icon(Icons.star_outline), selectedIcon: Icon(Icons.star), label: Text('Skills')),
                NavigationRailDestination(icon: Icon(Icons.checklist_outlined), selectedIcon: Icon(Icons.checklist), label: Text('Goals')),
                NavigationRailDestination(icon: Icon(Icons.check_circle_outline), selectedIcon: Icon(Icons.check_circle), label: Text('Habits')),
              ],
            ),
            const VerticalDivider(thickness: 1, width: 1, color: Color(0xFF334155)),
            Expanded(child: screens[_selectedIndex]),
          ],
        ),
      );
    }
  }

  // ==========================================
  // TAB 1: DASHBOARD HOME SCREEN
  // ==========================================
  Widget _buildDashboardHome(bool isMobile) {
    final skillsAsync = ref.watch(userSkillsProvider);
    final goalsAsync = ref.watch(goalsProvider);
    final habitsAsync = ref.watch(habitsProvider);

    final goalProgressCard = Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4F46E5).withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 6),
          )
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Overall Goal Progress',
                  style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w500, letterSpacing: 0.5),
                ),
                const SizedBox(height: 8),
                goalsAsync.when(
                  data: (goals) {
                    if (goals.isEmpty) {
                      return const Text(
                        'No Active Goals',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                      );
                    }
                    final totalProgress = goals.map((g) => g.progress).reduce((a, b) => a + b);
                    final avgProgress = (totalProgress / goals.length).round();
                    return Text(
                      '$avgProgress% Complete',
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.white),
                    );
                  },
                  loading: () => const Text('--', style: TextStyle(fontSize: 26, color: Colors.white)),
                  error: (_, __) => const Text('Error', style: TextStyle(fontSize: 26, color: Colors.white)),
                ),
              ],
            ),
          ),
          const Icon(Icons.analytics_outlined, size: 44, color: Colors.white70),
        ],
      ),
    );

    final metricsRow = Row(
      children: [
        Expanded(
          child: _buildMetricCard(
            'Habit Streak',
            habitsAsync.when(
              data: (habits) => habits.isEmpty ? '0 days' : '${habits.map((h) => h.streak).reduce((a, b) => a > b ? a : b)} days',
              loading: () => '...',
              error: (_, __) => 'Error',
            ),
            Icons.local_fire_department_rounded,
            Colors.orangeAccent,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _buildMetricCard(
            'Skills Tracked',
            skillsAsync.when(
              data: (skills) => '${skills.length} skills',
              loading: () => '...',
              error: (_, __) => 'Error',
            ),
            Icons.insights_rounded,
            const Color(0xFF10B981),
          ),
        ),
      ],
    );

    final habitsCheckCard = Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Quick Habits Check', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          habitsAsync.when(
            data: (habits) {
              if (habits.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8.0),
                  child: Text('Add habits in the Habits tab.', style: TextStyle(color: Color(0xFF64748B), fontSize: 13)),
                );
              }
              return ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: habits.take(3).length,
                itemBuilder: (context, idx) {
                  final habit = habits[idx];
                  return CheckboxListTile(
                    value: habit.isCompletedToday,
                    title: Text(habit.name, style: const TextStyle(fontSize: 13, color: Color(0xFFE2E8F0))),
                    onChanged: habit.isCompletedToday ? null : (_) {
                      ref.read(habitsProvider.notifier).checkIn(habit.id);
                    },
                    activeColor: const Color(0xFF818CF8),
                    checkColor: Colors.white,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                  );
                },
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Text('Error: $err'),
          )
        ],
      ),
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Workspace Dashboard', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: isMobile
            ? [
                IconButton(
                  icon: const Icon(Icons.logout_rounded, color: Color(0xFFEF4444)),
                  tooltip: 'Logout',
                  onPressed: () => ref.read(authNotifierProvider.notifier).logout(),
                ),
                const SizedBox(width: 8),
              ]
            : null,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Welcome back, ${widget.fullName ?? widget.userEmail.split('@')[0]} 👋',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, letterSpacing: -0.5),
            ),
            const SizedBox(height: 6),
            const Text('Here is your development progress for today.', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13)),
            const SizedBox(height: 28),
            isMobile
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      goalProgressCard,
                      const SizedBox(height: 20),
                      metricsRow,
                      const SizedBox(height: 20),
                      habitsCheckCard,
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: Column(
                          children: [
                            goalProgressCard,
                            const SizedBox(height: 24),
                            metricsRow,
                          ],
                        ),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        flex: 2,
                        child: habitsCheckCard,
                      ),
                    ],
                  ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricCard(String title, String val, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 12),
          Text(
            val,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // ==========================================
  // TAB 2: AI GENERATOR (INTERACTIVE WORKSPACE)
  // ==========================================
  final _aiTopicController = TextEditingController();
  bool _isGeneratingRoadmap = false;
  Map<String, dynamic>? _generatedRoadmap;
  String? _aiError;

  Widget _buildAIRoadmaps(bool isMobile) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('AI Learning Coach', style: TextStyle(fontWeight: FontWeight.bold)), backgroundColor: Colors.transparent, elevation: 0),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: const Color(0xFF1E293B), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF334155))),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Enter a topic below to generate a detailed, structured, daily learning path.', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13)),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _aiTopicController,
                          decoration: const InputDecoration(labelText: 'What would you like to learn today?'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        onPressed: _isGeneratingRoadmap
                            ? null
                            : () async {
                                final topic = _aiTopicController.text.trim();
                                if (topic.isEmpty) return;
                                setState(() {
                                  _isGeneratingRoadmap = true;
                                  _aiError = null;
                                  _generatedRoadmap = null;
                                });
                                try {
                                  final dio = ref.read(dioClientProvider);
                                  final response = await dio.post('/ai/generate-roadmap', data: {'topic': topic, 'current_level': 'beginner', 'days_allocated': 30});
                                  setState(() {
                                    _generatedRoadmap = response.data;
                                    _isGeneratingRoadmap = false;
                                  });
                                } catch (e) {
                                  setState(() {
                                    _aiError = 'Generation failed. Make sure local Ollama is active on port 11434.\nDetails: $e';
                                    _isGeneratingRoadmap = false;
                                  });
                                }
                              },
                        style: ElevatedButton.styleFrom(padding: const EdgeInsets.all(18)),
                        child: const Icon(Icons.rocket_launch),
                      ),
                    ],
                  ),
                  if (_isGeneratingRoadmap) ...[
                    const SizedBox(height: 24),
                    const Center(
                      child: Column(
                        children: [
                          CircularProgressIndicator(color: Color(0xFF6366F1)),
                          SizedBox(height: 12),
                          Text('Querying local Ollama assistant (this might take up to a minute)...', style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
                        ],
                      ),
                    )
                  ],
                  if (_aiError != null) ...[
                    const SizedBox(height: 16),
                    Text(_aiError!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
                  ],
                ],
              ),
            ),
            
            if (_generatedRoadmap != null) ...[
              const SizedBox(height: 24),
              Card(
                color: const Color(0xFF1E293B),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFF334155))),
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      isMobile
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Generated Roadmap: ${_generatedRoadmap!['topic']}',
                                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 12),
                                ElevatedButton.icon(
                                  icon: const Icon(Icons.add_task),
                                  label: const Text('Enroll & Track'),
                                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981)),
                                  onPressed: () async {
                                    final stepsList = (_generatedRoadmap!['steps'] as List).map((s) => s['title'] as String).toList();
                                    try {
                                      await ref.read(goalsProvider.notifier).enrollInRoadmap(_generatedRoadmap!['topic'], stepsList);
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('Successfully enrolled! Check the Goals tab to track progress.')),
                                      );
                                    } catch (e) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Enrolment error: $e')),
                                      );
                                    }
                                  },
                                ),
                              ],
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Generated Roadmap: ${_generatedRoadmap!['topic']}',
                                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                ElevatedButton.icon(
                                  icon: const Icon(Icons.add_task),
                                  label: const Text('Enroll & Track'),
                                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981)),
                                  onPressed: () async {
                                    final stepsList = (_generatedRoadmap!['steps'] as List).map((s) => s['title'] as String).toList();
                                    try {
                                      await ref.read(goalsProvider.notifier).enrollInRoadmap(_generatedRoadmap!['topic'], stepsList);
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('Successfully enrolled! Check the Goals tab to track progress.')),
                                      );
                                    } catch (e) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Enrolment error: $e')),
                                      );
                                    }
                                  },
                                )
                              ],
                            ),
                      const SizedBox(height: 20),
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: (_generatedRoadmap!['steps'] as List).length,
                        itemBuilder: (context, idx) {
                          final step = _generatedRoadmap!['steps'][idx];
                          return ListTile(
                            leading: CircleAvatar(
                              radius: 12,
                              backgroundColor: const Color(0xFF6366F1),
                              child: Text('${step['step_number']}', style: const TextStyle(fontSize: 10, color: Colors.white)),
                            ),
                            title: Text(step['title'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                            subtitle: Text(step['description'], style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                            trailing: Text('${step['duration_days']} days', style: const TextStyle(color: Color(0xFFEC4899), fontWeight: FontWeight.bold, fontSize: 11)),
                          );
                        },
                      )
                    ],
                  ),
                ),
              )
            ]
          ],
        ),
      ),
    );
  }

  // ==========================================
  // TAB 3: SKILLS BOARD (INTERACTIVE COVERAGE)
  // ==========================================
  Widget _buildSkillsBoard(bool isMobile) {
    final userSkillsAsync = ref.watch(userSkillsProvider);
    final directoryAsync = ref.watch(skillsDirectoryProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Skills Coverage Board', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          // Dropdown button to link a new skill from directory
          directoryAsync.when(
            data: (directory) => Padding(
              padding: const EdgeInsets.only(right: 24.0),
              child: PopupMenuButton<SkillModel>(
                icon: const Icon(Icons.add_circle_outline, color: Color(0xFF818CF8)),
                tooltip: 'Link New Skill',
                onSelected: (skill) async {
                  try {
                    await ref.read(userSkillsProvider.notifier).addSkill(skill.id, 'beginner');
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Linked ${skill.name} successfully!')),
                    );
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error: ${e.toString().replaceAll('Exception:', '')}')),
                    );
                  }
                },
                itemBuilder: (context) {
                  return directory.map((skill) {
                    return PopupMenuItem<SkillModel>(
                      value: skill,
                      child: Text(skill.name),
                    );
                  }).toList();
                },
              ),
            ),
            loading: () => const SizedBox(),
            error: (_, __) => const SizedBox(),
          )
        ],
      ),
      body: userSkillsAsync.when(
        data: (skills) {
          if (skills.isEmpty) {
            return const Center(child: Text('Click the "+" icon above to track a skill from the directory!'));
          }
          return GridView.builder(
            padding: const EdgeInsets.all(24),
            gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 400,
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
              mainAxisExtent: isMobile ? 190 : 180,
            ),
            itemCount: skills.length,
            itemBuilder: (context, idx) {
              final userSkill = skills[idx];
              double sliderVal = 0.25;
              if (userSkill.proficiency == 'intermediate') sliderVal = 0.50;
              if (userSkill.proficiency == 'advanced') sliderVal = 0.75;
              if (userSkill.proficiency == 'expert') sliderVal = 1.0;

              return Card(
                color: const Color(0xFF1E293B),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFF334155))),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              userSkill.skillName,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Chip(
                            label: Text(
                              userSkill.proficiency.toUpperCase(),
                              style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold),
                            ),
                            backgroundColor: const Color(0xFF312E81),
                            padding: EdgeInsets.zero,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          )
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text('Drag slider to update proficiency level:', style: TextStyle(color: Color(0xFF64748B), fontSize: 11)),
                      Slider(
                        value: sliderVal,
                        min: 0.25,
                        max: 1.0,
                        divisions: 3,
                        activeColor: const Color(0xFF818CF8),
                        onChanged: (val) {
                          String level = 'beginner';
                          if (val == 0.5) level = 'intermediate';
                          if (val == 0.75) level = 'advanced';
                          if (val == 1.0) level = 'expert';
                          ref.read(userSkillsProvider.notifier).updateProficiency(userSkill.skillId, level);
                        },
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'Category: ${userSkill.category ?? "General"}',
                              style: const TextStyle(color: Color(0xFF64748B), fontSize: 10),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            'Acquired: ${userSkill.acquiredAt.year}-${userSkill.acquiredAt.month.toString().padLeft(2, '0')}',
                            style: const TextStyle(color: Color(0xFF64748B), fontSize: 9),
                          ),
                        ],
                      )
                    ],
                  ),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
      ),
    );
  }

  // ==========================================
  // TAB 4: ACTIVE GOALS CHECKLIST
  // ==========================================
  Widget _buildGoalsScreen() {
    final goalsAsync = ref.watch(goalsProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Enrolled Learning Goals', style: TextStyle(fontWeight: FontWeight.bold)), backgroundColor: Colors.transparent, elevation: 0),
      body: goalsAsync.when(
        data: (goals) {
          if (goals.isEmpty) {
            return const Center(child: Text('You are not enrolled in any goals. Generate an AI Roadmap and enroll!'));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(24),
            itemCount: goals.length,
            itemBuilder: (context, idx) {
              final goal = goals[idx];
              final isCompleted = goal.status == 'completed';

              return Card(
                color: const Color(0xFF1E293B),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFF334155))),
                margin: const EdgeInsets.only(bottom: 12),
                child: CheckboxListTile(
                  value: isCompleted,
                  activeColor: const Color(0xFF10B981),
                  title: Text(
                    goal.title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      decoration: isCompleted ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 6.0),
                    child: Row(
                      children: [
                        Text('Target: ${goal.targetDate.month}/${goal.targetDate.day}/${goal.targetDate.year}', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                        const SizedBox(width: 16),
                        Text('Progress: ${goal.progress}%', style: const TextStyle(fontSize: 11, color: Color(0xFF818CF8))),
                      ],
                    ),
                  ),
                  onChanged: (val) {
                    final newProgress = (val ?? false) ? 100 : 0;
                    ref.read(goalsProvider.notifier).updateGoalProgress(goal.id, newProgress);
                  },
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
      ),
    );
  }

  // ==========================================
  // TAB 5: DAILY HABITS TRACKER
  // ==========================================
  final _habitController = TextEditingController();

  Widget _buildHabitsScreen() {
    final habitsAsync = ref.watch(habitsProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Developer Habit Streaks', style: TextStyle(fontWeight: FontWeight.bold)), backgroundColor: Colors.transparent, elevation: 0),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            // Add custom habit bar
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _habitController,
                    decoration: const InputDecoration(
                      labelText: 'Add custom habit',
                      hintText: 'e.g. Solve 1 algorithm problem',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: () async {
                    final name = _habitController.text.trim();
                    if (name.isEmpty) return;
                    await ref.read(habitsProvider.notifier).createHabit(name);
                    _habitController.clear();
                  },
                  child: const Text('Add'),
                )
              ],
            ),
            const SizedBox(height: 24),
            Expanded(
              child: habitsAsync.when(
                data: (habits) {
                  if (habits.isEmpty) {
                    return const Center(child: Text('No habits defined. Add a custom habit above to get started!'));
                  }
                  return ListView.builder(
                    itemCount: habits.length,
                    itemBuilder: (context, idx) {
                      final habit = habits[idx];

                      return Card(
                        color: const Color(0xFF1E293B),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFF334155))),
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ListTile(
                          leading: const Icon(Icons.local_fire_department, color: Colors.orange, size: 28),
                          title: Text(habit.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                          subtitle: Text('Streak: ${habit.streak} days', style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
                          trailing: habit.isCompletedToday
                              ? Chip(
                                  label: const Text('COMPLETED', style: TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold)),
                                  backgroundColor: const Color(0xFF10B981).withOpacity(0.3),
                                )
                              : ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF6366F1),
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  ),
                                  onPressed: () {
                                    ref.read(habitsProvider.notifier).checkIn(habit.id);
                                  },
                                  child: const Text('Log today', style: TextStyle(fontSize: 12)),
                                ),
                        ),
                      );
                    },
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Center(child: Text('Error: $err')),
              ),
            )
          ],
        ),
      ),
    );
  }
}
