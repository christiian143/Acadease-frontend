import 'dart:convert';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../services/api_service.dart';
import '../theme/app_theme.dart';

import 'acadease_logo.dart';

class CreateAccountScreen extends StatefulWidget {
  const CreateAccountScreen({super.key});

  @override
  State<CreateAccountScreen> createState() =>
      _CreateAccountScreenState();
}

class _CreateAccountScreenState extends State<CreateAccountScreen> {
  // ================= CONTROLLERS =================

  final firstNameController = TextEditingController();
  final middleNameController = TextEditingController();
  final lastNameController = TextEditingController();
  final studentIdController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  // ================= ERROR MESSAGES =================

  String? firstNameError;
  String? lastNameError;
  String? studentIdError;
  String? emailError;
  String? programError;
  String? yearError;
  String? passwordError;
  String? confirmPasswordError;
  String? registrationError;

  String? selectedProgram;
  String? selectedYear;

  bool showPassword = false;
  bool showConfirmPassword = false;
  bool isLoading = false;

  // ================= COLORS =================

  final Color navy = const Color(0xFF192B4A);
  final Color blue = const Color(0xFF2857D9);
  final Color background = const Color(0xFFF7F9FC);
  final Color borderColor = const Color(0xFFCBD7EA);

  // ================= PASSWORD REQUIREMENTS =================

  bool get hasMinimumLength =>
      passwordController.text.length >= 8;

  bool get hasUppercase =>
      RegExp(r'[A-Z]').hasMatch(passwordController.text);

  bool get hasLowercase =>
      RegExp(r'[a-z]').hasMatch(passwordController.text);

  bool get hasNumber =>
      RegExp(r'[0-9]').hasMatch(passwordController.text);

  bool get hasSpecialCharacter =>
      RegExp(r'[!@#$%^&*(),.?":{}|<>_\-+=;~`/\\\[\]]')
          .hasMatch(passwordController.text);

  bool get isPasswordStrong =>
      hasMinimumLength &&
          hasUppercase &&
          hasLowercase &&
          hasNumber &&
          hasSpecialCharacter;

  // ================= DROPDOWN OPTIONS =================

  final List<String> programs = [
    'BS Information Technology',
    'BS Entrepreneurship',
    'BS Computer Engineering',
    'BS Business Administration Major in Human Resources',
    'Bachelor of Early Childhood Education',
    'Bachelor of Technology and Livelihood Education Major in Information and Communication Technology',
    'BS Secondary Education in Science',
    'Bachelor of Elementary Education Major in General Education',
  ];

  final List<String> years = [
    '1st Year',
    '2nd Year',
    '3rd Year',
    '4th Year',
  ];

  @override
  void dispose() {
    firstNameController.dispose();
    middleNameController.dispose();
    lastNameController.dispose();
    studentIdController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  // ================= ERROR LABEL =================

  Widget errorLabel(String message) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, left: 3),
      child: Text(
        message,
        style: const TextStyle(
          color: Colors.red,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  // ================= PASSWORD REQUIREMENT ITEM =================

  Widget buildPasswordRequirement({
    required String label,
    required bool isMet,
    required bool isDesktop,
  }) {
    final color = isMet
        ? const Color(0xFF16803C)
        : const Color(0xFF687A99);

    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            isMet
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            color: color,
            size: isDesktop ? 15 : 17,
          ),

          const SizedBox(width: 8),

          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: isDesktop ? 11.5 : 12.5,
                fontWeight: isMet
                    ? FontWeight.w600
                    : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ================= PASSWORD REQUIREMENTS CHECKLIST =================

  Widget buildPasswordRequirements(bool isDesktop) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isPasswordStrong
            ? const Color(0xFFF0FAF3)
            : const Color(0xFFF3F6FC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isPasswordStrong
              ? const Color(0xFFB7DFC3)
              : borderColor,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Password requirements',
            style: TextStyle(
              color: navy,
              fontSize: isDesktop ? 12 : 13,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 12),

          buildPasswordRequirement(
            label: 'At least 8 characters',
            isMet: hasMinimumLength,
            isDesktop: isDesktop,
          ),

          buildPasswordRequirement(
            label: 'At least one uppercase letter',
            isMet: hasUppercase,
            isDesktop: isDesktop,
          ),

          buildPasswordRequirement(
            label: 'At least one lowercase letter',
            isMet: hasLowercase,
            isDesktop: isDesktop,
          ),

          buildPasswordRequirement(
            label: 'At least one number',
            isMet: hasNumber,
            isDesktop: isDesktop,
          ),

          buildPasswordRequirement(
            label: 'At least one special character',
            isMet: hasSpecialCharacter,
            isDesktop: isDesktop,
          ),

          if (isPasswordStrong) ...[
            const SizedBox(height: 4),

            const Divider(
              color: Color(0xFFB7DFC3),
              height: 12,
            ),

            const SizedBox(height: 4),

            Row(
              children: [
                const Icon(
                  Icons.verified_user_outlined,
                  color: Color(0xFF16803C),
                  size: 17,
                ),

                const SizedBox(width: 8),

                Expanded(
                  child: Text(
                    'All password requirements met',
                    style: TextStyle(
                      color: const Color(0xFF16803C),
                      fontSize: isDesktop ? 11.5 : 12.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ================= INPUT DESIGN =================

  InputDecoration inputDecoration(
      String hint,
      bool isDesktop,
      ) {
    final radius = BorderRadius.circular(
      isDesktop ? 12 : 20,
    );

    return InputDecoration(
      hintText: hint,

      // FIXED READABLE HINT COLOR
      hintStyle: TextStyle(
        color: const Color(0xFF687A99),
        fontSize: isDesktop ? 13 : 15,
      ),

      filled: true,
      fillColor: Colors.white,

      prefixIconColor: navy,
      suffixIconColor: navy,

      contentPadding: EdgeInsets.symmetric(
        horizontal: isDesktop ? 15 : 20,
        vertical: isDesktop ? 16 : 20,
      ),

      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(
          color: borderColor,
          width: 1.5,
        ),
      ),

      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(
          color: blue,
          width: 1.5,
        ),
      ),

      errorBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(
          color: Colors.red,
        ),
      ),

      focusedErrorBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(
          color: Colors.red,
        ),
      ),
    );
  }

  // ================= LABEL =================

  Widget buildLabel(
      String label,
      bool isDesktop,
      ) {
    return Text(
      label,
      style: TextStyle(
        fontSize: isDesktop ? 13 : 16,
        fontWeight: FontWeight.bold,
        color: navy,
      ),
    );
  }

  // ================= REUSABLE FIELD =================

  Widget buildField({
    required String label,
    required Widget child,
    required bool isDesktop,
    String? error,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        buildLabel(label, isDesktop),

        SizedBox(height: isDesktop ? 8 : 12),

        child,

        if (error != null) errorLabel(error),
      ],
    );
  }

  // ================= TEXT FIELD =================

  Widget buildTextInput({
    required String label,
    required String hint,
    required TextEditingController controller,
    required bool isDesktop,
    String? error,
    VoidCallback? clearError,
    TextCapitalization capitalization =
        TextCapitalization.none,
    TextInputType? keyboardType,
  }) {
    return buildField(
      label: label,
      isDesktop: isDesktop,
      error: error,
      child: TextField(
        controller: controller,
        enabled: !isLoading,
        textCapitalization: capitalization,
        keyboardType: keyboardType,

        // FIXED TEXT COLOR
        cursorColor: blue,
        style: TextStyle(
          color: navy,
          fontSize: isDesktop ? 13 : 15,
        ),

        onChanged: (_) {
          if (error != null && clearError != null) {
            clearError();
          }
        },

        decoration: inputDecoration(
          hint,
          isDesktop,
        ),
      ),
    );
  }

  // ================= DROPDOWN =================

  Widget buildDropdown({
    required String hint,
    required String? value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    required bool isDesktop,
  }) {
    return DropdownButtonFormField<String>(
      key: ValueKey(hint),
      initialValue: value,
      isExpanded: true,

      dropdownColor: Colors.white,
      borderRadius: BorderRadius.circular(12),

      hint: Text(
        hint,
        style: TextStyle(
          color: const Color(0xFF687A99),
          fontSize: isDesktop ? 13 : 15,
        ),
      ),

      decoration: inputDecoration(
        hint,
        isDesktop,
      ),

      icon: Icon(
        Icons.keyboard_arrow_down,
        color: navy,
        size: 20,
      ),

      style: TextStyle(
        color: navy,
        fontSize: isDesktop ? 13 : 15,
      ),

      items: items.map((item) {
        return DropdownMenuItem<String>(
          value: item,
          child: Text(
            item,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: navy,
              fontSize: isDesktop ? 13 : 15,
            ),
          ),
        );
      }).toList(),

      onChanged: isLoading ? null : onChanged,
    );
  }

  // ================= VALIDATION =================

  bool validateFields() {
    final email = emailController.text.trim();
    final studentId = studentIdController.text.trim();

    final emailPattern = RegExp(
      r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
    );

    final studentIdPattern = RegExp(
      r'^\d{2}-\d{5}$',
    );

    setState(() {
      registrationError = null;

      // FIRST NAME - REQUIRED

      firstNameError =
      firstNameController.text.trim().isEmpty
          ? 'Please fill in first name'
          : null;

      // MIDDLE NAME - OPTIONAL
      // No validation required.

      // SURNAME - REQUIRED

      lastNameError =
      lastNameController.text.trim().isEmpty
          ? 'Please fill in surname'
          : null;

      // STUDENT ID

      if (studentId.isEmpty) {
        studentIdError = 'Please fill in student ID';
      } else if (!studentIdPattern.hasMatch(studentId)) {
        studentIdError =
        'Student ID must follow 00-00000 format';
      } else {
        studentIdError = null;
      }

      // EMAIL

      if (email.isEmpty) {
        emailError = 'Please fill in email';
      } else if (!emailPattern.hasMatch(email)) {
        emailError =
        'Please enter a valid email address';
      } else {
        emailError = null;
      }

      // COURSE

      programError = selectedProgram == null
          ? 'Please select course'
          : null;

      // YEAR LEVEL

      yearError = selectedYear == null
          ? 'Please select year level'
          : null;

      // STRONG PASSWORD VALIDATION

      if (passwordController.text.isEmpty) {
        passwordError = 'Please fill in password';
      } else if (!isPasswordStrong) {
        passwordError =
        'Please meet all password requirements';
      } else {
        passwordError = null;
      }

      // CONFIRM PASSWORD

      if (confirmPasswordController.text.isEmpty) {
        confirmPasswordError =
        'Please confirm password';
      } else if (confirmPasswordController.text !=
          passwordController.text) {
        confirmPasswordError =
        'Passwords do not match';
      } else {
        confirmPasswordError = null;
      }
    });

    return firstNameError == null &&
        lastNameError == null &&
        studentIdError == null &&
        emailError == null &&
        programError == null &&
        yearError == null &&
        passwordError == null &&
        confirmPasswordError == null;
  }

  // ================= CREATE ACCOUNT API =================

  Future<void> createAccount() async {
    if (isLoading) return;

    if (!validateFields()) return;

    setState(() {
      isLoading = true;
      registrationError = null;
    });

    try {
      final response = await http.post(
        Uri.parse(
          '${ApiService.baseUrl}/auth/register',
        ),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'student_id':
          studentIdController.text.trim(),

          'first_name':
          firstNameController.text.trim(),

          'middle_name':
          middleNameController.text.trim(),

          'last_name':
          lastNameController.text.trim(),

          'student_course': selectedProgram,

          'student_year': selectedYear,

          'email':
          emailController.text.trim().toLowerCase(),

          'password': passwordController.text,
        }),
      ).timeout(
        const Duration(seconds: 30),
      );

      if (!mounted) return;

      Map<String, dynamic> data = {};

      try {
        final decoded = jsonDecode(response.body);

        if (decoded is Map<String, dynamic>) {
          data = decoded;
        }
      } catch (_) {
        // Unexpected server response.
      }

      if (response.statusCode == 201) {
        await showSuccessDialog();
        return;
      }

      String message =
          'Registration failed. Please try again.';

      final detail = data['detail'];

      if (detail is String) {
        message = detail;
      } else if (detail is List) {
        message =
        'Please check your registration information.';
      }

      setState(() {
        registrationError = message;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        registrationError =
        'Cannot connect to the server. '
            'Please check your connection and try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // ================= SUCCESS DIALOG =================

  Future<void> showSuccessDialog() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        // ALWAYS USE LIGHT MODE FOR THIS DIALOG
        return Theme(
          data: AppTheme.lightTheme,
          child: AlertDialog(
            backgroundColor: Colors.white,

            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),

            title: Row(
              children: [
                const Icon(
                  Icons.mark_email_read_outlined,
                  color: Color(0xFF2857D9),
                  size: 27,
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: Text(
                    'Account Created!',
                    style: TextStyle(
                      color: navy,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            content: Text(
              'Your account has been created '
                  'successfully!\n\n'
                  'A verification email has been requested '
                  'for your registered email address.\n\n'
                  'Please open your inbox, click the '
                  'verification link, and return to '
                  'Acadease to log in.\n\n'
                  'Check your spam folder if needed.',
              style: TextStyle(
                color: navy,
                fontSize: 14,
                height: 1.6,
              ),
            ),

            actions: [
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: blue,
                  foregroundColor: Colors.white,
                ),
                child: const Text(
                  'Back to Login',
                  style: TextStyle(
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (!mounted) return;

    // Allow the registration route to close.
    setState(() {
      isLoading = false;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.pop(context);
      }
    });
  }

  // ================= REGISTRATION FORM =================

  Widget buildRegistrationForm(bool isDesktop) {
    final fields = <Widget>[
      // FIRST NAME

      buildTextInput(
        label: 'First Name',
        hint: 'Enter first name',
        controller: firstNameController,
        isDesktop: isDesktop,
        error: firstNameError,
        capitalization: TextCapitalization.words,
        clearError: () {
          setState(() => firstNameError = null);
        },
      ),

      // MIDDLE NAME (OPTIONAL)

      buildTextInput(
        label: 'Middle Name (Optional)',
        hint: 'Enter middle name or initial',
        controller: middleNameController,
        isDesktop: isDesktop,
        capitalization: TextCapitalization.words,
      ),

      // SURNAME

      buildTextInput(
        label: 'Surname',
        hint: 'Enter surname',
        controller: lastNameController,
        isDesktop: isDesktop,
        error: lastNameError,
        capitalization: TextCapitalization.words,
        clearError: () {
          setState(() => lastNameError = null);
        },
      ),

      // STUDENT ID

      buildTextInput(
        label: 'Student ID',
        hint: '00-00000',
        controller: studentIdController,
        isDesktop: isDesktop,
        error: studentIdError,
        clearError: () {
          setState(() => studentIdError = null);
        },
      ),

      // EMAIL ADDRESS

      buildField(
        label: 'Email Address',
        isDesktop: isDesktop,
        error: emailError,
        child: TextField(
          controller: emailController,
          enabled: !isLoading,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [
            AutofillHints.email,
          ],
          autocorrect: false,
          textCapitalization: TextCapitalization.none,

          // FIXED EMAIL TEXT COLOR
          cursorColor: blue,
          style: TextStyle(
            color: navy,
            fontSize: isDesktop ? 13 : 15,
          ),

          onChanged: (_) {
            if (emailError != null) {
              setState(() => emailError = null);
            }
          },

          decoration: inputDecoration(
            'Enter your email address',
            isDesktop,
          ).copyWith(
            prefixIcon: Icon(
              Icons.email_outlined,
              color: navy,
              size: 20,
            ),
          ),
        ),
      ),

      // COURSE

      buildField(
        label: 'Course / program',
        isDesktop: isDesktop,
        error: programError,
        child: buildDropdown(
          hint: 'Select program',
          value: selectedProgram,
          items: programs,
          isDesktop: isDesktop,
          onChanged: (value) {
            setState(() {
              selectedProgram = value;
              programError = null;
            });
          },
        ),
      ),

      // YEAR LEVEL

      buildField(
        label: 'Year level',
        isDesktop: isDesktop,
        error: yearError,
        child: buildDropdown(
          hint: 'Select year',
          value: selectedYear,
          items: years,
          isDesktop: isDesktop,
          onChanged: (value) {
            setState(() {
              selectedYear = value;
              yearError = null;
            });
          },
        ),
      ),

      // PASSWORD WITH LIVE REQUIREMENTS

      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          buildField(
            label: 'Password',
            isDesktop: isDesktop,
            error: passwordError,
            child: TextField(
              controller: passwordController,
              enabled: !isLoading,
              obscureText: !showPassword,
              enableSuggestions: false,
              autocorrect: false,
              textCapitalization: TextCapitalization.none,

              autofillHints: const [
                AutofillHints.newPassword,
              ],

              // FIXED PASSWORD TEXT COLOR
              cursorColor: blue,
              style: TextStyle(
                color: navy,
                fontSize: isDesktop ? 13 : 15,
              ),

              // UPDATE REQUIREMENTS WHILE TYPING

              onChanged: (_) {
                setState(() {
                  passwordError = null;

                  if (confirmPasswordController
                      .text.isNotEmpty) {
                    confirmPasswordError =
                    confirmPasswordController.text ==
                        passwordController.text
                        ? null
                        : 'Passwords do not match';
                  }
                });
              },

              decoration: inputDecoration(
                'Create a strong password',
                isDesktop,
              ).copyWith(
                suffixIcon: IconButton(
                  icon: Icon(
                    showPassword
                        ? Icons.visibility_off
                        : Icons.visibility,
                    color: navy,
                    size: 20,
                  ),

                  onPressed: () {
                    setState(() {
                      showPassword = !showPassword;
                    });
                  },
                ),
              ),
            ),
          ),

          // LIVE PASSWORD CHECKLIST

          buildPasswordRequirements(isDesktop),
        ],
      ),

      // CONFIRM PASSWORD

      buildField(
        label: 'Confirm password',
        isDesktop: isDesktop,
        error: confirmPasswordError,
        child: TextField(
          controller: confirmPasswordController,
          enabled: !isLoading,
          obscureText: !showConfirmPassword,
          enableSuggestions: false,
          autocorrect: false,
          textCapitalization: TextCapitalization.none,

          // FIXED CONFIRM PASSWORD TEXT COLOR
          cursorColor: blue,
          style: TextStyle(
            color: navy,
            fontSize: isDesktop ? 13 : 15,
          ),

          // CHECK IF BOTH PASSWORDS MATCH

          onChanged: (value) {
            setState(() {
              if (value.isEmpty) {
                confirmPasswordError = null;
              } else if (
              value != passwordController.text) {
                confirmPasswordError =
                'Passwords do not match';
              } else {
                confirmPasswordError = null;
              }
            });
          },

          decoration: inputDecoration(
            'Re-enter password',
            isDesktop,
          ).copyWith(
            suffixIcon: IconButton(
              icon: Icon(
                showConfirmPassword
                    ? Icons.visibility_off
                    : Icons.visibility,
                color: navy,
                size: 20,
              ),

              onPressed: () {
                setState(() {
                  showConfirmPassword =
                  !showConfirmPassword;
                });
              },
            ),
          ),
        ),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // HEADER

        Row(
          children: [
            IconButton(
              onPressed: isLoading
                  ? null
                  : () => Navigator.pop(context),

              icon: Icon(
                Icons.arrow_back,
                color: navy,
                size: isDesktop ? 20 : 26,
              ),
            ),

            const SizedBox(width: 8),

            Expanded(
              child: Text(
                'Create student account',
                style: TextStyle(
                  fontSize: isDesktop ? 25 : 28,
                  fontWeight: FontWeight.bold,
                  color: navy,
                ),
              ),
            ),
          ],
        ),

        SizedBox(height: isDesktop ? 8 : 12),

        Padding(
          padding: EdgeInsets.only(
            left: isDesktop ? 48 : 0,
          ),

          child: Text(
            'Fill in your information to get started.',
            style: TextStyle(
              fontSize: isDesktop ? 13 : 15,
              color: const Color(0xFF687A99),
            ),
          ),
        ),

        SizedBox(height: isDesktop ? 28 : 32),

        // ================= RESPONSIVE FIELDS =================

        if (isDesktop)
          LayoutBuilder(
            builder: (context, constraints) {
              final useTwoColumns =
                  constraints.maxWidth >= 540;

              if (!useTwoColumns) {
                return Column(
                  children: [
                    for (
                    int i = 0;
                    i < fields.length;
                    i++
                    ) ...[
                      fields[i],

                      if (i != fields.length - 1)
                        const SizedBox(height: 20),
                    ],
                  ],
                );
              }

              return Column(
                children: [
                  // FIRST NAME AND MIDDLE NAME

                  Row(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: fields[0],
                      ),

                      const SizedBox(width: 16),

                      Expanded(
                        child: fields[1],
                      ),
                    ],
                  ),

                  const SizedBox(height: 22),

                  // SURNAME AND STUDENT ID

                  Row(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: fields[2],
                      ),

                      const SizedBox(width: 16),

                      Expanded(
                        child: fields[3],
                      ),
                    ],
                  ),

                  const SizedBox(height: 22),

                  // EMAIL AND COURSE

                  Row(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: fields[4],
                      ),

                      const SizedBox(width: 16),

                      Expanded(
                        child: fields[5],
                      ),
                    ],
                  ),

                  const SizedBox(height: 22),

                  // YEAR LEVEL, CONFIRM PASSWORD
                  // AND PASSWORD REQUIREMENTS

                  Row(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      // LEFT COLUMN

                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            // YEAR LEVEL

                            fields[6],

                            const SizedBox(height: 22),

                            // CONFIRM PASSWORD

                            fields[8],
                          ],
                        ),
                      ),

                      const SizedBox(width: 16),

                      // RIGHT COLUMN

                      Expanded(
                        child: fields[7],
                      ),
                    ],
                  ),
                ],
              );
            },
          )
        else
          Column(
            children: [
              for (
              int i = 0;
              i < fields.length;
              i++
              ) ...[
                fields[i],

                if (i != fields.length - 1)
                  const SizedBox(height: 24),
              ],
            ],
          ),

        // ================= REGISTRATION ERROR =================

        if (registrationError != null) ...[
          const SizedBox(height: 24),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),

            decoration: BoxDecoration(
              color: const Color(0xFFFFF1F1),
              borderRadius: BorderRadius.circular(12),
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
                  size: 20,
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: Text(
                    registrationError!,
                    style: const TextStyle(
                      color: Colors.red,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        SizedBox(height: isDesktop ? 30 : 40),

        // ================= CREATE ACCOUNT BUTTON =================

        SizedBox(
          width: double.infinity,
          height: isDesktop ? 50 : 64,

          child: ElevatedButton(
            onPressed: isLoading
                ? null
                : createAccount,

            style: ElevatedButton.styleFrom(
              backgroundColor: blue,
              foregroundColor: Colors.white,

              disabledBackgroundColor:
              const Color(0xFF809BE5),

              disabledForegroundColor: Colors.white,

              elevation: 0,

              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  isDesktop ? 12 : 20,
                ),
              ),
            ),

            child: isLoading
                ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Colors.white,
              ),
            )
                : Text(
              'Create Account',
              style: TextStyle(
                color: Colors.white,
                fontSize: isDesktop ? 16 : 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ================= BRANDING PANEL =================

  Widget buildBrandingPanel() {
    return _RegistrationAuroraGlow(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(45),

          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 380,
            ),

            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Container(
                  width: 100,
                  height: 100,
                  padding: const EdgeInsets.all(12),

                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius:
                    BorderRadius.circular(18),
                  ),

                  child: const AcadeaseLogo(
                    size: 76,
                  ),
                ),

                const SizedBox(height: 22),

                const Text(
                  'ACADEASE',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),

                const SizedBox(height: 22),

                const Text(
                  'Create your student account',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 29,
                    fontWeight: FontWeight.bold,
                    height: 1.2,
                  ),
                ),

                const SizedBox(height: 16),

                const Text(
                  'Access registrar services, '
                      'manage your requests, '
                      'and stay informed about '
                      'academic announcements.',
                  style: TextStyle(
                    color: Color(0xFFE1E9F8),
                    fontSize: 15,
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ================= RESPONSIVE LAYOUT =================

  @override
  Widget build(BuildContext context) {
    final screenWidth =
        MediaQuery.of(context).size.width;

    final isDesktop = screenWidth >= 900;

    // FORCE LIGHT MODE FOR CREATE ACCOUNT.
    // DOES NOT CHANGE THE STUDENT'S SAVED THEME.

    return Theme(
      data: AppTheme.lightTheme,

      child: PopScope(
        canPop: !isLoading,

        child: Scaffold(
          backgroundColor: background,

          body: SafeArea(
            child: isDesktop
                ? Row(
              children: [
                Expanded(
                  flex: 4,
                  child: buildBrandingPanel(),
                ),

                Expanded(
                  flex: 6,

                  child: SingleChildScrollView(
                    padding:
                    const EdgeInsets.symmetric(
                      horizontal: 30,
                      vertical: 35,
                    ),

                    child: Center(
                      child: ConstrainedBox(
                        constraints:
                        const BoxConstraints(
                          maxWidth: 700,
                        ),

                        child:
                        buildRegistrationForm(
                          true,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            )
                : SingleChildScrollView(
              padding:
              const EdgeInsets.symmetric(
                horizontal: 22,
                vertical: 24,
              ),

              child: buildRegistrationForm(false),
            ),
          ),
        ),
      ),
    );
  }
}

// =====================================================
// DESKTOP AURORA ANIMATION
// =====================================================

// Animates the desktop branding background
// independently of the registration form.

class _RegistrationAuroraGlow extends StatefulWidget {
  final Widget child;

  const _RegistrationAuroraGlow({
    required this.child,
  });

  @override
  State<_RegistrationAuroraGlow> createState() =>
      _RegistrationAuroraGlowState();
}

class _RegistrationAuroraGlowState
    extends State<_RegistrationAuroraGlow>
    with SingleTickerProviderStateMixin {

  late final AnimationController _controller =
  AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (MediaQuery.of(context).disableAnimations ||
        !TickerMode.valuesOf(context).enabled) {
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
          child: CustomPaint(
            painter: _RegistrationAuroraPainter(
              _controller,
            ),
          ),
        ),

        widget.child,
      ],
    );
  }
}

// ================= AURORA PAINTER =================

class _RegistrationAuroraPainter extends CustomPainter {
  final Animation<double> phase;

  _RegistrationAuroraPainter(this.phase)
      : super(repaint: phase);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    final angle = phase.value * 2 * math.pi;

    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF132B58),
            Color(0xFF244DB4),
          ],
        ).createShader(rect),
    );

    void glow(
        Alignment center,
        Color color,
        double radius,
        ) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            center: center,
            radius: radius,
            colors: [
              color,
              color.withValues(alpha: 0),
            ],
            stops: const [
              0.0,
              1.0,
            ],
          ).createShader(rect),
      );
    }

    glow(
      Alignment(
        -0.45 + 0.65 * math.sin(angle),
        -0.65 + 0.55 * math.cos(angle),
      ),
      const Color(0xB32865E6),
      1.35,
    );

    glow(
      Alignment(
        0.65 - 0.55 * math.sin(angle),
        0.65 - 0.65 * math.cos(angle),
      ),
      const Color(0x881384BC),
      1.25,
    );
  }

  @override
  bool shouldRepaint(
      covariant _RegistrationAuroraPainter oldDelegate,
      ) =>
      oldDelegate.phase != phase;
}