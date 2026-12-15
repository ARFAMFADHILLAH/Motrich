import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';
import 'package:animations/animations.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:http/http.dart' as http;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:lottie/lottie.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:supabase_flutter/supabase_flutter.dart' as supabase_auth;

// SUPABASE CONFIG
const String supabaseUrl = 'https://pbqvrcjnqrrexwuddoey.supabase.co';
const String supabasePublishableKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InBicXZyY2pucXJyZXh3dWRkb2V5Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTM4NTMxMDgsImV4cCI6MjEwOTQyOTEwOH0.DKXRIp3NTLW3KlLKgxcg2SzxDo19z1pXeaJpLPsuPN8';

final Uuid _uuid = Uuid();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);

  try {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabasePublishableKey,
    );
  } catch (e) {
    debugPrint('Supabase init error: $e');
  }

  runApp(const MotrichApp());
}

// Data Models
class Wallet {
  final String id;
  final String userId;
  final String name;
  final String type; // Cash, Bank, E-Wallet
  double balance;

  Wallet({required this.id, required this.userId, required this.name, required this.type, required this.balance});

  Map<String, dynamic> toJson() => {'id': id, 'user_id': userId, 'name': name, 'type': type, 'balance': balance};
  factory Wallet.fromJson(Map<String, dynamic> json) => Wallet(
        id: json['id'].toString(),
        userId: json['user_id']?.toString() ?? '',
        name: json['name'],
        type: json['type'],
        balance: (json['balance'] as num).toDouble(),
      );
}

class TransactionModel {
  final String id;
  final String userId;
  final String title;
  final double amount;
  final bool isIncome;
  final String category;
  final String walletId;
  final DateTime date;

  TransactionModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.amount,
    required this.isIncome,
    required this.category,
    required this.walletId,
    required this.date,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'title': title,
        'amount': amount,
        'is_income': isIncome,
        'category': category,
        'wallet_id': walletId,
        'date': date.toIso8601String(),
      };

  factory TransactionModel.fromJson(Map<String, dynamic> json) => TransactionModel(
        id: json['id'].toString(),
        userId: json['user_id']?.toString() ?? '',
        title: json['title'],
        amount: (json['amount'] as num).toDouble(),
        isIncome: json['is_income'] ?? json['isIncome'] ?? false,
        category: json['category'],
        walletId: (json['wallet_id'] ?? json['walletId'] ?? '').toString(),
        date: DateTime.parse(json['date']),
      );
}

class SavingGoal {
  final String id;
  final String userId;
  final String title;
  final double targetAmount;
  double currentAmount;

  SavingGoal({required this.id, required this.userId, required this.title, required this.targetAmount, required this.currentAmount});

  Map<String, dynamic> toJson() => {'id': id, 'user_id': userId, 'title': title, 'target_amount': targetAmount, 'current_amount': currentAmount};
  factory SavingGoal.fromJson(Map<String, dynamic> json) => SavingGoal(
        id: json['id'].toString(),
        userId: json['user_id']?.toString() ?? '',
        title: json['title'],
        targetAmount: (json['target_amount'] ?? json['targetAmount'] as num).toDouble(),
        currentAmount: (json['current_amount'] ?? json['currentAmount'] as num).toDouble(),
      );
}

class Bill {
  final String id;
  final String userId;
  final String title;
  final double amount;
  final DateTime dueDate;
  bool isPaid;

  Bill({required this.id, required this.userId, required this.title, required this.amount, required this.dueDate, required this.isPaid});

  Map<String, dynamic> toJson() => {'id': id, 'user_id': userId, 'title': title, 'amount': amount, 'due_date': dueDate.toIso8601String(), 'is_paid': isPaid};
  factory Bill.fromJson(Map<String, dynamic> json) => Bill(
        id: json['id'].toString(),
        userId: json['user_id']?.toString() ?? '',
        title: json['title'],
        amount: (json['amount'] as num).toDouble(),
        dueDate: DateTime.parse(json['due_date'] ?? json['dueDate']),
        isPaid: json['is_paid'] ?? json['isPaid'] ?? false,
      );
}

class Debt {
  final String id;
  final String userId;
  final String name;
  final double amount;
  final bool isPayable;
  bool isSettled;

  Debt({required this.id, required this.userId, required this.name, required this.amount, required this.isPayable, required this.isSettled});

  Map<String, dynamic> toJson() => {'id': id, 'user_id': userId, 'name': name, 'amount': amount, 'is_payable': isPayable, 'is_settled': isSettled};
  factory Debt.fromJson(Map<String, dynamic> json) => Debt(
        id: json['id'].toString(),
        userId: json['user_id']?.toString() ?? '',
        name: json['name'],
        amount: (json['amount'] as num).toDouble(),
        isPayable: json['is_payable'] ?? json['isPayable'] ?? true,
        isSettled: json['is_settled'] ?? json['isSettled'] ?? false,
      );
}

// Theme Notifier
class ThemeNotifier extends ChangeNotifier {
  bool _isDarkMode = false;
  bool get isDarkMode => _isDarkMode;

  int _seedColorValue = 0xFF2196F3; // Default Blue
  int get seedColorValue => _seedColorValue;
  Color get seedColor => Color(_seedColorValue);

  ThemeNotifier() {
    _loadTheme();
  }

  void toggleTheme() async {
    _isDarkMode = !_isDarkMode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isDarkMode', _isDarkMode);
  }

  void setSeedColor(Color color) {
    _seedColorValue = color.value;
    notifyListeners();
    _saveSeedColor();
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    _isDarkMode = prefs.getBool('isDarkMode') ?? false;
    _seedColorValue = prefs.getInt('seedColor') ?? 0xFF2196F3;
    notifyListeners();
  }

  Future<void> _saveSeedColor() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('seedColor', _seedColorValue);
  }
}

final themeNotifier = ThemeNotifier();

// App Root
class MotrichApp extends StatelessWidget {
  const MotrichApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: themeNotifier,
      builder: (context, _) {
        final seedColor = themeNotifier.seedColor;
        return MaterialApp(
          title: 'Motrich Manager',
          themeMode: themeNotifier.isDarkMode ? ThemeMode.dark : ThemeMode.light,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: seedColor, primary: seedColor),
            useMaterial3: true,
            scaffoldBackgroundColor: Colors.grey.shade100,
            appBarTheme: AppBarTheme(backgroundColor: seedColor, foregroundColor: Colors.white, elevation: 0),
          ),
          darkTheme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: seedColor, brightness: Brightness.dark, primary: seedColor),
            useMaterial3: true,
            scaffoldBackgroundColor: const Color(0xFF121212),
            appBarTheme: const AppBarTheme(backgroundColor: Color(0xFF1F1F1F), foregroundColor: Colors.white, elevation: 0),
          ),
          home: const AuthGate(),
          debugShowCheckedModeBanner: false,
        );
      },
    );
  }
}

// Auth Gate (Pilih Guest atau Login)
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _isChecking = true;
  bool _isLoggedIn = false;
  bool _isGuest = false;
  bool _splashDone = false;
  late final StreamSubscription<AuthState> _authSubscription;

  @override
  void initState() {
    super.initState();
    _checkAuthAndWait();
    _initAuthListener();
  }

  void _initAuthListener() {
    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      final event = data.event;
      final session = data.session;
      
      // Handle password recovery flow - user clicked reset link from email
      if (event == AuthChangeEvent.passwordRecovery && session != null) {
        // Navigate to UpdatePasswordScreen when recovery link is clicked
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const UpdatePasswordScreen()),
            );
          }
        });
      }
      
      // Handle sign in/out for general auth state
      if (event == AuthChangeEvent.signedIn || event == AuthChangeEvent.initialSession) {
        if (mounted) {
          setState(() {
            _isLoggedIn = true;
            _isGuest = false;
          });
        }
      } else if (event == AuthChangeEvent.signedOut) {
        if (mounted) {
          setState(() {
            _isLoggedIn = false;
            _isGuest = false;
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    super.dispose();
  }

  Future<void> _checkAuthAndWait() async {
    // Wait for splash audio to complete (minimum 2.5 seconds)
    final splashFuture = Future.delayed(const Duration(milliseconds: 2500));
    
    final prefs = await SharedPreferences.getInstance();
    final guestMode = prefs.getBool('is_guest') ?? false;
    
    bool hasSession = false;
    try {
      final session = Supabase.instance.client.auth.currentSession;
      if (session != null) {
        hasSession = true;
      }
    } catch (_) {}

    // Wait for both auth check and splash audio
    await splashFuture;

    if (!mounted) return;
    
    setState(() {
      _isLoggedIn = hasSession;
      _isGuest = !hasSession && guestMode;
      _isChecking = false;
      _splashDone = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) {
      return const SplashScreen();
    }

    if (_isLoggedIn || _isGuest) {
      return const MainDashboard();
    }

    return const WelcomeScreen();
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;
  late Animation<double> _rotationAnimation;
  final AudioPlayer _audioPlayer = AudioPlayer();

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 2500),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.5, curve: Curves.elasticOut)),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.4, curve: Curves.easeOut)),
    );

    _rotationAnimation = Tween<double>(begin: -0.3, end: 0.0).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.5, curve: Curves.elasticOut)),
    );

    _controller.forward();
    _playWelcomeSound();
  }

  Future<void> _playWelcomeSound() async {
    try {
      await _audioPlayer.play(AssetSource('audio/welcome.mp3'));
    } catch (_) {}
  }

  @override
  void dispose() {
    _controller.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : Colors.grey.shade100,
      body: Center(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            return Transform.rotate(
              angle: _rotationAnimation.value,
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: ScaleTransition(
                  scale: _scaleAnimation,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Animated Wallet Icon with Lottie fallback
                      Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary,
                          borderRadius: BorderRadius.circular(30),
                          boxShadow: [
                            BoxShadow(
                              color: Theme.of(context).colorScheme.primary.withOpacity(0.4),
                              blurRadius: 30,
                              spreadRadius: 5,
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.account_balance_wallet,
                          size: 60,
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                      ).animate().scale(duration: 800.ms, curve: Curves.elasticOut).fadeIn(duration: 600.ms),
                      const SizedBox(height: 24),
                      const Text(
                        'Motrich',
                        style: TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ).animate().fadeIn(duration: 600.ms).slideY(begin: 0.3, duration: 600.ms),
                      const SizedBox(height: 8),
                      Text(
                        'Kelola Keuangan Cerdas',
                        style: TextStyle(
                          fontSize: 16,
                          color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                        ),
                      ).animate().fadeIn(duration: 600.ms, delay: 200.ms).slideY(begin: 0.3, duration: 600.ms),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [cs.primaryContainer, cs.primary],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(Icons.account_balance_wallet, size: 80, color: Colors.white),
            const SizedBox(height: 20),
            const Text('Motrich Manager', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            const Text('Pencatat Keuangan Pribadi dengan Kendali Penuh', style: TextStyle(fontSize: 14, color: Colors.white70), textAlign: TextAlign.center),
            const SizedBox(height: 40),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: cs.onSurface, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: () {
                Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
              },
              child: const Text('Masuk / Daftar (Cloud Sync)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white), padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: () async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('is_guest', true);
                if (context.mounted) {
                  Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainDashboard()));
                }
              },
              child: const Text('Gunakan Mode Tamu (Lokal)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}

// Login & Register Screen
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  bool isRegister = false;
  bool isLoading = false;

  Future<void> _submit() async {
    final email = emailController.text.trim();
    final password = passwordController.text.trim();
    
    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Email dan Password wajib diisi'), backgroundColor: Colors.red),
      );
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Format email tidak valid'), backgroundColor: Colors.red),
      );
      return;
    }
    if (password.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password minimal 6 karakter'), backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => isLoading = true);
    try {
      final client = Supabase.instance.client;
      if (isRegister) {
        await client.auth.signUp(email: email, password: password);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Registrasi sukses! Silakan login.'), backgroundColor: Colors.green),
          );
          setState(() => isRegister = false);
        }
      } else {
        await client.auth.signInWithPassword(email: email, password: password);
        if (mounted) {
          // Auto-create default wallet if not exists
          await _ensureDefaultWallet(client);
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainDashboard()));
        }
      }
    } on supabase_auth.AuthException catch (e) {
      if (mounted) {
        String msg = e.message;
        if (e.message.contains('Invalid login credentials') || e.message.contains('Invalid credentials')) {
          msg = 'Email atau password salah';
        } else if (e.message.contains('User already registered') || e.message.contains('already exists')) {
          msg = 'Email sudah terdaftar';
        } else if (e.message.contains('Password should be at least 6 characters')) {
          msg = 'Password minimal 6 karakter';
        } else if (e.message.contains('Invalid email')) {
          msg = 'Format email tidak valid';
        }
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.red));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Terjadi kesalahan: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _ensureDefaultWallet(SupabaseClient client) async {
    try {
      final user = client.auth.currentUser;
      if (user == null) return;
      
      // Check if user already has wallets
      final existing = await client.from('wallets').select('id').eq('user_id', user.id).limit(1);
      if (existing.isNotEmpty) return;
      
      // Create default wallet
      await client.from('wallets').insert({
        'id': _uuid.v4(),
        'user_id': user.id,
        'name': 'Dompet Utama',
        'type': 'Cash',
        'balance': 0,
      });
    } catch (_) {
      // Ignore wallet creation errors, wallet can be created manually later
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(isRegister ? 'Daftar Akun' : 'Masuk Akun')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(controller: emailController, decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder())),
            const SizedBox(height: 16),
            TextField(controller: passwordController, obscureText: true, decoration: const InputDecoration(labelText: 'Password', border: OutlineInputBorder())),
            const SizedBox(height: 24),
            ElevatedButton(
              style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: isLoading ? null : _submit,
              child: isLoading ? const CircularProgressIndicator(color: Colors.white) : Text(isRegister ? 'Daftar' : 'Masuk', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            TextButton(
              onPressed: () => setState(() => isRegister = !isRegister),
              child: Text(isRegister ? 'Sudah punya akun? Masuk' : 'Belum punya akun? Daftar'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ForgotPasswordScreen()),
                );
              },
              child: const Text('Lupa Password?'),
            ),
          ],
        ),
      ),
    );
  }
}

// Forgot Password Screen
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final emailController = TextEditingController();
  bool isLoading = false;
  bool isSent = false;

  Future<void> _sendRecoveryEmail() async {
    final email = emailController.text.trim();
    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan email yang valid'), backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => isLoading = true);
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(
        email,
        redirectTo: 'io.supabase.motrich://reset-callback',
      );
      setState(() => isSent = true);
    } on supabase_auth.AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal: ${e.message}'), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Terjadi kesalahan: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lupa Password')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: isSent
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.mark_email_read, size: 80, color: Colors.green),
                  const SizedBox(height: 24),
                  const Text(
                    'Instruksi reset password telah dikirim ke email Anda via Brevo SMTP. Silakan cek kotak masuk atau folder spam.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Kembali ke Login'),
                  ),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Masukkan email akun Anda. Kami akan mengirimkan tautan untuk mereset password.',
                    style: TextStyle(fontSize: 15),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: emailController,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                    onPressed: isLoading ? null : _sendRecoveryEmail,
                    child: isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text('Kirim Instruksi Reset', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
      ),
    );
  }
}

// Update Password Screen (after clicking reset link)
class UpdatePasswordScreen extends StatefulWidget {
  const UpdatePasswordScreen({super.key});

  @override
  State<UpdatePasswordScreen> createState() => _UpdatePasswordScreenState();
}

class _UpdatePasswordScreenState extends State<UpdatePasswordScreen> {
  final passwordController = TextEditingController();
  bool isLoading = false;

  Future<void> _updatePassword() async {
    final password = passwordController.text.trim();
    if (password.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password minimal 6 karakter'), backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => isLoading = true);
    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(password: password),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password berhasil diperbarui!'), backgroundColor: Colors.green),
        );
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const MainDashboard()),
        );
      }
    } on supabase_auth.AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memperbarui password: ${e.message}'), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Terjadi kesalahan: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Buat Password Baru')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Masukkan password baru untuk akun Anda.',
              style: TextStyle(fontSize: 15),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Password Baru',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: isLoading ? null : _updatePassword,
              child: isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text('Simpan Password Baru', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}

// Main Dashboard
class MainDashboard extends StatefulWidget {
  const MainDashboard({super.key});

  @override
  State<MainDashboard> createState() => _MainDashboardState();
}

class _MainDashboardState extends State<MainDashboard> {
  int _currentIndex = 0;
  List<Wallet> _wallets = [];
  List<TransactionModel> _transactions = [];
  List<Budget> _budgets = [];
  List<SavingGoal> _savings = [];
  List<Bill> _bills = [];
  List<Debt> _debts = [];
  List<CategoryModel> _categories = [];

  final currencyFormatter = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
  final AudioPlayer _audioPlayer = AudioPlayer();
  final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();
  Timer? _notificationTimer;

  @override
  void initState() {
    super.initState();
    _loadData();
    _checkForUpdate();
    _initializeNotifications();
    _startNotificationTimer();
  }

  void _startNotificationTimer() {
    // Check immediately
    _checkBudgetAndBillNotifications();
    // Then check every 6 hours
    _notificationTimer = Timer.periodic(const Duration(hours: 6), (_) {
      _checkBudgetAndBillNotifications();
    });
  }

  @override
  void dispose() {
    _notificationTimer?.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _initializeNotifications() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings();
    const initSettings = InitializationSettings(android: androidInit, iOS: iosInit);
    await _notifications.initialize(initSettings);

    // Request permission for Android 13+
    final androidImpl = _notifications.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidImpl?.requestNotificationsPermission();
  }

  Future<void> _playNotificationSound() async {
    try {
      await _audioPlayer.play(AssetSource('audio/notifikasi.mp3'));
    } catch (_) {}
  }

  void _showSuccessSnackBar(String message) {
    _playNotificationSound();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _showLocalNotification(String title, String body) async {
    await _playNotificationSound();
    const androidDetails = AndroidNotificationDetails(
      'motrich_channel',
      'Motrich Notifications',
      channelDescription: 'Notifikasi transaksi, tagihan, dan budget',
      importance: Importance.high,
      priority: Priority.high,
      sound: RawResourceAndroidNotificationSound('notification'),
      icon: '@mipmap/ic_launcher',
    );
    const iosDetails = DarwinNotificationDetails(sound: 'notifikasi.mp3');
    const details = NotificationDetails(android: androidDetails, iOS: iosDetails);
    await _notifications.show(DateTime.now().millisecondsSinceEpoch ~/ 1000, title, body, details);
  }

  Future<void> _checkBudgetAndBillNotifications() async {
    final now = DateTime.now();
    
    // Check budget alerts
    for (final b in _budgets) {
      double spent = 0;
      if (b.categoryId != null) {
        spent = _transactions.where((t) => !t.isIncome && t.category == b.categoryId).fold(0.0, (sum, t) => sum + t.amount);
      } else if (b.period == 'Harian') {
        spent = _transactions.where((t) => !t.isIncome && t.date.day == now.day && t.date.month == now.month && t.date.year == now.year).fold(0.0, (sum, t) => sum + t.amount);
      } else if (b.period == 'Bulanan') {
        spent = _transactions.where((t) => !t.isIncome && t.date.month == now.month && t.date.year == now.year).fold(0.0, (sum, t) => sum + t.amount);
      } else if (b.period == 'Tahunan') {
        spent = _transactions.where((t) => !t.isIncome && t.date.year == now.year).fold(0.0, (sum, t) => sum + t.amount);
      }
      
      if (spent > b.limit) {
        final percentage = ((spent / b.limit) * 100).toInt();
        String budgetName = b.categoryId != null 
            ? _categories.firstWhere((c) => c.id == b.categoryId, orElse: () => CategoryModel(id: '', userId: '', name: 'Kategori', icon: 'category', color: 0xFF757575, type: 'expense', sortOrder: 0)).name
            : b.period;
        await _showLocalNotification(
          '⚠️ Budget $budgetName Melebihi Batas!',
          'Pengeluaran: ${currencyFormatter.format(spent)} (${percentage}% dari batas ${currencyFormatter.format(b.limit)})',
        );
      }
    }
    
    // Check due bills
    for (final bill in _bills) {
      if (!bill.isPaid) {
        final daysDiff = bill.dueDate.difference(now).inDays;
        if (daysDiff == 0) {
          await _showLocalNotification('📅 Tagihan Jatuh Tempo Hari Ini!', '${bill.title} - ${currencyFormatter.format(bill.amount)}');
        } else if (daysDiff == 1) {
          await _showLocalNotification('⏰ Tagihan Besok Jatuh Tempo', '${bill.title} - ${currencyFormatter.format(bill.amount)}');
        } else if (daysDiff == 3) {
          await _showLocalNotification('📋 Tagihan Akan Jatuh Tempo', '${bill.title} jatuh tempo dalam 3 hari (${currencyFormatter.format(bill.amount)})');
        }
      }
    }
  }

  Future<void> _checkForUpdate() async {
    try {
      const repo = 'ARFAMFADHILLAH/Motrich';
      final response = await http.get(
        Uri.parse('https://api.github.com/repos/$repo/releases/latest'),
        headers: {'Accept': 'application/vnd.github.v3+json'},
      );
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final latestTag = data['tag_name'] as String? ?? '';
        final apkUrl = data['assets']?.firstWhere(
          (a) => a['name']?.endsWith('.apk') == true,
          orElse: () => null,
        )?['browser_download_url'] as String?;
        
        if (apkUrl != null && await _isNewerVersion(latestTag)) {
          if (mounted) {
            _showUpdateDialog(apkUrl, latestTag);
          }
        }
      }
    } catch (_) {
      // Silently ignore update check errors
    }
  }

  Future<bool> _isNewerVersion(String latestTag) async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersion = packageInfo.version;
      final latest = latestTag.replaceAll('v', '');
      
      final currentParts = currentVersion.split('.').map(int.parse).toList();
      final latestParts = latest.split('.').map(int.parse).toList();
      
      for (int i = 0; i < 3; i++) {
        if (latestParts[i] > currentParts[i]) return true;
        if (latestParts[i] < currentParts[i]) return false;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  void _showUpdateDialog(String apkUrl, String version) async {
    final prefs = await SharedPreferences.getInstance();
    final lastDismissed = prefs.getString('last_dismissed_version') ?? '';
    
    // Don't show if already dismissed for this version
    if (lastDismissed == version) return;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.system_update_alt, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            const Text('Update Tersedia'),
          ],
        ),
        content: Text('Versi baru $version sudah tersedia. Unduh dan install update terbaru sekarang?'),
        actions: [
          TextButton(
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('last_dismissed_version', version);
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Nanti'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.primary),
            onPressed: () async {
              Navigator.pop(context);
              await launchUrl(Uri.parse(apkUrl), mode: LaunchMode.externalApplication);
            },
            child: const Text('Unduh Sekarang', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  String get _currentUserId {
    try {
      return Supabase.instance.client.auth.currentUser?.id ?? 'guest';
    } catch (_) {
      return 'guest';
    }
  }

  Future<void> _loadData() async {
    bool isGuest = true;
    try {
      final session = Supabase.instance.client.auth.currentSession;
      if (session != null) isGuest = false;
    } catch (_) {}

    if (!isGuest) {
      try {
        final client = Supabase.instance.client;
        final resW = await client.from('wallets').select();
        
        // Auto-create default wallet if none exists
        if (resW.isEmpty) {
          final user = client.auth.currentUser;
          if (user != null) {
            await client.from('wallets').insert({
              'id': _uuid.v4(),
              'user_id': user.id,
              'name': 'Dompet Utama',
              'type': 'Cash',
              'balance': 0,
            });
            // Re-fetch wallets
            final newResW = await client.from('wallets').select();
            setState(() {
              _wallets = (newResW as List).map((e) => Wallet.fromJson(e)).toList();
            });
          }
        } else {
          setState(() {
            _wallets = (resW as List).map((e) => Wallet.fromJson(e)).toList();
          });
        }
        
        final resT = await client.from('transactions').select();
        final resS = await client.from('savings').select();
        final resB = await client.from('bills').select();
        final resD = await client.from('debts').select();
        final resCat = await client.from('categories').select();
        final resBud = await client.from('budgets').select();

        setState(() {
          _transactions = (resT as List).map((e) => TransactionModel.fromJson(e)).toList();
          _savings = (resS as List).map((e) => SavingGoal.fromJson(e)).toList();
          _bills = (resB as List).map((e) => Bill.fromJson(e)).toList();
          _debts = (resD as List).map((e) => Debt.fromJson(e)).toList();
          _categories = (resCat as List).map((e) => CategoryModel.fromJson(e)).toList();
          _budgets = (resBud as List).map((e) => Budget.fromJson(e)).toList();
          
          // Initialize default categories if empty
          if (_categories.isEmpty) {
            _categories = _getDefaultCategories(_currentUserId);
          }
          // Initialize default budgets if empty
          if (_budgets.isEmpty) {
            _budgets = _getDefaultBudgets(_currentUserId);
          }
        });
        return;
      } catch (e) {
        debugPrint('Supabase fetch error, fallback local: $e');
      }
    }

    // Local Storage Fallback
    final prefs = await SharedPreferences.getInstance();
    final wData = prefs.getString('wallets');
    if (wData != null) _wallets = (jsonDecode(wData) as List).map((e) => Wallet.fromJson(e)).toList();

    final tData = prefs.getString('transactions');
    if (tData != null) _transactions = (jsonDecode(tData) as List).map((e) => TransactionModel.fromJson(e)).toList();

    final sData = prefs.getString('savings');
    if (sData != null) _savings = (jsonDecode(sData) as List).map((e) => SavingGoal.fromJson(e)).toList();

    final bData = prefs.getString('bills');
    if (bData != null) _bills = (jsonDecode(bData) as List).map((e) => Bill.fromJson(e)).toList();

    final dData = prefs.getString('debts');
    if (dData != null) _debts = (jsonDecode(dData) as List).map((e) => Debt.fromJson(e)).toList();

    final catData = prefs.getString('categories');
    if (catData != null) {
      _categories = (jsonDecode(catData) as List).map((e) => CategoryModel.fromJson(e)).toList();
    } else {
      _categories = _getDefaultCategories(_currentUserId);
    }

    final budData = prefs.getString('budgets');
    if (budData != null) {
      _budgets = (jsonDecode(budData) as List).map((e) => Budget.fromJson(e)).toList();
    } else {
      _budgets = _getDefaultBudgets(_currentUserId);
    }

    setState(() {});
  }

  List<CategoryModel> _getDefaultCategories(String userId) {
    final defaults = [
      {'name': 'Makanan', 'icon': 'restaurant', 'color': 0xFFFF5722, 'type': 'expense'},
      {'name': 'Transport', 'icon': 'directions_bus', 'color': 0xFF2196F3, 'type': 'expense'},
      {'name': 'Belanja', 'icon': 'shopping_bag', 'color': 0xFF9C27B0, 'type': 'expense'},
      {'name': 'Gaji', 'icon': 'attach_money', 'color': 0xFF4CAF50, 'type': 'income'},
      {'name': 'Tagihan', 'icon': 'receipt', 'color': 0xFFFF9800, 'type': 'expense'},
      {'name': 'Hiburan', 'icon': 'movie', 'color': 0xFFE91E63, 'type': 'expense'},
      {'name': 'Investasi', 'icon': 'trending_up', 'color': 0xFF00BCD4, 'type': 'both'},
      {'name': 'Kesehatan', 'icon': 'local_hospital', 'color': 0xFFF44336, 'type': 'expense'},
      {'name': 'Pendidikan', 'icon': 'school', 'color': 0xFF673AB7, 'type': 'expense'},
      {'name': 'Lainnya', 'icon': 'more_horiz', 'color': 0xFF757575, 'type': 'both'},
    ];
    return defaults.asMap().entries.map((e) => CategoryModel(
      id: _uuid.v4(),
      userId: userId,
      name: e.value['name'] as String,
      icon: e.value['icon'] as String,
      color: e.value['color'] as int,
      type: e.value['type'] as String,
      sortOrder: e.key,
    )).toList();
  }

  List<Budget> _getDefaultBudgets(String userId) {
    return [
      Budget(id: _uuid.v4(), userId: userId, period: 'Harian', limit: 100000),
      Budget(id: _uuid.v4(), userId: userId, period: 'Bulanan', limit: 3000000),
      Budget(id: _uuid.v4(), userId: userId, period: 'Tahunan', limit: 36000000),
    ];
  }

  Future<void> _saveAllData() async {
    bool isGuest = true;
    try {
      if (Supabase.instance.client.auth.currentSession != null) isGuest = false;
    } catch (_) {}

    if (!isGuest) {
      // Sync cloud handled by Supabase direct operations or triggers
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('wallets', jsonEncode(_wallets.map((e) => e.toJson()).toList()));
    await prefs.setString('transactions', jsonEncode(_transactions.map((e) => e.toJson()).toList()));
    await prefs.setString('savings', jsonEncode(_savings.map((e) => e.toJson()).toList()));
    await prefs.setString('bills', jsonEncode(_bills.map((e) => e.toJson()).toList()));
    await prefs.setString('debts', jsonEncode(_debts.map((e) => e.toJson()).toList()));
    await prefs.setString('categories', jsonEncode(_categories.map((e) => e.toJson()).toList()));
    await prefs.setString('budgets', jsonEncode(_budgets.map((e) => e.toJson()).toList()));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      HomeDashboardTab(
        wallets: _wallets,
        transactions: _transactions,
        categories: _categories,
        currencyFormatter: currencyFormatter,
        userId: _currentUserId,
        onAddTransaction: (tx, walletId) async {
          setState(() {
            _transactions.insert(0, tx);
            if (walletId.isNotEmpty) {
              final w = _wallets.firstWhere((e) => e.id == walletId);
              if (tx.isIncome) {
                w.balance += tx.amount;
              } else {
                w.balance -= tx.amount;
              }
            }
          });
          try {
            await Supabase.instance.client.from('transactions').insert(tx.toJson());
          } catch (_) {}
          _saveAllData();
          _showSuccessSnackBar('Transaksi berhasil ditambahkan');
        },
        onEditTransaction: (tx, walletId) async {
          final oldTx = _transactions.firstWhere((e) => e.id == tx.id);
          
          setState(() {
            final idx = _transactions.indexWhere((e) => e.id == tx.id);
            if (idx != -1) _transactions[idx] = tx;
            
            if (walletId.isNotEmpty) {
              final w = _wallets.firstWhere((e) => e.id == walletId);
              // Revert old transaction effect
              if (oldTx.isIncome) {
                w.balance -= oldTx.amount;
              } else {
                w.balance += oldTx.amount;
              }
              // Apply new transaction effect
              if (tx.isIncome) {
                w.balance += tx.amount;
              } else {
                w.balance -= tx.amount;
              }
            }
          });
          try {
            await Supabase.instance.client.from('transactions').update(tx.toJson()).eq('id', tx.id);
          } catch (_) {}
          _saveAllData();
          _showSuccessSnackBar('Transaksi berhasil diubah');
        },
        onDeleteTransaction: (id) async {
          final tx = _transactions.firstWhere((e) => e.id == id);
          setState(() {
            if (tx.walletId.isNotEmpty) {
              try {
                final w = _wallets.firstWhere((e) => e.id == tx.walletId);
                if (tx.isIncome) {
                  w.balance -= tx.amount;
                } else {
                  w.balance += tx.amount;
                }
              } catch (_) {}
            }
            _transactions.removeWhere((e) => e.id == id);
          });
          try {
            await Supabase.instance.client.from('transactions').delete().eq('id', id);
          } catch (_) {}
          _saveAllData();
          _showSuccessSnackBar('Transaksi berhasil dihapus');
        },
        onAddWallet: (wallet) async {
          setState(() => _wallets.add(wallet));
          try {
            await Supabase.instance.client.from('wallets').insert(wallet.toJson());
          } catch (_) {}
          _saveAllData();
          _showSuccessSnackBar('Dompet berhasil ditambahkan');
        },
        onDeleteWallet: (id) async {
          setState(() => _wallets.removeWhere((w) => w.id == id));
          try {
            await Supabase.instance.client.from('wallets').delete().eq('id', id);
          } catch (_) {}
          _saveAllData();
          _showSuccessSnackBar('Dompet berhasil dihapus');
        },
        onAddCategory: (dynamic cat) {
          CategoryModel categoryModel;
          if (cat is String) {
            // Legacy support: create CategoryModel from string name
            categoryModel = CategoryModel(
              id: _uuid.v4(),
              userId: _currentUserId,
              name: cat,
              icon: 'category',
              color: 0xFF757575,
              type: 'expense',
              sortOrder: _categories.length,
            );
          } else if (cat is CategoryModel) {
            categoryModel = cat;
          } else {
            return;
          }
          setState(() => _categories.add(categoryModel));
          _saveAllData();
          _showSuccessSnackBar('Kategori berhasil ditambahkan');
        },
        onUpdateCategory: (cat) {
          setState(() {
            final idx = _categories.indexWhere((c) => c.id == cat.id);
            if (idx != -1) _categories[idx] = cat;
          });
          _saveAllData();
          _showSuccessSnackBar('Kategori berhasil diubah');
        },
        onDeleteCategory: (id) {
          setState(() => _categories.removeWhere((c) => c.id == id));
          _saveAllData();
          _showSuccessSnackBar('Kategori berhasil dihapus');
        },
        budgets: _budgets,
      ),
      ReportTab(transactions: _transactions, currencyFormatter: currencyFormatter),
      BudgetTab(
        budgets: _budgets, 
        transactions: _transactions, 
        currencyFormatter: currencyFormatter, 
        categories: _categories,
        onUpdateBudget: (budgets) {
          // Check for budget exceeded
          for (final b in budgets) {
            final oldBudget = _budgets.firstWhere((old) => old.id == b.id, orElse: () => Budget(id: '', userId: '', period: '', limit: 0));
            if (oldBudget.id.isNotEmpty) {
              final now = DateTime.now();
              double spent = 0;
              if (b.categoryId != null) {
                spent = _transactions.where((t) => !t.isIncome && t.category == b.categoryId).fold(0.0, (sum, t) => sum + t.amount);
              } else if (b.period == 'Harian') {
                spent = _transactions.where((t) => !t.isIncome && t.date.day == now.day && t.date.month == now.month && t.date.year == now.year).fold(0.0, (sum, t) => sum + t.amount);
              } else if (b.period == 'Bulanan') {
                spent = _transactions.where((t) => !t.isIncome && t.date.month == now.month && t.date.year == now.year).fold(0.0, (sum, t) => sum + t.amount);
              } else if (b.period == 'Tahunan') {
                spent = _transactions.where((t) => !t.isIncome && t.date.year == now.year).fold(0.0, (sum, t) => sum + t.amount);
              }
              if (spent > b.limit && spent <= oldBudget.limit) {
                // Budget just exceeded
                _showLocalNotification('Budget Melebihi Batas!', 'Pengeluaran ${b.categoryId != null ? "kategori" : b.period} telah melebihi batas ${currencyFormatter.format(b.limit)}');
              }
            }
          }
          setState(() => _budgets = budgets);
          _saveAllData();
        },
      ),
      CategoryTab(
        categories: _categories,
        currencyFormatter: currencyFormatter,
        userId: _currentUserId,
        onAddCategory: (cat) async {
          setState(() => _categories.add(cat));
          try {
            await Supabase.instance.client.from('categories').insert(cat.toJson());
          } catch (_) {}
          _saveAllData();
          _showSuccessSnackBar('Kategori berhasil ditambahkan');
        },
        onUpdateCategory: (cat) async {
          setState(() {
            final idx = _categories.indexWhere((c) => c.id == cat.id);
            if (idx != -1) _categories[idx] = cat;
          });
          try {
            await Supabase.instance.client.from('categories').update(cat.toJson()).eq('id', cat.id);
          } catch (_) {}
          _saveAllData();
          _showSuccessSnackBar('Kategori berhasil diubah');
        },
        onDeleteCategory: (id) async {
          setState(() => _categories.removeWhere((c) => c.id == id));
          try {
            await Supabase.instance.client.from('categories').delete().eq('id', id);
          } catch (_) {}
          _saveAllData();
          _showSuccessSnackBar('Kategori berhasil dihapus');
        },
      ),
      MoreModulesTab(
        savings: _savings,
        bills: _bills,
        debts: _debts,
        currencyFormatter: currencyFormatter,
        userId: _currentUserId,
        onUpdate: () => _saveAllData(),
        onAddSaving: (s) async {
          setState(() => _savings.add(s));
          try { await Supabase.instance.client.from('savings').insert(s.toJson()); } catch (_) {}
          _saveAllData();
          _showSuccessSnackBar('Target tabungan berhasil ditambahkan');
        },
        onAddBill: (b) async {
          setState(() => _bills.add(b));
          try { await Supabase.instance.client.from('bills').insert(b.toJson()); } catch (_) {}
          _saveAllData();
          _showSuccessSnackBar('Tagihan berhasil ditambahkan');
          _showLocalNotification('Tagihan Baru', '${b.title} - ${currencyFormatter.format(b.amount)} jatuh tempo ${DateFormat('dd MMM', 'id_ID').format(b.dueDate)}');
        },
        onAddDebt: (d) async {
          setState(() => _debts.add(d));
          try { await Supabase.instance.client.from('debts').insert(d.toJson()); } catch (_) {}
          _saveAllData();
          _showSuccessSnackBar('Hutang/Piutang berhasil ditambahkan');
        },
        onDeleteSaving: (id) async {
          setState(() => _savings.removeWhere((s) => s.id == id));
          try { await Supabase.instance.client.from('savings').delete().eq('id', id); } catch (_) {}
          _saveAllData();
          _showSuccessSnackBar('Target tabungan berhasil dihapus');
        },
        onDeleteBill: (id) async {
          setState(() => _bills.removeWhere((b) => b.id == id));
          try { await Supabase.instance.client.from('bills').delete().eq('id', id); } catch (_) {}
          _saveAllData();
          _showSuccessSnackBar('Tagihan berhasil dihapus');
        },
        onDeleteDebt: (id) async {
          setState(() => _debts.removeWhere((d) => d.id == id));
          try { await Supabase.instance.client.from('debts').delete().eq('id', id); } catch (_) {}
          _saveAllData();
          _showSuccessSnackBar('Hutang/Piutang berhasil dihapus');
        },
      ),
      ProfileTab(
        userId: _currentUserId,
        isGuest: _currentUserId == 'guest',
        wallets: _wallets,
        transactions: _transactions,
        savings: _savings,
        bills: _bills,
        debts: _debts,
        currencyFormatter: currencyFormatter,
        onLogout: () async {
          try {
            await Supabase.instance.client.auth.signOut();
          } catch (_) {}
          final prefs = await SharedPreferences.getInstance();
          await prefs.remove('is_guest');
          if (mounted) {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthGate()));
          }
        },
        onSwitchToGuest: () async {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('is_guest', true);
          if (mounted) {
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainDashboard()));
          }
        },
      ),
      HelpTab(),
    ];

    return Scaffold(
      body: PageTransitionSwitcher(
        duration: const Duration(milliseconds: 300),
        transitionBuilder: (Widget child, Animation<double> primaryAnimation, Animation<double> secondaryAnimation) {
          return FadeThroughTransition(
            animation: primaryAnimation,
            secondaryAnimation: secondaryAnimation,
            child: child,
          );
        },
        child: pages[_currentIndex],
      ),
      bottomNavigationBar: ResponsiveBottomNavBar(
        currentIndex: _currentIndex,
        onTap: (val) => setState(() => _currentIndex = val),
        notificationCount: _bills.where((b) => !b.isPaid).length + 
                         _debts.where((d) => !d.isSettled).length,
      ),
    );
  }
}

// Responsive Bottom Navigation Bar with Morphing + Bounce Animation
class ResponsiveBottomNavBar extends StatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final int notificationCount;

  const ResponsiveBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.notificationCount = 0,
  });

  @override
  State<ResponsiveBottomNavBar> createState() => _ResponsiveBottomNavBarState();
}

class _ResponsiveBottomNavBarState extends State<ResponsiveBottomNavBar> 
    with TickerProviderStateMixin {
  late AnimationController _controller;
  late AnimationController _bounceController;
  int _tappedIndex = -1;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
    _bounceController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
  }

  @override
  void didUpdateWidget(covariant ResponsiveBottomNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      _controller.forward(from: 0);
    }
  }

  void _handleTap(int index) {
    if (index == widget.currentIndex) return;
    
    // Trigger bounce animation
    _tappedIndex = index;
    _bounceController.forward(from: 0).then((_) {
      _tappedIndex = -1;
      widget.onTap(index);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _bounceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;
    final cs = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        
        // Determine responsive configuration based on screen width
        bool isCompact = width < 400;
        bool isMedium = width >= 400 && width < 600;
        bool isWide = width >= 600;

        // Define destinations with both full and short labels
        final destinations = [
          {'icon': Icons.dashboard_outlined, 'selectedIcon': Icons.dashboard, 
           'label': 'Utama', 'shortLabel': 'Utama'},
          {'icon': Icons.bar_chart_outlined, 'selectedIcon': Icons.bar_chart, 
           'label': 'Laporan', 'shortLabel': 'Lapor'},
          {'icon': Icons.pie_chart_outline, 'selectedIcon': Icons.pie_chart, 
           'label': 'Budget', 'shortLabel': 'Budget'},
          {'icon': Icons.category_outlined, 'selectedIcon': Icons.category, 
           'label': 'Kategori', 'shortLabel': 'Kat'},
          {'icon': Icons.folder_open_outlined, 'selectedIcon': Icons.folder, 
           'label': 'Fitur Lain', 'shortLabel': 'Lain'},
          {'icon': Icons.person_outline, 'selectedIcon': Icons.person, 
           'label': 'Profil', 'shortLabel': 'Profil'},
          {'icon': Icons.help_outline, 'selectedIcon': Icons.help, 
           'label': 'Panduan', 'shortLabel': 'Bantuan'},
        ];

        // Determine label based on screen width
        String getLabel(int index) {
          if (isWide) return destinations[index]['label'] as String;
          if (isMedium) return destinations[index]['shortLabel'] as String;
          return ''; // Icon only for compact screens
        }

        // Responsive height and padding
        final navHeight = isCompact ? 60.0 : (isMedium ? 65.0 : 70.0);
        final iconSize = isCompact ? 22.0 : (isMedium ? 24.0 : 26.0);
        final selectedIconSize = isCompact ? 26.0 : (isMedium ? 28.0 : 30.0);
        final fontSize = isCompact ? 9.0 : (isMedium ? 10.0 : 11.0);
        final horizontalPadding = isCompact ? 4.0 : (isMedium ? 6.0 : 8.0);
        final verticalPadding = isCompact ? 4.0 : (isMedium ? 5.0 : 6.0);

        return AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            return NavigationBar(
              selectedIndex: widget.currentIndex,
              onDestinationSelected: _handleTap,
              height: navHeight,
              backgroundColor: isDark ? const Color(0xFF1F1F1F) : Colors.white,
              indicatorColor: Colors.transparent,
              labelBehavior: isCompact 
                  ? NavigationDestinationLabelBehavior.alwaysHide
                  : NavigationDestinationLabelBehavior.alwaysShow,
              animationDuration: const Duration(milliseconds: 300),
              destinations: List.generate(destinations.length, (index) {
                final isSelected = index == widget.currentIndex;
                final isTapped = _tappedIndex == index && !isSelected;
                
                return NavigationDestination(
                  icon: _buildIcon(
                    context: context,
                    icon: destinations[index]['icon'] as IconData,
                    selectedIcon: destinations[index]['selectedIcon'] as IconData,
                    isSelected: isSelected,
                    isTapped: isTapped,
                    bounceAnimation: _bounceController,
                    index: index,
                    tappedIndex: _tappedIndex,
                    isDark: isDark,
                    primaryColor: primaryColor,
                    iconSize: iconSize,
                    selectedIconSize: selectedIconSize,
                    padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: verticalPadding),
                  ),
                  label: getLabel(index),
                );
              }),
            );
          },
        );
      },
    );
  }

  Widget _buildIcon({
    required BuildContext context,
    required IconData icon,
    required IconData selectedIcon,
    required bool isSelected,
    required bool isTapped,
    required AnimationController bounceAnimation,
    required int index,
    required int tappedIndex,
    required bool isDark,
    required Color primaryColor,
    required double iconSize,
    required double selectedIconSize,
    required EdgeInsetsGeometry padding,
  }) {
    final cs = Theme.of(context).colorScheme;
    final iconColor = isSelected ? primaryColor : (isDark ? Colors.grey.shade400 : Colors.grey.shade600);
    final backgroundColor = isSelected ? primaryColor.withOpacity(0.15) : Colors.transparent;
    
    return AnimatedBuilder(
      animation: Listenable.merge([_controller, bounceAnimation]),
      builder: (context, child) {
        double scale = 1.0;
        if (tappedIndex == index) {
          scale = 1.0 + (0.3 * bounceAnimation.value * (1 - bounceAnimation.value) * 4);
        } else if (isSelected) {
          scale = 1.0 + (0.1 * _controller.value);
        }
        
        return AnimatedScale(
          scale: scale,
          duration: const Duration(milliseconds: 200),
          curve: Curves.elasticOut,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            transitionBuilder: (Widget child, Animation<double> animation) {
              return ScaleTransition(
                scale: animation,
                child: FadeTransition(opacity: animation, child: child),
              );
            },
            child: AnimatedContainer(
              key: ValueKey(isSelected ? 'selected_$index' : 'unselected_$index'),
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutBack,
              padding: padding,
              decoration: BoxDecoration(
                color: backgroundColor,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                isSelected ? selectedIcon : icon,
                color: iconColor,
                size: isSelected ? selectedIconSize : iconSize,
              ),
            ),
          ),
        );
      },
    );
  }
}

// Keep old AnimatedBottomNavBar for backward compatibility (can be removed later)
class AnimatedBottomNavBar extends StatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const AnimatedBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  State<AnimatedBottomNavBar> createState() => _AnimatedBottomNavBarState();
}

class _AnimatedBottomNavBarState extends State<AnimatedBottomNavBar> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
  }

  @override
  void didUpdateWidget(covariant AnimatedBottomNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;
    final destinations = [
      {'icon': Icons.dashboard_outlined, 'selectedIcon': Icons.dashboard, 'label': 'Utama'},
      {'icon': Icons.bar_chart_outlined, 'selectedIcon': Icons.bar_chart, 'label': 'Laporan'},
      {'icon': Icons.pie_chart_outline, 'selectedIcon': Icons.pie_chart, 'label': 'Budget'},
      {'icon': Icons.category_outlined, 'selectedIcon': Icons.category, 'label': 'Kategori'},
      {'icon': Icons.folder_open_outlined, 'selectedIcon': Icons.folder, 'label': 'Fitur Lain'},
      {'icon': Icons.person_outline, 'selectedIcon': Icons.person, 'label': 'Profil'},
      {'icon': Icons.help_outline, 'selectedIcon': Icons.help, 'label': 'Panduan'},
    ];

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return NavigationBar(
          selectedIndex: widget.currentIndex,
          onDestinationSelected: widget.onTap,
          height: 70,
          backgroundColor: isDark ? const Color(0xFF1F1F1F) : Colors.white,
          indicatorColor: primaryColor.withOpacity(0.15),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          animationDuration: const Duration(milliseconds: 300),
          destinations: List.generate(destinations.length, (index) {
            final isSelected = index == widget.currentIndex;
            return NavigationDestination(
              icon: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutBack,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isSelected ? primaryColor.withOpacity(0.15) : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  isSelected
                      ? destinations[index]['selectedIcon'] as IconData
                      : destinations[index]['icon'] as IconData,
                  color: isSelected ? primaryColor : (isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                  size: isSelected ? 28 : 24,
                ),
              ),
              selectedIcon: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutBack,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  destinations[index]['selectedIcon'] as IconData,
                  color: primaryColor,
                  size: 28,
                ),
              ),
              label: destinations[index]['label'] as String,
            );
          }),
        );
      },
    );
  }
}

// 1. Tab Utama
class HomeDashboardTab extends StatelessWidget {
  final List<Wallet> wallets;
  final List<TransactionModel> transactions;
  final List<CategoryModel> categories;
  final NumberFormat currencyFormatter;
  final String userId;
  final Function(TransactionModel, String) onAddTransaction;
  final Function(TransactionModel, String) onEditTransaction;
  final Function(String) onDeleteTransaction;
  final Function(Wallet) onAddWallet;
  final Function(String) onDeleteWallet;
  final Function(String) onAddCategory;
  final Function(CategoryModel) onUpdateCategory;
  final Function(String) onDeleteCategory;
  final List<Budget> budgets;

  const HomeDashboardTab({
    super.key,
    required this.wallets,
    required this.transactions,
    required this.categories,
    required this.currencyFormatter,
    required this.userId,
    required this.onAddTransaction,
    required this.onEditTransaction,
    required this.onDeleteTransaction,
    required this.onAddWallet,
    required this.onDeleteWallet,
    required this.onAddCategory,
    required this.onUpdateCategory,
    required this.onDeleteCategory,
    required this.budgets,
  });

  double get totalBalance => wallets.fold(0, (sum, item) => sum + item.balance);
  double get totalIncome => transactions.where((t) => t.isIncome).fold(0, (sum, t) => sum + t.amount);
  double get totalExpense => transactions.where((t) => !t.isIncome).fold(0, (sum, t) => sum + t.amount);

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 10) return 'Selamat Pagi';
    if (hour < 15) return 'Selamat Siang';
    if (hour < 18) return 'Selamat Sore';
    return 'Selamat Malam';
  }

  String get _userName {
    if (userId == 'guest') return 'Sobat Motrich';
    final email = Supabase.instance.client.auth.currentUser?.email ?? '';
    return email.split('@').first;
  }

  IconData _getTimeIcon() {
    final hour = DateTime.now().hour;
    if (hour < 10) return Icons.wb_sunny_outlined;
    if (hour < 15) return Icons.wb_sunny;
    if (hour < 18) return Icons.brightness_4;
    return Icons.nightlight_round;
  }

  String _getMotivationalMessage() {
    final hour = DateTime.now().hour;
    if (hour < 10) return 'Mulai hari dengan catatan keuangan yang rapi!';
    if (hour < 15) return 'Tetap semangat mengelola keuangan hari ini!';
    if (hour < 18) return 'Waktunya evaluasi pengeluaran siang ini.';
    return 'Akhirkan hari dengan mencatat keuanganmu.';
  }

  void _showAddWalletModal(BuildContext context) {
    final nameController = TextEditingController();
    final balanceController = TextEditingController();
    String type = 'Cash';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom + 20, left: 20, right: 20, top: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Tambah Dompet / Rekening', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Nama Dompet / Bank (cth: BCA)', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: balanceController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Saldo Awal (Rp)', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: type,
                items: ['Cash', 'Bank', 'E-Wallet', 'Investasi'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                onChanged: (val) => setModalState(() => type = val!),
                decoration: const InputDecoration(labelText: 'Tipe', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                onPressed: () {
                  final name = nameController.text.trim();
                  final balance = double.tryParse(balanceController.text) ?? 0;
                  if (name.isNotEmpty) {
                    final w = Wallet(
                      id: _uuid.v4(),
                      userId: userId,
                      name: name,
                      type: type,
                      balance: balance,
                    );
                    onAddWallet(w);
                    Navigator.pop(context);
                  }
                },
                child: const Text('Simpan Dompet', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddCategoryModal(BuildContext context) {
    final catController = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom + 20, left: 20, right: 20, top: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Tambah Kategori Baru', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            TextField(controller: catController, decoration: const InputDecoration(labelText: 'Nama Kategori (cth: Hobi, Langganan)', border: OutlineInputBorder())),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: () {
                final cat = catController.text.trim();
                if (cat.isNotEmpty && !categories.any((c) => c.name.toLowerCase() == cat.toLowerCase())) {
                  onAddCategory(cat);
                  Navigator.pop(context);
                }
              },
              child: const Text('Simpan Kategori', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddModal(BuildContext context) {
    if (wallets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Buat Dompet/Rekening terlebih dahulu!')));
      return;
    }

    final titleController = TextEditingController();
    final amountController = TextEditingController();
    bool isIncome = false;
    String category = categories.isNotEmpty ? categories.first.name : 'Lainnya';
    String selectedWalletId = wallets.first.id;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom + 20, left: 20, right: 20, top: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Catat Transaksi', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              TextField(controller: titleController, decoration: const InputDecoration(labelText: 'Keterangan', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: amountController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Jumlah (Rp)', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text('Tipe: '),
                  ChoiceChip(label: const Text('Pengeluaran'), selected: !isIncome, selectedColor: Colors.red.shade100, onSelected: (val) => setModalState(() => isIncome = false)),
                  const SizedBox(width: 8),
                  ChoiceChip(label: const Text('Pemasukan'), selected: isIncome, selectedColor: Colors.green.shade100, onSelected: (val) => setModalState(() => isIncome = true)),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: category,
                items: categories.map((c) => DropdownMenuItem(
                  value: c.name,
                  child: Row(
                    children: [
                      Icon(_getIconData(c.icon), size: 18, color: Color(c.color)),
                      const SizedBox(width: 8),
                      Text(c.name),
                    ],
                  ),
                )).toList(),
                onChanged: (val) => setModalState(() => category = val!),
                decoration: const InputDecoration(labelText: 'Kategori', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: selectedWalletId,
                items: wallets.map((w) => DropdownMenuItem(value: w.id, child: Text('${w.name} (${w.type})'))).toList(),
                onChanged: (val) => setModalState(() => selectedWalletId = val!),
                decoration: const InputDecoration(labelText: 'Sumber Dompet', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                onPressed: () {
                  final title = titleController.text.trim();
                  // Hapus titik/koma untuk parsing angka format Indonesia (misal: 50.000 -> 50000)
                  final cleanAmount = amountController.text.replaceAll(RegExp(r'[.,]'), '');
                  final amount = double.tryParse(cleanAmount) ?? 0;
                  
                  if (title.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Keterangan wajib diisi'), backgroundColor: Colors.red),
                    );
                    return;
                  }
                  if (amount <= 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Jumlah harus lebih dari 0'), backgroundColor: Colors.red),
                    );
                    return;
                  }
                  if (wallets.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Buat Dompet/Rekening terlebih dahulu!'), backgroundColor: Colors.red),
                    );
                    return;
                  }
                  
                  final tx = TransactionModel(
                    id: _uuid.v4(),
                    userId: userId,
                    title: title,
                    amount: amount,
                    isIncome: isIncome,
                    category: category,
                    walletId: selectedWalletId,
                    date: DateTime.now(),
                  );
                  onAddTransaction(tx, selectedWalletId);
                  Navigator.pop(context);
                },
                child: const Text('Simpan Transaksi', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showTransactionOptions(BuildContext context, TransactionModel tx) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
            ),
            Text(tx.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('${tx.isIncome ? '+' : '-'}${currencyFormatter.format(tx.amount)}', 
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: tx.isIncome ? Colors.green : Colors.red)),
            const SizedBox(height: 4),
            Text('${tx.category} • ${DateFormat('dd MMM yyyy', 'id_ID').format(tx.date)}', style: TextStyle(color: Colors.grey.shade600)),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: Icon(Icons.edit, size: 20),
                    label: const Text('Edit'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: BorderSide(color: Theme.of(context).colorScheme.primary),
                      foregroundColor: Theme.of(context).colorScheme.primary,
                    ),
                    onPressed: () {
                      Navigator.pop(context);
                      _showEditTransactionModal(context, tx);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    icon: Icon(Icons.delete, size: 20),
                    label: const Text('Hapus'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      backgroundColor: Colors.red.shade600,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      Navigator.pop(context);
                      _confirmDeleteTransaction(context, tx);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteTransaction(BuildContext context, TransactionModel tx) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Transaksi?'),
        content: Text('Yakin ingin menghapus "${tx.title}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              onDeleteTransaction(tx.id);
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  void _showEditTransactionModal(BuildContext context, TransactionModel tx) {
    if (wallets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Buat Dompet/Rekening terlebih dahulu!')));
      return;
    }

    final titleController = TextEditingController(text: tx.title);
    final amountController = TextEditingController(text: currencyFormatter.format(tx.amount).replaceAll('Rp', '').replaceAll('.', '').trim());
    bool isIncome = tx.isIncome;
    String category = tx.category;
    String selectedWalletId = tx.walletId;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom + 20, left: 20, right: 20, top: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Edit Transaksi', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              TextField(controller: titleController, decoration: const InputDecoration(labelText: 'Keterangan', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: amountController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Jumlah (Rp)', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text('Tipe: '),
                  ChoiceChip(label: const Text('Pengeluaran'), selected: !isIncome, selectedColor: Colors.red.shade100, onSelected: (val) => setModalState(() => isIncome = false)),
                  const SizedBox(width: 8),
                  ChoiceChip(label: const Text('Pemasukan'), selected: isIncome, selectedColor: Colors.green.shade100, onSelected: (val) => setModalState(() => isIncome = true)),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: category,
                items: categories.map((c) => DropdownMenuItem(value: c.name, child: Row(
                  children: [
                    Icon(_getIconData(c.icon), size: 18, color: Color(c.color)),
                    const SizedBox(width: 8),
                    Text(c.name),
                  ],
                ))).toList(),
                onChanged: (val) => setModalState(() => category = val!),
                decoration: const InputDecoration(labelText: 'Kategori', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: selectedWalletId,
                items: wallets.map((w) => DropdownMenuItem(value: w.id, child: Text('${w.name} (${w.type})'))).toList(),
                onChanged: (val) => setModalState(() => selectedWalletId = val!),
                decoration: const InputDecoration(labelText: 'Sumber Dompet', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                onPressed: () {
                  final title = titleController.text.trim();
                  final cleanAmount = amountController.text.replaceAll(RegExp(r'[.,]'), '');
                  final amount = double.tryParse(cleanAmount) ?? 0;
                  
                  if (title.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Keterangan wajib diisi'), backgroundColor: Colors.red),
                    );
                    return;
                  }
                  if (amount <= 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Jumlah harus lebih dari 0'), backgroundColor: Colors.red),
                    );
                    return;
                  }
                  if (wallets.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Buat Dompet/Rekening terlebih dahulu!'), backgroundColor: Colors.red),
                    );
                    return;
                  }
                  
                  final updatedTx = TransactionModel(
                    id: tx.id,
                    userId: userId,
                    title: title,
                    amount: amount,
                    isIncome: isIncome,
                    category: category,
                    walletId: selectedWalletId,
                    date: tx.date,
                  );
                  onEditTransaction(updatedTx, selectedWalletId);
                  Navigator.pop(context);
                },
                child: const Text('Simpan Perubahan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _getIconData(String iconName) {
    switch (iconName) {
      case 'restaurant': return Icons.restaurant;
      case 'directions_bus': return Icons.directions_bus;
      case 'shopping_bag': return Icons.shopping_bag;
      case 'attach_money': return Icons.attach_money;
      case 'receipt': return Icons.receipt;
      case 'movie': return Icons.movie;
      case 'trending_up': return Icons.trending_up;
      case 'local_hospital': return Icons.local_hospital;
      case 'school': return Icons.school;
      default: return Icons.category;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Motrich Financial Manager', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(icon: Icon(themeNotifier.isDarkMode ? Icons.light_mode : Icons.dark_mode), onPressed: () => themeNotifier.toggleTheme()),
          IconButton(
            icon: Icon(Icons.logout),
            onPressed: () async {
              try {
                await Supabase.instance.client.auth.signOut();
              } catch (_) {}
              final prefs = await SharedPreferences.getInstance();
              await prefs.remove('is_guest');
              if (context.mounted) {
                Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthGate()));
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Total Balance Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [
                Theme.of(context).colorScheme.primaryContainer,
                Theme.of(context).colorScheme.primary,
              ]),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [BoxShadow(color: Theme.of(context).colorScheme.primary.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Total Saldo Keseluruhan', style: TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 4),
                Text(currencyFormatter.format(totalBalance), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white)),
                const Divider(color: Colors.white24, height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(children: [
                      Icon(Icons.arrow_downward, color: Colors.greenAccent, size: 18),
                      const SizedBox(width: 4),
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Masuk', style: TextStyle(color: Colors.white70, fontSize: 10)),
                        Text(currencyFormatter.format(totalIncome), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                      ]),
                    ]),
                    Row(children: [
                      Icon(Icons.arrow_upward, color: Colors.redAccent, size: 18),
                      const SizedBox(width: 4),
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Keluar', style: TextStyle(color: Colors.white70, fontSize: 10)),
                        Text(currencyFormatter.format(totalExpense), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                      ]),
                    ]),
                  ],
                ),
              ],
            ),
          ).animate(onPlay: (controller) => controller.repeat(reverse: true))
            .scale(begin: const Offset(1.0, 1.0), end: const Offset(1.015, 1.015), duration: 2500.ms, curve: Curves.easeInOutSine)
            .moveY(begin: 0, end: -5, duration: 2500.ms, curve: Curves.easeInOutSine),
          const SizedBox(height: 20),

          // Greeting Card
      Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _getTimeIcon(),
                  color: Theme.of(context).colorScheme.primary,
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$_greeting, $_userName! 👋',
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _getMotivationalMessage(),
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 20),

      // Wallets Section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Dompet & Rekening', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              Row(
                children: [
                  TextButton.icon(onPressed: () => _showAddCategoryModal(context), icon: Icon(Icons.category, size: 14), label: const Text('Kategori')),
                  TextButton.icon(onPressed: () => _showAddWalletModal(context), icon: Icon(Icons.add, size: 14), label: const Text('Dompet')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          wallets.isEmpty
              ? Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade300)),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Lottie.asset(
                          'assets/animations/empty_wallet.json',
                          width: 120,
                          height: 120,
                          repeat: true,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Belum ada dompet/rekening.\nKlik "Dompet" untuk tambah.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                )
              : SizedBox(
                  height: 100,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: wallets.length,
                    itemBuilder: (context, index) {
                      final w = wallets[index];
                      return Container(
                        width: 160,
                        margin: const EdgeInsets.only(right: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(16), border: Border.all(color: Theme.of(context).colorScheme.primary.withOpacity(0.3))),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(child: Text(w.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13), overflow: TextOverflow.ellipsis)),
                                InkWell(onTap: () => onDeleteWallet(w.id), child: Icon(Icons.close, size: 14, color: Colors.grey)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(currencyFormatter.format(w.balance), style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold, fontSize: 14)),
                            const SizedBox(height: 2),
                            Text(w.type, style: TextStyle(color: Colors.grey.shade500, fontSize: 10)),
                          ],
                        ),
                      );
                    },
                  ),
                ),
          const SizedBox(height: 20),

          // Recent Transactions
          const Text('Transaksi Terbaru', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          transactions.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(30),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Lottie.asset(
                          'assets/animations/empty_wallet.json',
                          width: 150,
                          height: 150,
                          repeat: true,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Belum ada transaksi.',
                          style: TextStyle(color: Colors.grey, fontSize: 16),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: transactions.length > 5 ? 5 : transactions.length,
                  itemBuilder: (context, index) {
                    final tx = transactions[index];
                    return Card(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      child: InkWell(
                        onTap: () => _showTransactionOptions(context, tx),
                        borderRadius: BorderRadius.circular(12),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: tx.isIncome ? Colors.green.shade50 : Colors.red.shade50,
                            child: Icon(tx.isIncome ? Icons.arrow_downward : Icons.arrow_upward, color: tx.isIncome ? Colors.green : Colors.red),
                          ),
                          title: Text(tx.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('${tx.category} • ${DateFormat('dd MMM', 'id_ID').format(tx.date)}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('${tx.isIncome ? '+' : '-'}${currencyFormatter.format(tx.amount)}', style: TextStyle(fontWeight: FontWeight.bold, color: tx.isIncome ? Colors.green : Colors.red)),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
      ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        onPressed: () => _showAddModal(context),
        icon: Icon(Icons.add),
        label: const Text('Transaksi'),
      ),
    );
  }
}

// 2. Tab Laporan
class ReportTab extends StatefulWidget {
  final List<TransactionModel> transactions;
  final NumberFormat currencyFormatter;

  const ReportTab({super.key, required this.transactions, required this.currencyFormatter});

  @override
  State<ReportTab> createState() => _ReportTabState();
}

class _ReportTabState extends State<ReportTab> {
  String _period = 'Bulanan';

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    List<TransactionModel> filtered = widget.transactions.where((tx) {
      if (_period == 'Harian') {
        return tx.date.year == now.year && tx.date.month == now.month && tx.date.day == now.day;
      } else if (_period == 'Mingguan') {
        return now.difference(tx.date).inDays <= 7;
      } else if (_period == 'Bulanan') {
        return tx.date.year == now.year && tx.date.month == now.month;
      } else {
        return tx.date.year == now.year;
      }
    }).toList();

    double income = filtered.where((t) => t.isIncome).fold(0, (sum, t) => sum + t.amount);
    double expense = filtered.where((t) => !t.isIncome).fold(0, (sum, t) => sum + t.amount);

    return Scaffold(
      appBar: AppBar(title: const Text('Laporan Keuangan', style: TextStyle(fontWeight: FontWeight.bold))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'Harian', label: Text('Hari')),
                  ButtonSegment(value: 'Mingguan', label: Text('Minggu')),
                  ButtonSegment(value: 'Bulanan', label: Text('Bulan')),
                  ButtonSegment(value: 'Tahunan', label: Text('Tahun')),
                ],
                selected: {_period},
                onSelectionChanged: (val) => setState(() => _period = val.first),
                multiSelectionEnabled: false,
                style: ButtonStyle(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(16), border: Border.all(color: Theme.of(context).colorScheme.primary.withOpacity(0.3))),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Column(children: [
                  const Text('Pemasukan', style: TextStyle(color: Colors.grey)),
                  Text(widget.currencyFormatter.format(income), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green, fontSize: 16)),
                ]),
                const VerticalDivider(),
                Column(children: [
                  const Text('Pengeluaran', style: TextStyle(color: Colors.grey)),
                  Text(widget.currencyFormatter.format(expense), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red, fontSize: 16)),
                ]),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: filtered.isEmpty
                ? const Center(child: Text('Tidak ada laporan untuk periode ini.', style: TextStyle(color: Colors.grey)))
                : ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final tx = filtered[index];
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: tx.isIncome ? Colors.green.shade50 : Colors.red.shade50,
                          child: Icon(tx.isIncome ? Icons.arrow_downward : Icons.arrow_upward, color: tx.isIncome ? Colors.green : Colors.red),
                        ),
                        title: Text(tx.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${tx.category} • ${DateFormat('dd MMM yyyy', 'id_ID').format(tx.date)}'),
                        trailing: Text('${tx.isIncome ? '+' : '-'}${widget.currencyFormatter.format(tx.amount)}', style: TextStyle(fontWeight: FontWeight.bold, color: tx.isIncome ? Colors.green : Colors.red)),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// 3. Tab Budget
class BudgetTab extends StatefulWidget {
  final List<Budget> budgets;
  final List<TransactionModel> transactions;
  final List<CategoryModel> categories;
  final NumberFormat currencyFormatter;
  final Function(List<Budget>) onUpdateBudget;

  const BudgetTab({super.key, required this.budgets, required this.transactions, required this.categories, required this.currencyFormatter, required this.onUpdateBudget});

  @override
  State<BudgetTab> createState() => _BudgetTabState();
}

class _BudgetTabState extends State<BudgetTab> with SingleTickerProviderStateMixin {
  late List<Budget> _budgets;
  late AnimationController _fabController;

  @override
  void initState() {
    super.initState();
    _budgets = List.from(widget.budgets);
    _fabController = AnimationController(vsync: this);
  }

  @override
  void dispose() {
    _fabController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant BudgetTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.budgets != widget.budgets) {
      _budgets = List.from(widget.budgets);
    }
  }

  void _notifyUpdate() {
    widget.onUpdateBudget(_budgets);
  }

  double _getSpentForBudget(Budget b) {
    final now = DateTime.now();
    if (b.categoryId != null) {
      // Per-category budget - sum expenses for this category
      return widget.transactions
          .where((t) => !t.isIncome && t.category == b.categoryId)
          .fold(0.0, (sum, t) => sum + t.amount);
    }
    // Global budget
    if (b.period == 'Harian') {
      return widget.transactions
          .where((t) => !t.isIncome && t.date.day == now.day && t.date.month == now.month && t.date.year == now.year)
          .fold(0.0, (sum, t) => sum + t.amount);
    } else if (b.period == 'Bulanan') {
      return widget.transactions
          .where((t) => !t.isIncome && t.date.month == now.month && t.date.year == now.year)
          .fold(0.0, (sum, t) => sum + t.amount);
    } else if (b.period == 'Tahunan') {
      return widget.transactions
          .where((t) => !t.isIncome && t.date.year == now.year)
          .fold(0.0, (sum, t) => sum + t.amount);
    }
    return 0.0;
  }

  String _getBudgetTitle(Budget b) {
    if (b.categoryId != null) {
      final cat = widget.categories.firstWhere((c) => c.id == b.categoryId, orElse: () => CategoryModel(id: '', userId: '', name: 'Kategori', icon: 'category', color: 0xFF757575, type: 'expense', sortOrder: 0));
      return 'Budget ${cat.name}';
    }
    return 'Budget ${b.period}';
  }

  void _showAddBudgetModal(BuildContext context) {
    final amountController = TextEditingController();
    String period = 'Bulanan';
    String? categoryId;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom + 20, left: 20, right: 20, top: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Tambah Budget', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              TextField(controller: amountController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Jumlah (Rp)', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: period,
                items: ['Harian', 'Bulanan', 'Tahunan', 'Per Kategori'].map((p) => DropdownMenuItem(value: p, child: Text(p))).toList(),
                onChanged: (val) => setModalState(() => period = val!),
                decoration: const InputDecoration(labelText: 'Periode', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              if (period == 'Per Kategori') ...[
                DropdownButtonFormField<String>(
                  value: categoryId,
                  hint: const Text('Pilih Kategori'),
                  items: widget.categories
                      .where((c) => c.type == 'expense' || c.type == 'both')
                      .map((c) => DropdownMenuItem(value: c.id, child: Row(
                        children: [
                          Icon(_getIconData(c.icon), size: 18, color: Color(c.color)),
                          const SizedBox(width: 8),
                          Text(c.name),
                        ],
                      ))).toList(),
                  onChanged: (val) => setModalState(() => categoryId = val),
                  decoration: const InputDecoration(labelText: 'Kategori', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
              ],
              ElevatedButton(
                style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                onPressed: () {
                  final cleanAmount = amountController.text.replaceAll(RegExp(r'[.,]'), '');
                  final amount = double.tryParse(cleanAmount) ?? 0;
                  if (amount <= 0) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Jumlah harus lebih dari 0'), backgroundColor: Colors.red));
                    return;
                  }
                  if (period == 'Per Kategori' && categoryId == null) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pilih kategori'), backgroundColor: Colors.red));
                    return;
                  }
                  
                  final newBudget = Budget(
                    id: _uuid.v4(),
                    userId: widget.budgets.isNotEmpty ? widget.budgets.first.userId : 'guest',
                    period: period == 'Per Kategori' ? 'Kategori' : period,
                    categoryId: period == 'Per Kategori' ? categoryId : null,
                    limit: amount,
                  );
                  
                  setState(() => _budgets.add(newBudget));
                  _notifyUpdate();
                  Navigator.pop(context);
                },
                child: const Text('Simpan Budget', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showEditBudgetModal(BuildContext context, Budget budget) {
    final amountController = TextEditingController(text: widget.currencyFormatter.format(budget.limit).replaceAll('Rp', '').replaceAll('.', '').trim());
    String period = budget.period == 'Kategori' ? 'Per Kategori' : budget.period;
    String? categoryId = budget.categoryId;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom + 20, left: 20, right: 20, top: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Edit Budget', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              TextField(controller: amountController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Jumlah (Rp)', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: period,
                items: ['Harian', 'Bulanan', 'Tahunan', 'Per Kategori'].map((p) => DropdownMenuItem(value: p, child: Text(p))).toList(),
                onChanged: (val) => setModalState(() => period = val!),
                decoration: const InputDecoration(labelText: 'Periode', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              if (period == 'Per Kategori') ...[
                DropdownButtonFormField<String>(
                  value: categoryId,
                  hint: const Text('Pilih Kategori'),
                  items: widget.categories
                      .where((c) => c.type == 'expense' || c.type == 'both')
                      .map((c) => DropdownMenuItem(value: c.id, child: Row(
                        children: [
                          Icon(_getIconData(c.icon), size: 18, color: Color(c.color)),
                          const SizedBox(width: 8),
                          Text(c.name),
                        ],
                      ))).toList(),
                  onChanged: (val) => setModalState(() => categoryId = val),
                  decoration: const InputDecoration(labelText: 'Kategori', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        setState(() => _budgets.removeWhere((b) => b.id == budget.id));
                        _notifyUpdate();
                        Navigator.pop(context);
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: BorderSide(color: Colors.red.shade700),
                        foregroundColor: Colors.red.shade700,
                      ),
                      child: const Text('Hapus'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                      onPressed: () {
                        final cleanAmount = amountController.text.replaceAll(RegExp(r'[.,]'), '');
                        final amount = double.tryParse(cleanAmount) ?? 0;
                        if (amount <= 0) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Jumlah harus lebih dari 0'), backgroundColor: Colors.red));
                          return;
                        }
                        if (period == 'Per Kategori' && categoryId == null) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pilih kategori'), backgroundColor: Colors.red));
                          return;
                        }
                        
                        setState(() {
                          final idx = _budgets.indexWhere((b) => b.id == budget.id);
                          if (idx != -1) {
                            _budgets[idx] = Budget(
                              id: budget.id,
                              userId: budget.userId,
                              period: period == 'Per Kategori' ? 'Kategori' : period,
                              categoryId: period == 'Per Kategori' ? categoryId : null,
                              limit: amount,
                            );
                          }
                        });
                        _notifyUpdate();
                        Navigator.pop(context);
                      },
                      child: const Text('Simpan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _getIconData(String iconName) {
    switch (iconName) {
      case 'restaurant': return Icons.restaurant;
      case 'directions_bus': return Icons.directions_bus;
      case 'shopping_bag': return Icons.shopping_bag;
      case 'attach_money': return Icons.attach_money;
      case 'receipt': return Icons.receipt;
      case 'movie': return Icons.movie;
      case 'trending_up': return Icons.trending_up;
      case 'local_hospital': return Icons.local_hospital;
      case 'school': return Icons.school;
      default: return Icons.category;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Anggaran Pengeluaran', style: TextStyle(fontWeight: FontWeight.bold))),
      body: _budgets.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Lottie.asset(
                    'assets/animations/empty_wallet.json',
                    width: 120,
                    height: 120,
                    repeat: true,
                  ),
                  const SizedBox(height: 16),
                  Text('Belum ada budget', style: TextStyle(fontSize: 18, color: Colors.grey.shade600)),
                  const SizedBox(height: 8),
                  Text('Tambah budget untuk mulai mengelola pengeluaran', style: TextStyle(color: Colors.grey.shade500)),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: _budgets.map((b) {
                final spent = _getSpentForBudget(b);
                final progress = b.limit > 0 ? (spent / b.limit).clamp(0.0, 1.0) : 0.0;
                final isOver = spent > b.limit;
                final remaining = b.limit - spent;

                return Card(
                  margin: const EdgeInsets.only(bottom: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: InkWell(
                    onTap: () => _showEditBudgetModal(context, b),
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(_getBudgetTitle(b), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              ),
                              Text('${widget.currencyFormatter.format(spent)} / ${widget.currencyFormatter.format(b.limit)}', 
                                style: TextStyle(fontWeight: FontWeight.bold, color: isOver ? Colors.red : Theme.of(context).colorScheme.primary)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          LinearProgressIndicator(value: progress, color: isOver ? Colors.red : Theme.of(context).colorScheme.primary, backgroundColor: Colors.grey.shade300, minHeight: 8),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(isOver ? '⚠️ Melewati batas!' : 'Sisa: ${widget.currencyFormatter.format(remaining)}', 
                                style: TextStyle(color: isOver ? Colors.red : Colors.green, fontSize: 12)),
                              Text(b.categoryId != null ? 'Per Kategori' : b.period, style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        onPressed: () => _showAddBudgetModal(context),
        icon: Lottie.asset(
          'assets/animations/plus_bounce.json',
          width: 24,
          height: 24,
          repeat: false,
          controller: _fabController,
          onLoaded: (composition) {
            _fabController.duration = composition.duration;
          },
        ),
        label: const Text('Budget Baru'),
      ),
    );
  }
}

class Budget {
  final String id;
  final String userId;
  final String period; // 'Harian', 'Bulanan', 'Tahunan', 'Kategori'
  final String? categoryId; // null = global, isi = per kategori
  final double limit;

  Budget({required this.id, required this.userId, required this.period, this.categoryId, required this.limit});

  Map<String, dynamic> toJson() => {
    'id': id,
    'user_id': userId,
    'period': period,
    'category_id': categoryId,
    'limit': limit,
  };

  factory Budget.fromJson(Map<String, dynamic> json) => Budget(
    id: json['id'].toString(),
    userId: json['user_id']?.toString() ?? '',
    period: json['period'],
    categoryId: json['category_id']?.toString(),
    limit: (json['limit'] as num).toDouble(),
  );
}

class CategoryModel {
  final String id;
  final String userId;
  final String name;
  final String icon; // Material icon name
  final int color; // ARGB int
  final String type; // 'income', 'expense', 'both'
  final int sortOrder;

  CategoryModel({
    required this.id,
    required this.userId,
    required this.name,
    required this.icon,
    required this.color,
    required this.type,
    required this.sortOrder,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'user_id': userId,
    'name': name,
    'icon': icon,
    'color': color,
    'type': type,
    'sort_order': sortOrder,
  };

  factory CategoryModel.fromJson(Map<String, dynamic> json) => CategoryModel(
    id: json['id'].toString(),
    userId: json['user_id']?.toString() ?? '',
    name: json['name'],
    icon: json['icon'] ?? 'folder',
    color: (json['color'] as num?)?.toInt() ?? 4280391456, // Default blue
    type: json['type'] ?? 'expense',
    sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
  );
}

// Category Tab
class CategoryTab extends StatefulWidget {
  final List<CategoryModel> categories;
  final NumberFormat currencyFormatter;
  final String userId;
  final Function(CategoryModel) onAddCategory;
  final Function(CategoryModel) onUpdateCategory;
  final Function(String) onDeleteCategory;

  const CategoryTab({
    super.key,
    required this.categories,
    required this.currencyFormatter,
    required this.userId,
    required this.onAddCategory,
    required this.onUpdateCategory,
    required this.onDeleteCategory,
  });

  @override
  State<CategoryTab> createState() => _CategoryTabState();
}

class _CategoryTabState extends State<CategoryTab> {
  late List<CategoryModel> _categories;

  @override
  void initState() {
    super.initState();
    _categories = List.from(widget.categories);
  }

  @override
  void didUpdateWidget(covariant CategoryTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.categories != widget.categories) {
      _categories = List.from(widget.categories);
    }
  }

  void _notifyUpdate() {
    // No direct callback needed as parent manages state
  }

  static const List<Map<String, dynamic>> _availableIcons = [
    {'name': 'restaurant', 'icon': Icons.restaurant},
    {'name': 'directions_bus', 'icon': Icons.directions_bus},
    {'name': 'shopping_bag', 'icon': Icons.shopping_bag},
    {'name': 'attach_money', 'icon': Icons.attach_money},
    {'name': 'receipt', 'icon': Icons.receipt},
    {'name': 'movie', 'icon': Icons.movie},
    {'name': 'trending_up', 'icon': Icons.trending_up},
    {'name': 'local_hospital', 'icon': Icons.local_hospital},
    {'name': 'school', 'icon': Icons.school},
    {'name': 'category', 'icon': Icons.category},
    {'name': 'coffee', 'icon': Icons.coffee},
    {'name': 'local_gas_station', 'icon': Icons.local_gas_station},
    {'name': 'flight', 'icon': Icons.flight},
    {'name': 'hotel', 'icon': Icons.hotel},
    {'name': 'shopping_cart', 'icon': Icons.shopping_cart},
    {'name': 'account_balance', 'icon': Icons.account_balance},
    {'name': 'savings', 'icon': Icons.savings},
    {'name': 'credit_card', 'icon': Icons.credit_card},
    {'name': 'payments', 'icon': Icons.payments},
    {'name': 'wallet', 'icon': Icons.wallet},
  ];

  static const List<int> _availableColors = [
    0xFFFF5722, // Deep Orange
    0xFFFF9800, // Orange
    0xFFFFC107, // Amber
    0xFF8BC34A, // Light Green
    0xFF4CAF50, // Green
    0xFF00BCD4, // Cyan
    0xFF2196F3, // Blue
    0xFF3F51B5, // Indigo
    0xFF673AB7, // Deep Purple
    0xFF9C27B0, // Purple
    0xFFE91E63, // Pink
    0xFFF44336, // Red
    0xFF795548, // Brown
    0xFF607D8B, // Blue Grey
  ];

  void _showAddCategoryModal(BuildContext context) {
    final nameController = TextEditingController();
    String selectedIcon = 'category';
    int selectedColor = 0xFF2196F3;
    String selectedType = 'expense';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom + 20, left: 20, right: 20, top: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Tambah Kategori', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Nama Kategori', border: OutlineInputBorder())),
              const SizedBox(height: 16),
              Text('Tipe:', style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Row(
                children: [
                  ChoiceChip(
                    label: const Text('Pengeluaran'),
                    selected: selectedType == 'expense',
                    selectedColor: Colors.red.shade100,
                    onSelected: (val) => setModalState(() => selectedType = 'expense'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Pemasukan'),
                    selected: selectedType == 'income',
                    selectedColor: Colors.green.shade100,
                    onSelected: (val) => setModalState(() => selectedType = 'income'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Keduanya'),
                    selected: selectedType == 'both',
                    selectedColor: Theme.of(context).colorScheme.primaryContainer,
                    onSelected: (val) => setModalState(() => selectedType = 'both'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Icon:', style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              SizedBox(
                height: 100,
                child: GridView.builder(
                  scrollDirection: Axis.horizontal,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 1, mainAxisSpacing: 8, childAspectRatio: 1),
                  itemCount: _availableIcons.length,
                  itemBuilder: (context, index) {
                    final iconData = _availableIcons[index];
                    final isSelected = iconData['name'] == selectedIcon;
                    return GestureDetector(
                      onTap: () => setModalState(() => selectedIcon = iconData['name']),
                      child: Container(
                        decoration: BoxDecoration(
                          color: isSelected ? Theme.of(context).colorScheme.primaryContainer : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: isSelected ? Theme.of(context).colorScheme.primary : Colors.transparent, width: 2),
                        ),
                        child: Icon(iconData['icon'], color: isSelected ? Theme.of(context).colorScheme.primary : Colors.grey.shade600, size: 28),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              Text('Warna:', style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              SizedBox(
                height: 50,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _availableColors.length,
                  itemBuilder: (context, index) {
                    final color = _availableColors[index];
                    final isSelected = color == selectedColor;
                    return GestureDetector(
                      onTap: () => setModalState(() => selectedColor = color),
                      child: Container(
                        width: 40,
                        height: 40,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          color: Color(color),
                          shape: BoxShape.circle,
                          border: Border.all(color: isSelected ? Colors.white : Colors.transparent, width: 3),
                          boxShadow: isSelected ? [BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))] : [],
                        ),
                        child: isSelected ? Icon(Icons.check, color: Colors.white, size: 20) : null,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                onPressed: () {
                  final name = nameController.text.trim();
                  if (name.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nama kategori wajib diisi'), backgroundColor: Colors.red));
                    return;
                  }
                  if (_categories.any((c) => c.name.toLowerCase() == name.toLowerCase())) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kategori sudah ada'), backgroundColor: Colors.red));
                    return;
                  }
                  
                  final newCategory = CategoryModel(
                    id: _uuid.v4(),
                    userId: widget.userId,
                    name: name,
                    icon: selectedIcon,
                    color: selectedColor,
                    type: selectedType,
                    sortOrder: _categories.length,
                  );
                  
                  setState(() => _categories.add(newCategory));
                  widget.onAddCategory(newCategory);
                  Navigator.pop(context);
                },
                child: const Text('Simpan Kategori', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showEditCategoryModal(BuildContext context, CategoryModel category) {
    final nameController = TextEditingController(text: category.name);
    String selectedIcon = category.icon;
    int selectedColor = category.color;
    String selectedType = category.type;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom + 20, left: 20, right: 20, top: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Edit Kategori', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Nama Kategori', border: OutlineInputBorder())),
              const SizedBox(height: 16),
              Text('Tipe:', style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Row(
                children: [
                  ChoiceChip(
                    label: const Text('Pengeluaran'),
                    selected: selectedType == 'expense',
                    selectedColor: Colors.red.shade100,
                    onSelected: (val) => setModalState(() => selectedType = 'expense'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Pemasukan'),
                    selected: selectedType == 'income',
                    selectedColor: Colors.green.shade100,
                    onSelected: (val) => setModalState(() => selectedType = 'income'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Keduanya'),
                    selected: selectedType == 'both',
                    selectedColor: Theme.of(context).colorScheme.primaryContainer,
                    onSelected: (val) => setModalState(() => selectedType = 'both'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Icon:', style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              SizedBox(
                height: 100,
                child: GridView.builder(
                  scrollDirection: Axis.horizontal,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 1, mainAxisSpacing: 8, childAspectRatio: 1),
                  itemCount: _availableIcons.length,
                  itemBuilder: (context, index) {
                    final iconData = _availableIcons[index];
                    final isSelected = iconData['name'] == selectedIcon;
                    return GestureDetector(
                      onTap: () => setModalState(() => selectedIcon = iconData['name']),
                      child: Container(
                        decoration: BoxDecoration(
                          color: isSelected ? Theme.of(context).colorScheme.primaryContainer : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: isSelected ? Theme.of(context).colorScheme.primary : Colors.transparent, width: 2),
                        ),
                        child: Icon(iconData['icon'], color: isSelected ? Theme.of(context).colorScheme.primary : Colors.grey.shade600, size: 28),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              Text('Warna:', style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              SizedBox(
                height: 50,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _availableColors.length,
                  itemBuilder: (context, index) {
                    final color = _availableColors[index];
                    final isSelected = color == selectedColor;
                    return GestureDetector(
                      onTap: () => setModalState(() => selectedColor = color),
                      child: Container(
                        width: 40,
                        height: 40,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          color: Color(color),
                          shape: BoxShape.circle,
                          border: Border.all(color: isSelected ? Colors.white : Colors.transparent, width: 3),
                          boxShadow: isSelected ? [BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))] : [],
                        ),
                        child: isSelected ? Icon(Icons.check, color: Colors.white, size: 20) : null,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        setState(() => _categories.removeWhere((c) => c.id == category.id));
                        widget.onDeleteCategory(category.id);
                        Navigator.pop(context);
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: BorderSide(color: Colors.red.shade700),
                        foregroundColor: Colors.red.shade700,
                      ),
                      child: const Text('Hapus'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                      onPressed: () {
                        final name = nameController.text.trim();
                        if (name.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nama kategori wajib diisi'), backgroundColor: Colors.red));
                          return;
                        }
                        if (_categories.any((c) => c.id != category.id && c.name.toLowerCase() == name.toLowerCase())) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kategori sudah ada'), backgroundColor: Colors.red));
                          return;
                        }
                        
                        final updatedCategory = CategoryModel(
                          id: category.id,
                          userId: category.userId,
                          name: name,
                          icon: selectedIcon,
                          color: selectedColor,
                          type: selectedType,
                          sortOrder: category.sortOrder,
                        );
                        
                        setState(() {
                          final idx = _categories.indexWhere((c) => c.id == category.id);
                          if (idx != -1) _categories[idx] = updatedCategory;
                        });
                        widget.onUpdateCategory(updatedCategory);
                        Navigator.pop(context);
                      },
                      child: const Text('Simpan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _getIconData(String iconName) {
    switch (iconName) {
      case 'restaurant': return Icons.restaurant;
      case 'directions_bus': return Icons.directions_bus;
      case 'shopping_bag': return Icons.shopping_bag;
      case 'attach_money': return Icons.attach_money;
      case 'receipt': return Icons.receipt;
      case 'movie': return Icons.movie;
      case 'trending_up': return Icons.trending_up;
      case 'local_hospital': return Icons.local_hospital;
      case 'school': return Icons.school;
      case 'category': return Icons.category;
      case 'coffee': return Icons.coffee;
      case 'local_gas_station': return Icons.local_gas_station;
      case 'flight': return Icons.flight;
      case 'hotel': return Icons.hotel;
      case 'shopping_cart': return Icons.shopping_cart;
      case 'account_balance': return Icons.account_balance;
      case 'savings': return Icons.savings;
      case 'credit_card': return Icons.credit_card;
      case 'payments': return Icons.payments;
      case 'wallet': return Icons.wallet;
      default: return Icons.category;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Kategori', style: TextStyle(fontWeight: FontWeight.bold))),
      body: _categories.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Lottie.asset(
                    'assets/animations/empty_wallet.json',
                    width: 120,
                    height: 120,
                    repeat: true,
                  ),
                  const SizedBox(height: 16),
                  Text('Belum ada kategori', style: TextStyle(fontSize: 18, color: Colors.grey.shade600)),
                  const SizedBox(height: 8),
                  Text('Tambah kategori untuk mengorganisir transaksi', style: TextStyle(color: Colors.grey.shade500)),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: _categories.map((cat) {
                final isIncome = cat.type == 'income';
                final isExpense = cat.type == 'expense';
                final isBoth = cat.type == 'both';
                
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: InkWell(
                    onTap: () => _showEditCategoryModal(context, cat),
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              color: Color(cat.color).withOpacity(0.15),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(_getIconData(cat.icon), color: Color(cat.color), size: 26),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(cat.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 6,
                                  children: [
                                    if (isExpense)
                                      Chip(
                                        label: const Text('Pengeluaran', style: TextStyle(fontSize: 10)),
                                        backgroundColor: Colors.red.shade50,
                                        labelStyle: TextStyle(color: Colors.red.shade700),
                                        padding: EdgeInsets.zero,
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    if (isIncome)
                                      Chip(
                                        label: const Text('Pemasukan', style: TextStyle(fontSize: 10)),
                                        backgroundColor: Colors.green.shade50,
                                        labelStyle: TextStyle(color: Colors.green.shade700),
                                        padding: EdgeInsets.zero,
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    if (isBoth)
                                      Chip(
                                        label: const Text('Keduanya', style: TextStyle(fontSize: 10)),
                                        backgroundColor: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.4),
                                        labelStyle: TextStyle(color: Theme.of(context).colorScheme.primary),
                                        padding: EdgeInsets.zero,
                                        visualDensity: VisualDensity.compact,
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right, color: Colors.grey.shade400),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        onPressed: () => _showAddCategoryModal(context),
        icon: Icon(Icons.add),
        label: const Text('Kategori Baru'),
      ),
    );
  }
}

// 4. Tab Fitur Lainnya (Tabungan, Tagihan, Utang)
class MoreModulesTab extends StatelessWidget {
  final List<SavingGoal> savings;
  final List<Bill> bills;
  final List<Debt> debts;
  final NumberFormat currencyFormatter;
  final String userId;
  final VoidCallback onUpdate;
  final Function(SavingGoal) onAddSaving;
  final Function(Bill) onAddBill;
  final Function(Debt) onAddDebt;
  final Function(String) onDeleteSaving;
  final Function(String) onDeleteBill;
  final Function(String) onDeleteDebt;

  const MoreModulesTab({
    super.key,
    required this.savings,
    required this.bills,
    required this.debts,
    required this.currencyFormatter,
    required this.userId,
    required this.onUpdate,
    required this.onAddSaving,
    required this.onAddBill,
    required this.onAddDebt,
    required this.onDeleteSaving,
    required this.onDeleteBill,
    required this.onDeleteDebt,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Fitur Keuangan Lainnya', style: TextStyle(fontWeight: FontWeight.bold))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('🎯 Target Tabungan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              TextButton.icon(onPressed: () => _showAddSavingModal(context), icon: Icon(Icons.add, size: 16), label: const Text('Tambah')),
            ],
          ),
          const SizedBox(height: 8),
          savings.isEmpty
              ? Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade300)),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Lottie.asset(
                          'assets/animations/empty_wallet.json',
                          width: 100,
                          height: 100,
                          repeat: true,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Belum ada target tabungan.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: savings.map((s) => Card(
                        child: ListTile(
                          title: Text(s.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('Terkumpul: ${currencyFormatter.format(s.currentAmount)} dari ${currencyFormatter.format(s.targetAmount)}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: Icon(Icons.add_circle, color: Theme.of(context).colorScheme.primary),
                                onPressed: () {
                                  s.currentAmount += 100000;
                                  onUpdate();
                                },
                              ),
                              IconButton(icon: Icon(Icons.delete_outline, color: Colors.grey), onPressed: () => onDeleteSaving(s.id)),
                            ],
                          ),
                        ),
                      )).toList(),
                ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('💡 Pengingat Tagihan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              TextButton.icon(onPressed: () => _showAddBillModal(context), icon: Icon(Icons.add, size: 16), label: const Text('Tambah')),
            ],
          ),
          const SizedBox(height: 8),
          bills.isEmpty
              ? Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade300)),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Lottie.asset(
                          'assets/animations/empty_wallet.json',
                          width: 100,
                          height: 100,
                          repeat: true,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Belum ada tagihan.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: bills.map((bill) => Card(
                        child: ListTile(
                          title: Text(bill.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('${currencyFormatter.format(bill.amount)} • Jatuh tempo: ${DateFormat('dd MMM yyyy', 'id_ID').format(bill.dueDate)}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Checkbox(
                                value: bill.isPaid,
                                onChanged: (val) {
                                  bill.isPaid = val ?? false;
                                  onUpdate();
                                },
                              ),
                              IconButton(icon: Icon(Icons.delete_outline, color: Colors.grey), onPressed: () => onDeleteBill(bill.id)),
                            ],
                          ),
                        ),
                      )).toList(),
                ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('🤝 Utang & Piutang', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              TextButton.icon(onPressed: () => _showAddDebtModal(context), icon: Icon(Icons.add, size: 16), label: const Text('Tambah')),
            ],
          ),
          const SizedBox(height: 8),
          debts.isEmpty
              ? Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade300)),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Lottie.asset(
                          'assets/animations/empty_wallet.json',
                          width: 100,
                          height: 100,
                          repeat: true,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Belum ada utang/piutang.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: debts.map((d) => Card(
                        child: ListTile(
                          leading: Icon(d.isPayable ? Icons.call_made : Icons.call_received, color: d.isPayable ? Colors.red : Colors.green),
                          title: Text(d.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('${d.isPayable ? "Utang saya" : "Piutang orang"} • ${currencyFormatter.format(d.amount)}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Switch(
                                value: d.isSettled,
                                onChanged: (val) {
                                  d.isSettled = val;
                                  onUpdate();
                                },
                              ),
                              IconButton(icon: Icon(Icons.delete_outline, color: Colors.grey), onPressed: () => onDeleteDebt(d.id)),
                            ],
                          ),
                        ),
                      )).toList(),
                ),
        ],
      ),
    );
  }

  void _showAddSavingModal(BuildContext context) {
    final titleController = TextEditingController();
    final targetController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom + 20, left: 20, right: 20, top: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Tambah Target Tabungan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            TextField(controller: titleController, decoration: const InputDecoration(labelText: 'Nama Target (cth: Beli Laptop)', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: targetController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Target Amount (Rp)', border: OutlineInputBorder())),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: () {
                final title = titleController.text.trim();
                final target = double.tryParse(targetController.text) ?? 0;
                if (title.isNotEmpty && target > 0) {
                  final s = SavingGoal(
                    id: _uuid.v4(),
                    userId: userId,
                    title: title,
                    targetAmount: target,
                    currentAmount: 0,
                  );
                  onAddSaving(s);
                  Navigator.pop(context);
                }
              },
              child: const Text('Simpan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddBillModal(BuildContext context) {
    final titleController = TextEditingController();
    final amountController = TextEditingController();
    DateTime dueDate = DateTime.now().add(const Duration(days: 7));

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom + 20, left: 20, right: 20, top: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Tambah Tagihan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              TextField(controller: titleController, decoration: const InputDecoration(labelText: 'Nama Tagihan (cth: Listrik)', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: amountController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Jumlah (Rp)', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              ListTile(
                title: const Text('Jatuh Tempo'),
                subtitle: Text(DateFormat('dd MMM yyyy', 'id_ID').format(dueDate)),
                trailing: Icon(Icons.calendar_today),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: dueDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null) setModalState(() => dueDate = picked);
                },
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                onPressed: () {
                  final title = titleController.text.trim();
                  final amount = double.tryParse(amountController.text) ?? 0;
                  if (title.isNotEmpty && amount > 0) {
                    final b = Bill(
                      id: _uuid.v4(),
                      userId: userId,
                      title: title,
                      amount: amount,
                      dueDate: dueDate,
                      isPaid: false,
                    );
                    onAddBill(b);
                    Navigator.pop(context);
                  }
                },
                child: const Text('Simpan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddDebtModal(BuildContext context) {
    final nameController = TextEditingController();
    final amountController = TextEditingController();
    bool isPayable = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom + 20, left: 20, right: 20, top: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Tambah Utang / Piutang', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Nama Orang', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: amountController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Jumlah (Rp)', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text('Tipe: '),
                  ChoiceChip(label: const Text('Utang Saya'), selected: isPayable, selectedColor: Colors.red.shade100, onSelected: (val) => setModalState(() => isPayable = true)),
                  const SizedBox(width: 8),
                  ChoiceChip(label: const Text('Piutang Orang'), selected: !isPayable, selectedColor: Colors.green.shade100, onSelected: (val) => setModalState(() => isPayable = false)),
                ],
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                onPressed: () {
                  final name = nameController.text.trim();
                  final amount = double.tryParse(amountController.text) ?? 0;
                  if (name.isNotEmpty && amount > 0) {
                    final d = Debt(
                      id: _uuid.v4(),
                      userId: userId,
                      name: name,
                      amount: amount,
                      isPayable: isPayable,
                      isSettled: false,
                    );
                    onAddDebt(d);
                    Navigator.pop(context);
                  }
                },
                child: const Text('Simpan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Profile Tab
class ProfileTab extends StatelessWidget {
  final String userId;
  final bool isGuest;
  final List<Wallet> wallets;
  final List<TransactionModel> transactions;
  final List<SavingGoal> savings;
  final List<Bill> bills;
  final List<Debt> debts;
  final NumberFormat currencyFormatter;
  final VoidCallback onLogout;
  final VoidCallback onSwitchToGuest;

  const ProfileTab({
    super.key,
    required this.userId,
    required this.isGuest,
    required this.wallets,
    required this.transactions,
    required this.savings,
    required this.bills,
    required this.debts,
    required this.currencyFormatter,
    required this.onLogout,
    required this.onSwitchToGuest,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil & Pengaturan', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: PageTransitionSwitcher(
        duration: const Duration(milliseconds: 400),
        transitionBuilder: (Widget child, Animation<double> primaryAnimation, Animation<double> secondaryAnimation) {
          return FadeThroughTransition(
            animation: primaryAnimation,
            secondaryAnimation: secondaryAnimation,
            child: child,
          );
        },
        child: SingleChildScrollView(
          key: ValueKey(isGuest),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Account Status Card
              Center(
                child: Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                      CircleAvatar(
                        radius: 40,
                        backgroundColor: isGuest ? Colors.orange.shade100 : Theme.of(context).colorScheme.primaryContainer,
                        child: Icon(
                          isGuest ? Icons.person_outline : Icons.account_circle,
                          size: 48,
                          color: isGuest ? Colors.orange.shade700 : Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        isGuest ? 'Mode Tamu (Guest)' : 'Terhubung ke Cloud',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: isGuest ? Colors.orange.shade800 : Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isGuest
                            ? 'Data tersimpan lokal di perangkat. Login untuk sinkronisasi cloud.'
                            : 'Email: ${Supabase.instance.client.auth.currentUser?.email ?? userId}',
                        style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      if (isGuest)
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Theme.of(context).colorScheme.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () {
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
                          },
                          icon: Icon(Icons.cloud_upload),
                          label: const Text('Masuk / Daftar ke Cloud', style: TextStyle(fontWeight: FontWeight.bold)),
                        )
                      else
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red.shade700,
                            side: BorderSide(color: Colors.red.shade300),
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: onLogout,
                          icon: Icon(Icons.logout),
                          label: const Text('Keluar (Logout)', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                    ],
                  ),
                ),
              ),
              ),
              const SizedBox(height: 20),

              // App Info
              const Text('Informasi Aplikasi', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Column(
                  children: [
                    ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer, borderRadius: BorderRadius.circular(10)),
                        child: Icon(Icons.info_outline, color: Theme.of(context).colorScheme.primary),
                      ),
                      title: const Text('Versi Aplikasi'),
                      trailing: Text('v1.0.0+1', style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary)),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: Colors.green.shade100, borderRadius: BorderRadius.circular(10)),
                        child: Icon(Icons.copyright, color: Colors.green),
                      ),
                      title: const Text('Copyright'),
                      subtitle: const Text('© 2026 Motrich Manager. All rights reserved.'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: Colors.purple.shade100, borderRadius: BorderRadius.circular(10)),
                        child: Icon(Icons.security, color: Colors.purple),
                      ),
                      title: const Text('Keamanan Data'),
                      subtitle: Text(isGuest
                          ? 'Data tersimpan lokal (SharedPreferences). Tidak ada enkripsi cloud.'
                          : 'Data disinkronkan ke Supabase (PostgreSQL) dengan RLS per user.'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: Colors.orange.shade100, borderRadius: BorderRadius.circular(10)),
                        child: Icon(Icons.sync, color: Colors.orange),
                      ),
                      title: const Text('Mode Penyimpanan'),
                      subtitle: Text(isGuest ? 'Lokal (Offline-First)' : 'Cloud (Supabase) + Cache Lokal'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Theme Color Picker
              const Text('Tema Warna', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Pilih warna tema aplikasi', style: TextStyle(fontSize: 14, color: Colors.grey)),
                      const SizedBox(height: 16),
                      AnimatedBuilder(
                        animation: themeNotifier,
                        builder: (context, _) {
                          final themeColors = [
                            {'name': 'Biru', 'color': 0xFF2196F3},
                            {'name': 'Hijau', 'color': 0xFF4CAF50},
                            {'name': 'Pink', 'color': 0xFFE91E63},
                            {'name': 'Kuning', 'color': 0xFFFFC107},
                            {'name': 'Ungu', 'color': 0xFF9C27B0},
                            {'name': 'Orange', 'color': 0xFFFF9800},
                            {'name': 'Merah', 'color': 0xFFF44336},
                            {'name': 'Teal', 'color': 0xFF009688},
                          ];
                          return Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: themeColors.map((t) {
                              final color = Color(t['color'] as int);
                              final isSelected = themeNotifier.seedColorValue == t['color'];
                              return GestureDetector(
                                onTap: () => themeNotifier.setSeedColor(color),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: color,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: isSelected ? Colors.white : Colors.transparent,
                                      width: 4,
                                    ),
                                    boxShadow: isSelected
                                        ? [BoxShadow(color: color.withOpacity(0.5), blurRadius: 8, spreadRadius: 2)]
                                        : [],
                                  ),
                                  child: isSelected
                                      ? Icon(Icons.check, color: Colors.white, size: 28)
                                      : null,
                                ),
                              );
                            }).toList(),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Statistics Summary
              const Text('Ringkasan Data', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.3,
                children: [
                  _buildStatCard(context, 'Dompet', wallets.length.toString(), Icons.account_balance_wallet, Theme.of(context).colorScheme.primary),
                  _buildStatCard(context, 'Transaksi', transactions.length.toString(), Icons.receipt_long, Colors.green),
                  _buildStatCard(context, 'Tabungan', savings.length.toString(), Icons.savings, Colors.purple),
                  _buildStatCard(context, 'Tagihan', bills.length.toString(), Icons.notifications_active, Colors.orange),
                  _buildStatCard(context, 'Utang/Piutang', debts.length.toString(), Icons.people, Colors.red),
                  _buildStatCard(context, 'Total Saldo', currencyFormatter.format(wallets.fold(0.0, (sum, w) => sum + w.balance)), Icons.attach_money, Colors.teal),
                ],
              ),
              const SizedBox(height: 24),

              // Switch Mode Button (if logged in)
              if (!isGuest)
                Center(
                  child: TextButton.icon(
                    onPressed: onSwitchToGuest,
                    icon: Icon(Icons.person_outline, color: Colors.orange),
                    label: const Text('Beralih ke Mode Tamu', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.w600)),
                  ),
                ),
              const SizedBox(height: 20),

              // Copyright footer
              Center(
                child: Text(
                  '© 2026 Motrich Manager — v1.0.0+1\nDibuat dengan Flutter & Supabase',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard(BuildContext context, String label, String value, IconData icon, Color color) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(height: 10),
            Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
          ],
        ),
      ),
    );
  }
}

// Help / Guide Tab
class HelpTab extends StatelessWidget {
  const HelpTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Panduan & Bantuan', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Hero / Welcome
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    colors: [Theme.of(context).colorScheme.primary, Theme.of(context).colorScheme.primary.withOpacity(0.7)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.auto_awesome, size: 48, color: Colors.white),
                    const SizedBox(height: 16),
                    const Text('Selamat Datang di Motrich!', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
                    const SizedBox(height: 8),
                    const Text('Aplikasi pencatat keuangan pribadi dengan kendali penuh. Kelola dompet, catat transaksi, atur budget, dan target tabungan dengan mudah.', style: TextStyle(fontSize: 14, color: Colors.white70, height: 1.4)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Guide Sections
            _buildGuideSection(context, '🚀 Memulai', [
              'Pilih **Mode Tamu** untuk penggunaan instan tanpa login (data di HP saja).',
              'Pilih **Masuk/Daftar** untuk sinkronisasi ke Cloud (Supabase) — aman saat ganti HP.',
              'Mode Tamu bisa beralih ke Cloud kapan saja dari halaman Profil.',
            ]),
            _buildGuideSection(context, '💰 Manajemen Dompet & Rekening', [
              'Klik tombol **"+ Dompet"** di halaman Utama untuk menambah dompet/rekening baru.',
              'Pilih tipe: **Cash** (Tunai), **Bank** (Rekening), **E-Wallet** (GoPay, OVO, dll), atau **Investasi**.',
              'Set saldo awal, lalu klik **Simpan Dompet**.',
              'Hapus dompet dengan klik ikon **✕** pada kartu dompet (hanya jika saldo 0).',
            ]),
            _buildGuideSection(context, '📝 Mencatat Transaksi', [
              'Tekan tombol **FAB (+)** di kanan bawah halaman Utama.',
              'Isi keterangan, jumlah, pilih **Pemasukan** atau **Pengeluaran**.',
              'Pilih **Kategori** (bisa ditambah sendiri via tombol "Kategori").',
              'Pilih **Sumber Dompet** asal dana.',
              'Saldo dompet otomatis berkurang/bertambah sesuai jenis transaksi.',
              'Hapus transaksi dengan ikon **sampah** pada daftar transaksi.',
            ]),
            _buildGuideSection(context, '🏷️ Kustomisasi Kategori', [
              'Klik tombol **"Kategori"** di halaman Utama untuk menambah kategori baru.',
              'Kategori bebas: "Nongkrong", "Hobi", "Langganan", dll.',
              'Kategori baru langsung muncul di dropdown saat catat transaksi.',
            ]),
            _buildGuideSection(context, '📊 Anggaran (Budget)', [
              'Tab **Budget** menampilkan batas Harian / Bulanan / Tahunan.',
              'Progress bar otomatis hitung pengeluaran vs batas yang ditetapkan.',
              'Merah = melebihi batas. Hijau = aman.',
              'Budget default bisa diubah di kode (budget Harian/Bulanan/Tahunan).',
            ]),
            _buildGuideSection(context, '🎯 Target Tabungan', [
              'Tab **Fitur Lain > Target Tabungan**.',
              'Tambah target: nama (cth: "Beli Laptop") + nominal target.',
              'Klik **"+ Rp100.000"** untuk menambah progress tabungan.',
            ]),
            _buildGuideSection(context, '💡 Pengingat Tagihan', [
              'Tab **Fitur Lain > Pengingat Tagihan**.',
              'Tambah tagihan: nama, jumlah, tanggal jatuh tempo.',
              'Centang **checkbox** saat sudah bayar (badge "Lunas").',
            ]),
            _buildGuideSection(context, '🤝 Utang & Piutang', [
              'Tab **Fitur Lain > Utang & Piutang**.',
              'Pilih tipe: **Utang Saya** (pinjam orang) atau **Piutang** (orang pinjam ke saya).',
              'Toggle **switch** saat sudah lunas/lunas dibayar.',
            ]),
            _buildGuideSection(context, '🌓 Mode Gelap / Terang', [
              'Klik ikon **matahari/bulan** di AppBar halaman Utama.',
              'Preferensi otomatis tersimpan dan dipulihkan saat buka aplikasi.',
            ]),
            _buildGuideSection(context, '☁️ Sinkronisasi Cloud', [
              'Login dengan Email/Password via Supabase Auth.',
              'Data otomatis tersimpan ke database PostgreSQL (RLS per user).',
              'Ganti HP → Login akun sama → Data lengkap kembali.',
            ]),
            _buildGuideSection(context, '📤 Ekspor / Impor Data (Manual)', [
              'Data tersimpan di SharedPreferences (mode Tamu) / Supabase (Cloud).',
              'Untuk backup manual: gunakan fitur Export/Import di pengajuan pengembangan lanjutan.',
            ]),

            const SizedBox(height: 24),

            // FAQ
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: ExpansionTile(
                leading: Icon(Icons.question_answer, color: Theme.of(context).colorScheme.primary),
                title: const Text('Pertanyaan Umum (FAQ)', style: TextStyle(fontWeight: FontWeight.bold)),
                children: [
                  _buildFaqItem('Apakah data saya aman?', 'Ya. Mode Cloud menggunakan Supabase dengan Row Level Security — hanya Anda yang bisa akses data milik Anda. Mode Tamu data di HP Anda saja.'),
                  _buildFaqItem('Bisa pakai di beberapa HP?', 'Ya, gunakan Mode Cloud (Login). Data akan sinkron otomatis.'),
                  _buildFaqItem('Bisa pindah dari Tamu ke Cloud?', 'Ya, buka halaman Profil → klik "Masuk / Daftar ke Cloud".'),
                  _buildFaqItem('Bagaimana cara hapus semua data?', 'Mode Tamu: Hapus aplikasi / Clear Storage. Mode Cloud: Hapus akun di Supabase Dashboard.'),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Footer
            Center(
              child: Text(
                'Motrich Manager v1.0.0+1\n© 2026 — Dibuat dengan ❤️ Flutter & Supabase',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildGuideSection(BuildContext context, String title, List<String> steps) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ExpansionTile(
        initiallyExpanded: false,
        leading: Icon(Icons.arrow_right, color: Theme.of(context).colorScheme.primary),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        children: steps.map((step) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Text('• $step', style: TextStyle(fontSize: 13, color: Colors.grey.shade700, height: 1.5)),
        )).toList(),
      ),
    );
  }

  Widget _buildFaqItem(String q, String a) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('❓ $q', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(height: 4),
          Text(a, style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
          const SizedBox(height: 8),
          const Divider(height: 1),
        ],
      ),
    );
  }
}
