import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'create_account_screen.dart';
import 'home_dashboard.dart';
import 'acadease_logo.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // ================= CONTROLLERS =================

  final studentIdController = TextEditingController();
  final passwordController = TextEditingController();

  bool showPassword = false;
  bool showStudentIdError = false;
  bool showPasswordError = false;
  bool isLoading = false;

  String? loginError;

  // ================= COLORS =================

  static const Color navy = Color(0xFF192B4A);
  static const Color blue = Color(0xFF2857D9);
  static const Color background = Color(0xFFF6F8FC);
  static const Color borderColor = Color(0xFFD8E2F2);
  static const Color muted = Color(0xFF687A99);

  @override
  void dispose() {
    studentIdController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  // ================= LOGIN =================

  Future<void> login() async {
    if (isLoading) return;

    setState(() {
      showStudentIdError =
          studentIdController.text.trim().isEmpty;

      showPasswordError =
          passwordController.text.isEmpty;

      loginError = null;
    });

    if (showStudentIdError || showPasswordError) {
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final result = await ApiService.loginStudent(
        studentId: studentIdController.text.trim(),
        password: passwordController.text,
      );

      if (!mounted) return;

      if (result['success'] == true) {
        // ========================================
        // NEW: GET LOGGED-IN STUDENT INFORMATION
        // ========================================

        // Support API results with or without
        // a nested "data" object.
        final dynamic responseData = result['data'];

        final Map<String, dynamic> studentData =
        responseData is Map
            ? Map<String, dynamic>.from(responseData)
            : result;

        final String studentId =
            studentData['student_id']?.toString() ?? '';

        final String studentName =
            studentData['student_name']?.toString() ?? '';

        final String studentCourse =
            studentData['student_course']?.toString() ?? '';

        final String studentYear =
            studentData['student_year']?.toString() ?? '';

        // Make sure the API returned all details.
        if (studentId.isEmpty ||
            studentName.isEmpty ||
            studentCourse.isEmpty ||
            studentYear.isEmpty) {
          setState(() {
            loginError =
            'Login succeeded, but student information '
                'is missing. Please check the API response.';
          });
          return;
        }

        // ========================================
        // NEW: PASS STUDENT DATA TO DASHBOARD
        // ========================================

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => HomeDashboard(
              studentId: studentId,
              studentName: studentName,
              studentCourse: studentCourse,
              studentYear: studentYear,
            ),
          ),
        );
      } else {
        setState(() {
          loginError =
              result['message']?.toString() ??
                  'Unable to log in. Please try again.';
        });
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loginError =
        'Cannot connect to the server. '
            'Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // ================= CREATE ACCOUNT =================

  void openCreateAccount() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
        const CreateAccountScreen(),
      ),
    );
  }

  // ================= FORGOT PASSWORD =================

  void openForgotPassword() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Theme(
          data: AppTheme.lightTheme,
          child: const _ForgotPasswordDialog(),
        );
      },
    );
  }

  // ================= MAIN BUILD =================

  @override
  Widget build(BuildContext context) {
    final isDesktop =
        MediaQuery.sizeOf(context).width >= 800;

    return Theme(
      data: AppTheme.lightTheme,
      child: Scaffold(
        backgroundColor: background,
        body: isDesktop
            ? _buildDesktopLayout()
            : _buildMobileLayout(),
      ),
    );
  }

  // ================= DESKTOP LAYOUT =================

  Widget _buildDesktopLayout() {
    return Row(
      children: [
        Expanded(
          child: _LoginAuroraGlow(
            child: SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight:
                  MediaQuery.sizeOf(context).height,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(40),
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    mainAxisAlignment:
                    MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius:
                          BorderRadius.circular(18),
                        ),
                        child: const AcadeaseLogo(
                          size: 85,
                        ),
                      ),

                      const SizedBox(height: 16),

                      const Text(
                        'ACADEASE',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),

                      const SizedBox(height: 40),

                      const Text(
                        'Your academic services,\n'
                            'made easy.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.bold,
                          height: 1.3,
                        ),
                      ),

                      const SizedBox(height: 18),

                      const Text(
                        'Schedule appointments, request '
                            'documents, and stay updated with '
                            'registrar announcements.',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 15,
                          height: 1.6,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),

        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: 30,
                vertical: 24,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 380,
                ),
                child: _buildLoginForm(
                  isDesktop: true,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ================= MOBILE LAYOUT =================

  Widget _buildMobileLayout() {
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            keyboardDismissBehavior:
            ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 20,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight:
                constraints.maxHeight > 40
                    ? constraints.maxHeight - 40
                    : 0,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 400,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: double.infinity,
                        padding:
                        const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 28,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius:
                          BorderRadius.circular(22),
                          border: Border.all(
                            color: borderColor,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: navy.withValues(
                                alpha: 0.06,
                              ),
                              blurRadius: 25,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: _buildLoginForm(
                          isDesktop: false,
                        ),
                      ),

                      const SizedBox(height: 24),

                      const Text(
                        'ACADEASE • Student Appointment Services',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ================= LOGIN FORM =================

  Widget _buildLoginForm({
    required bool isDesktop,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!isDesktop) ...[
          Center(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF1FF),
                borderRadius:
                BorderRadius.circular(20),
              ),
              child: const AcadeaseLogo(
                size: 78,
              ),
            ),
          ),

          const SizedBox(height: 18),
        ],

        // WELCOME HEADER
        Center(
          child: Text(
            'Welcome Student!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: isDesktop ? 26 : 25,
              fontWeight: FontWeight.bold,
              color: navy,
            ),
          ),
        ),

        const SizedBox(height: 8),

        const Center(
          child: Text(
            'Sign in to your Acadease account',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: muted,
              fontSize: 13,
            ),
          ),
        ),

        SizedBox(height: isDesktop ? 28 : 30),

        // ================= STUDENT ID =================

        _buildLabel('Student ID'),

        const SizedBox(height: 8),

        TextField(
          controller: studentIdController,
          enabled: !isLoading,
          textInputAction: TextInputAction.next,
          style: const TextStyle(
            fontSize: 14,
            color: navy,
          ),
          onChanged: (value) {
            if (value.trim().isNotEmpty &&
                showStudentIdError) {
              setState(() {
                showStudentIdError = false;
              });
            }

            if (loginError != null) {
              setState(() {
                loginError = null;
              });
            }
          },
          decoration: _inputDecoration(
            hint: 'Enter Student ID',
            icon: Icons.person_outline_rounded,
          ),
        ),

        if (showStudentIdError)
          _buildError('Please fill in Student ID'),

        const SizedBox(height: 18),

        // ================= PASSWORD =================

        _buildLabel('Password'),

        const SizedBox(height: 8),

        TextField(
          controller: passwordController,
          enabled: !isLoading,
          obscureText: !showPassword,
          enableSuggestions: false,
          autocorrect: false,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => login(),
          style: const TextStyle(
            fontSize: 14,
            color: navy,
          ),
          onChanged: (value) {
            if (value.isNotEmpty &&
                showPasswordError) {
              setState(() {
                showPasswordError = false;
              });
            }

            if (loginError != null) {
              setState(() {
                loginError = null;
              });
            }
          },
          decoration: _inputDecoration(
            hint: 'Enter password',
            icon: Icons.lock_outline_rounded,
          ).copyWith(
            suffixIcon: IconButton(
              tooltip: showPassword
                  ? 'Hide password'
                  : 'Show password',
              onPressed: () {
                setState(() {
                  showPassword = !showPassword;
                });
              },
              icon: Icon(
                showPassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: muted,
                size: 20,
              ),
            ),
          ),
        ),

        if (showPasswordError)
          _buildError('Please fill in password'),

        // ================= FORGOT PASSWORD =================

        const SizedBox(height: 8),

        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed:
            isLoading ? null : openForgotPassword,
            style: TextButton.styleFrom(
              foregroundColor: blue,
              padding: const EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 8,
              ),
            ),
            child: const Text(
              'Forgot Password?',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),

        // ================= API ERROR =================

        if (loginError != null) ...[
          const SizedBox(height: 10),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1F1),
              borderRadius:
              BorderRadius.circular(10),
              border: Border.all(
                color: const Color(0xFFF5C2C2),
              ),
            ),
            child: Row(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.error_outline,
                  color: Colors.red,
                  size: 19,
                ),

                const SizedBox(width: 8),

                Expanded(
                  child: Text(
                    loginError!,
                    style: const TextStyle(
                      color: Colors.red,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 18),

        // ================= LOGIN BUTTON =================

        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            onPressed: isLoading ? null : login,
            style: ElevatedButton.styleFrom(
              backgroundColor: blue,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius:
                BorderRadius.circular(12),
              ),
            ),
            child: isLoading
                ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Colors.white,
              ),
            )
                : const Text(
              'Log In',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),

        const SizedBox(height: 12),

        // ================= CREATE ACCOUNT BUTTON =================

        SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton(
            onPressed:
            isLoading ? null : openCreateAccount,
            style: OutlinedButton.styleFrom(
              foregroundColor: blue,
              side: const BorderSide(
                color: blue,
                width: 1.3,
              ),
              shape: RoundedRectangleBorder(
                borderRadius:
                BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Create Account',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ================= LABEL =================

  Widget _buildLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: navy,
      ),
    );
  }

  // ================= ERROR TEXT =================

  Widget _buildError(String message) {
    return Padding(
      padding: const EdgeInsets.only(
        top: 6,
        left: 4,
      ),
      child: Text(
        message,
        style: const TextStyle(
          color: Colors.red,
          fontSize: 12,
        ),
      ),
    );
  }

  // ================= INPUT DESIGN =================

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        color: Color(0xFF9CA5B5),
        fontSize: 13,
      ),
      prefixIcon: Icon(
        icon,
        color: muted,
        size: 19,
      ),
      filled: true,
      fillColor: const Color(0xFFF8FAFE),
      isDense: true,
      contentPadding:
      const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 13,
      ),
      border: OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(12),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: borderColor,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: blue,
          width: 1.6,
        ),
      ),
    );
  }
}

// ====================================================
// FORGOT PASSWORD DIALOG - CONNECTED TO FASTAPI
// ====================================================

class _ForgotPasswordDialog extends StatefulWidget {
  const _ForgotPasswordDialog();

  @override
  State<_ForgotPasswordDialog> createState() =>
      _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState
    extends State<_ForgotPasswordDialog> {
  final formKey = GlobalKey<FormState>();

  final emailController = TextEditingController();

  bool requestSubmitted = false;
  bool isSubmitting = false;

  String? requestError;

  static const Color navy = Color(0xFF192B4A);
  static const Color blue = Color(0xFF2857D9);
  static const Color muted = Color(0xFF687A99);
  static const Color borderColor = Color(0xFFD8E2F2);

  @override
  void dispose() {
    emailController.dispose();
    super.dispose();
  }

  // ================= SUBMIT RESET REQUEST =================

  Future<void> submitResetRequest() async {
    if (isSubmitting) return;

    if (!formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      isSubmitting = true;
      requestError = null;
    });

    try {
      final response = await http.post(
        Uri.parse(
          '${ApiService.baseUrl}/auth/forgot-password',
        ),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'email': emailController.text.trim(),
        }),
      ).timeout(
        const Duration(seconds: 15),
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        setState(() {
          requestSubmitted = true;
        });
      } else {
        setState(() {
          requestError =
          'Unable to request a password reset. '
              'Please try again later.';
        });
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        requestError =
        'Cannot connect to the server. '
            'Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          isSubmitting = false;
        });
      }
    }
  }

  // ================= FIELD DESIGN =================

  InputDecoration fieldDecoration({
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        color: Color(0xFF9CA5B5),
        fontSize: 13,
      ),
      prefixIcon: Icon(
        icon,
        color: muted,
        size: 20,
      ),
      filled: true,
      fillColor: const Color(0xFFF8FAFE),
      contentPadding:
      const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 15,
      ),
      border: OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(12),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: borderColor,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: blue,
          width: 1.6,
        ),
      ),
    );
  }

  // ================= DIALOG =================

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      title: Row(
        children: [
          Icon(
            requestSubmitted
                ? Icons.mark_email_read_outlined
                : Icons.lock_reset_outlined,
            color: blue,
            size: 27,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              requestSubmitted
                  ? 'Check Your Email'
                  : 'Forgot Password?',
              style: const TextStyle(
                color: navy,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
          ),
        ],
      ),

      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: requestSubmitted
              ? buildConfirmation()
              : buildRequestForm(),
        ),
      ),

      actions: requestSubmitted
          ? [
        ElevatedButton(
          onPressed: () =>
              Navigator.pop(context),
          style: ElevatedButton.styleFrom(
            backgroundColor: blue,
            foregroundColor: Colors.white,
          ),
          child: const Text('Back to Login'),
        ),
      ]
          : [
        TextButton(
          onPressed: isSubmitting
              ? null
              : () => Navigator.pop(context),
          child: const Text(
            'Cancel',
            style: TextStyle(color: muted),
          ),
        ),

        ElevatedButton(
          onPressed: isSubmitting
              ? null
              : submitResetRequest,
          style: ElevatedButton.styleFrom(
            backgroundColor: blue,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius:
              BorderRadius.circular(10),
            ),
          ),
          child: isSubmitting
              ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              color: Colors.white,
              strokeWidth: 2,
            ),
          )
              : const Text('Send Reset Link'),
        ),
      ],
    );
  }

  // ================= RESET REQUEST FORM =================

  Widget buildRequestForm() {
    return Form(
      key: formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          const Text(
            'Enter your registered email address '
                'to receive a password reset link.',
            style: TextStyle(
              fontSize: 14,
              color: navy,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 12),

          const Text(
            'If an account exists for this email, '
                'Acadease will send password reset '
                'instructions directly to your inbox.',
            style: TextStyle(
              fontSize: 12,
              color: muted,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 24),

          const Text(
            'Registered Email Address',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: navy,
            ),
          ),

          const SizedBox(height: 8),

          TextFormField(
            controller: emailController,
            enabled: !isSubmitting,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autocorrect: false,
            decoration: fieldDecoration(
              hint: 'student@example.com',
              icon: Icons.email_outlined,
            ),
            onFieldSubmitted: (_) =>
                submitResetRequest(),
            validator: (value) {
              final email = value?.trim() ?? '';

              if (email.isEmpty) {
                return 'Please enter your email address';
              }

              final emailPattern = RegExp(
                r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
              );

              if (!emailPattern.hasMatch(email)) {
                return 'Please enter a valid email address';
              }

              return null;
            },
          ),

          if (requestError != null) ...[
            const SizedBox(height: 12),

            Text(
              requestError!,
              style: const TextStyle(
                color: Colors.red,
                fontSize: 12,
              ),
            ),
          ],

          const SizedBox(height: 22),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF5FF),
              borderRadius:
              BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFFBBD0F5),
              ),
            ),
            child: const Row(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline,
                  color: blue,
                  size: 19,
                ),

                SizedBox(width: 10),

                Expanded(
                  child: Text(
                    'For your security, we do not '
                        'confirm whether an email address '
                        'belongs to an account. '
                        'Check your inbox and spam folder.',
                    style: TextStyle(
                      fontSize: 12,
                      color: navy,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ================= CONFIRMATION =================

  Widget buildConfirmation() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 70,
          height: 70,
          decoration: const BoxDecoration(
            color: Color(0xFFEAF1FF),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.mark_email_read_outlined,
            color: blue,
            size: 36,
          ),
        ),

        const SizedBox(height: 18),

        const Text(
          'Password Reset Requested',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: navy,
          ),
        ),

        const SizedBox(height: 12),

        const Text(
          'If an account exists for the email '
              'you entered, a password reset link '
              'will be sent.\n\n'
              'Open the link, create a new password, '
              'then return to Acadease and log in '
              'using your Student ID and new password.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            color: muted,
            height: 1.6,
          ),
        ),

        const SizedBox(height: 16),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF6F8FC),
            borderRadius:
            BorderRadius.circular(10),
          ),
          child: const Text(
            'Remember to check your spam folder '
                'if the email does not appear.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: muted,
            ),
          ),
        ),
      ],
    );
  }
}

// Animates the desktop branding background independently of the login form.
class _LoginAuroraGlow extends StatefulWidget {
  final Widget child;
  const _LoginAuroraGlow({required this.child});

  @override
  State<_LoginAuroraGlow> createState() => _LoginAuroraGlowState();
}

class _LoginAuroraGlowState extends State<_LoginAuroraGlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations || !TickerMode.of(context)) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(painter: _LoginAuroraPainter(_controller)),
        ),
        widget.child,
      ],
    );
  }
}

class _LoginAuroraPainter extends CustomPainter {
  final Animation<double> phase;
  _LoginAuroraPainter(this.phase) : super(repaint: phase);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final angle = phase.value * 2 * math.pi;
    canvas.drawRect(rect, Paint()..shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF132B58), Color(0xFF244DB4)],
    ).createShader(rect));

    void glow(Alignment center, Color color, double radius) {
      canvas.drawRect(rect, Paint()..shader = RadialGradient(
        center: center,
        radius: radius,
        colors: [color, color.withValues(alpha: 0)],
        stops: const [0.0, 1.0],
      ).createShader(rect));
    }

    glow(
      Alignment(-0.45 + 0.65 * math.sin(angle),
          -0.65 + 0.55 * math.cos(angle)),
      const Color(0xB32865E6), 1.35,
    );
    glow(
      Alignment(0.65 - 0.55 * math.sin(angle),
          0.65 - 0.65 * math.cos(angle)),
      const Color(0x881384BC), 1.25,
    );
  }

  @override
  bool shouldRepaint(covariant _LoginAuroraPainter oldDelegate) =>
      oldDelegate.phase != phase;
}
