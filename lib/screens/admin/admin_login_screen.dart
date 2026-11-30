import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../acadease_logo.dart';
import '../../services/api_service.dart';

class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() =>
      _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _formKey = GlobalKey<FormState>();

  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  final FirebaseAuth _auth = FirebaseAuth.instance;

  bool obscurePassword = true;
  bool isLoading = false;
  String? loginError;

  void showLoginError(String message) {
    if (!mounted) return;
    setState(() => loginError = message);
  }

  void clearLoginError() {
    if (loginError != null) {
      setState(() => loginError = null);
    }
  }

  // ADMIN COLORS
  final Color green = const Color(0xFF07966F);
  final Color brightGreen = const Color(0xFF18B98B);
  final Color darkBackground = const Color(0xFF071712);
  final Color inputBackground = const Color(0xFF11231D);
  final Color muted = const Color(0xFF9BAEAD);

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  // ================= MESSAGE =================

  void showMessage(String message, {bool success = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: success
            ? green
            : const Color(0xFFB42318),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ================= ADMIN LOGIN =================

  Future<void> signIn() async {
    if (isLoading) return;

    clearLoginError();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final email = emailController.text.trim();
      final password = passwordController.text;

      // STEP 1: FIREBASE LOGIN

      final credential =
      await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = credential.user;

      if (user == null) {
        await _auth.signOut();
        showLoginError('Authentication failed.');
        return;
      }

      // STEP 2: REFRESH TOKEN

      final tokenResult = await user.getIdTokenResult(true);

      // STEP 3: VERIFY ADMIN CLAIM

      final isAdmin =
          tokenResult.claims?['admin'] == true;

      if (!isAdmin) {
        await _auth.signOut();

        showLoginError(
          'Access denied. Administrator account required.',
        );

        return;
      }

      // STEP 4: RECORD ADMIN LOGIN ACTIVITY

      try {
        await ApiService.recordAdminLogin();
      } catch (error) {
        await _auth.signOut();

        debugPrint('Admin activity logging failed: $error');

        showLoginError(
          'Unable to record login activity. Please try again.',
        );

        return;
      }


      // STEP 5: GO TO PROTECTED ADMIN DASHBOARD

      if (!mounted) return;

      Navigator.pushNamedAndRemoveUntil(
        context,
        '/admin/dashboard',
            (route) => false,
      );

    } on FirebaseAuthException catch (e) {
      String message;

      switch (e.code) {
        case 'invalid-email':
          message = 'Please enter a valid email address.';
          break;

        case 'user-disabled':
          message = 'This account has been disabled.';
          break;

        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          message = 'Invalid password or email.';
          break;

        case 'too-many-requests':
          message = 'Too many attempts. Try again later.';
          break;

        case 'network-request-failed':
          message = 'Please check your internet connection.';
          break;

        default:
          message = 'Unable to sign in. Please try again.';
      }

      await _auth.signOut();
      showLoginError(message);

    } catch (e) {
      await _auth.signOut();

      debugPrint('Admin login error: $e');

      showLoginError(
        'Something went wrong. Please try again.',
      );

    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // ================= FORGOT PASSWORD =================

  Future<void> forgotPassword() async {
    String email = emailController.text.trim();
    final resetFormKey = GlobalKey<FormState>();

    final resetEmail = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: inputBackground,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Reset Password',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: SizedBox(
            width: 380,
            child: Form(
              key: resetFormKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Enter your registered administrator email '
                        'to receive a password reset link.',
                    style: TextStyle(
                      color: muted,
                      fontSize: 14,
                    ),
                  ),

                  const SizedBox(height: 20),

                  TextFormField(
                    initialValue: email,
                    onChanged: (value) => email = value.trim(),
                    keyboardType: TextInputType.emailAddress,
                    style: const TextStyle(
                      color: Colors.white,
                    ),
                    cursorColor: brightGreen,
                    decoration: InputDecoration(
                      labelText: 'Email address',
                      labelStyle: TextStyle(color: muted),
                      prefixIcon: Icon(
                        Icons.email_outlined,
                        color: brightGreen,
                      ),
                      filled: true,
                      fillColor: darkBackground,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: BorderSide(
                          color: brightGreen,
                        ),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter your email address.';
                      }

                      if (!RegExp(
                        r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                      ).hasMatch(value.trim())) {
                        return 'Please enter a valid email address.';
                      }

                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                'Cancel',
                style: TextStyle(color: muted),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: green,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                if (resetFormKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, email);
                }
              },
              child: const Text('Send reset link'),
            ),
          ],
        );
      },
    );

    if (resetEmail == null || !mounted || isLoading) return;

    setState(() {
      isLoading = true;
    });

    const successMessage =
        'If this email is registered, '
        'a password reset link will be sent.';

    try {
      await _auth.sendPasswordResetEmail(
        email: resetEmail,
      );

      showMessage(successMessage, success: true);

    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found') {
        showMessage(successMessage, success: true);
      } else if (e.code == 'too-many-requests') {
        showMessage(
          'Too many requests. Please try again later.',
        );
      } else if (e.code == 'network-request-failed') {
        showMessage(
          'Please check your internet connection.',
        );
      } else {
        showMessage(
          'Unable to process password reset request.',
        );
      }
    } catch (e) {
      showMessage(
        'Something went wrong. Please try again.',
      );
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // ================= INPUT FIELD =================

  Widget buildInputField({
    required String label,
    required TextEditingController controller,
    bool isPassword = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: muted,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),

        const SizedBox(height: 7),

        TextFormField(
          controller: controller,
          onChanged: (_) => clearLoginError(),
          obscureText: isPassword && obscurePassword,
          keyboardType: isPassword
              ? TextInputType.visiblePassword
              : TextInputType.emailAddress,
          enabled: !isLoading,
          onFieldSubmitted:
          isPassword ? (_) => signIn() : null,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
          ),
          cursorColor: brightGreen,
          decoration: InputDecoration(
            errorText: isPassword ? loginError : null,
            errorMaxLines: 3,
            filled: true,
            fillColor: inputBackground,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 15,
              vertical: 17,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: const BorderSide(
                color: Color(0xFF34514A),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: BorderSide(
                color: brightGreen,
                width: 1.5,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: const BorderSide(
                color: Colors.redAccent,
              ),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: const BorderSide(
                color: Colors.redAccent,
              ),
            ),
            errorStyle: const TextStyle(
              color: Colors.redAccent,
              fontSize: 12,
            ),
            suffixIcon: isPassword
                ? TextButton(
              onPressed: () {
                setState(() {
                  obscurePassword = !obscurePassword;
                });
              },
              child: Text(
                obscurePassword ? 'Show' : 'Hide',
                style: TextStyle(
                  color: brightGreen,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            )
                : null,
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Please enter your ${label.toLowerCase()}';
            }

            if (!isPassword &&
                !RegExp(
                  r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                ).hasMatch(value.trim())) {
              return 'Please enter a valid email address';
            }

            return null;
          },
        ),
      ],
    );
  }

  // ================= LEFT BRANDING PANEL =================

  Widget buildBrandingPanel() {
    return Expanded(
      flex: 11,
      child: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.8, -0.9),
            radius: 1.8,
            colors: [
              Color(0xFF12B88C),
              Color(0xFF00694E),
              Color(0xFF003C2D),
              Color(0xFF002C22),
            ],
            stops: [0.0, 0.28, 0.65, 1.0],
          ),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 60,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 650,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius:
                          BorderRadius.circular(12),
                        ),
                        child: const AcadeaseLogo(size: 40),
                      ),

                      const SizedBox(width: 12),

                      const Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ACADEASE',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 29,
                              fontWeight: FontWeight.bold,
                              letterSpacing: -0.5,
                            ),
                          ),
                          Text(
                            'Registrar admin portal',
                            style: TextStyle(
                              color: Color(0xFFD0F1E6),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  const SizedBox(height: 45),

                  const Text(
                    'Your academic\nservices, made easy.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 42,
                      fontWeight: FontWeight.bold,
                      height: 1.13,
                      letterSpacing: -1,
                    ),
                  ),

                  const SizedBox(height: 30),

                  buildFeature(
                    'Set office hours, closures and slot capacity',
                  ),

                  const SizedBox(height: 12),

                  buildFeature(
                    'Confirm, reschedule and track student appointments',
                  ),

                  const SizedBox(height: 12),

                  buildFeature(
                    'Every change are recorded ',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ================= FEATURE BULLET =================

  Widget buildFeature(String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 5),
          child: Icon(
            Icons.circle,
            color: Color(0xFFB5F3D5),
            size: 7,
          ),
        ),

        const SizedBox(width: 12),

        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: Color(0xFFE0F7EA),
              fontSize: 15,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }

  // ================= RIGHT LOGIN PANEL =================

  Widget buildLoginPanel() {
    return Expanded(
      flex: 10,
      child: Container(
        color: darkBackground,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: 45,
              vertical: 35,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 405,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Sign in',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 10),

                    Text(
                      'Use your registrar administrator account.',
                      style: TextStyle(
                        color: muted,
                        fontSize: 15,
                      ),
                    ),

                    const SizedBox(height: 28),

                    buildInputField(
                      label: 'Email',
                      controller: emailController,
                    ),

                    const SizedBox(height: 15),

                    buildInputField(
                      label: 'Password',
                      controller: passwordController,
                      isPassword: true,
                    ),

                    const SizedBox(height: 10),

                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: isLoading ? null : forgotPassword,
                        child: Text(
                          'Forgot password?',
                          style: TextStyle(
                            color: brightGreen,
                            fontSize: 13,
                            decoration: TextDecoration.underline,
                            decorationColor: brightGreen,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 27),

                    SizedBox(
                      width: double.infinity,
                      height: 45,
                      child: ElevatedButton(
                        onPressed: isLoading ? null : signIn,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: green,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                            BorderRadius.circular(9),
                          ),
                        ),
                        child: isLoading
                            ? const SizedBox(
                          width: 20,
                          height: 20,
                          child:
                          CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                            : const Text(
                          'Sign in',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ================= MAIN BUILD =================

  @override
  Widget build(BuildContext context) {
    final screenWidth =
        MediaQuery.of(context).size.width;

    if (screenWidth < 800) {
      return Scaffold(
        backgroundColor: darkBackground,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(30),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.desktop_windows_outlined,
                  color: brightGreen,
                  size: 60,
                ),

                const SizedBox(height: 20),

                const Text(
                  'Admin Portal is only available on desktop.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 10),

                Text(
                  'Please use a desktop browser to access '
                      'the Acadease Admin Portal.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: muted,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: darkBackground,
      body: Row(
        children: [
          buildBrandingPanel(),
          buildLoginPanel(),
        ],
      ),
    );
  }
}
