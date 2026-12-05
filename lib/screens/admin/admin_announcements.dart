import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_linkify/flutter_linkify.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/api_service.dart';
import '../../theme/admin_theme.dart';

// ============================================================
// ANNOUNCEMENT MODEL
// ============================================================

class Announcement {
  final String id;
  String title;
  String description;
  String category;
  final DateTime createdAt;
  DateTime? expirationDate;
  bool isPublished;

  Announcement({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.createdAt,
    required this.isPublished,
    this.expirationDate,
  });

  factory Announcement.fromJson(Map<String, dynamic> json) {
    final rawExpiration = json['expiration_date'];

    DateTime? expirationDate;

    if (rawExpiration != null &&
        rawExpiration.toString().isNotEmpty) {
      expirationDate = DateTime.tryParse(
        rawExpiration.toString(),
      );
    }

    return Announcement(
      id: (json['announcement_id'] ?? json['id'] ?? '')
          .toString(),
      title: (json['title'] ?? '').toString(),
      description: (
          json['content'] ??
              json['description'] ??
              ''
      ).toString(),
      category: (json['category'] ?? 'General').toString(),
      createdAt: DateTime.tryParse(
        (json['created_at'] ?? '').toString(),
      )?.toLocal() ??
          DateTime.now(),
      isPublished: json['is_published'] == true,
      expirationDate: expirationDate,
    );
  }

  bool get isExpired {
    if (expirationDate == null) return false;

    final now = DateTime.now();
    final today = DateTime(
      now.year,
      now.month,
      now.day,
    );

    return expirationDate!.isBefore(today);
  }

  bool get isVisibleToStudents {
    return isPublished && !isExpired;
  }
}

// ============================================================
// ADMIN ANNOUNCEMENTS SCREEN
// ============================================================

class AdminAnnouncements extends StatefulWidget {
  const AdminAnnouncements({super.key});

  @override
  State<AdminAnnouncements> createState() =>
      _AdminAnnouncementsState();
}

class _AdminAnnouncementsState
    extends State<AdminAnnouncements> {
  // COLORS
  AdminTheme get adminTheme => AdminTheme.of(context);
  Color get background => adminTheme.background;
  Color get cardColor => adminTheme.cardColor;
  Color get inputColor => adminTheme.inputBackground;
  Color get borderColor => adminTheme.border;
  Color get green => adminTheme.green;
  Color get brightGreen => adminTheme.brightGreen;
  Color get muted => adminTheme.muted;
  Color get textPrimary => adminTheme.textPrimary;
  Color get danger => adminTheme.danger;
  Color get warning => adminTheme.warning;

  // DATA
  final List<Announcement> announcements = [];

  final TextEditingController searchController =
  TextEditingController();

  String searchQuery = '';
  String selectedFilter = 'All';

  bool isLoading = true;
  bool isSaving = false;
  bool isProcessing = false;
  String? loadError;

  final List<String> categories = [
    'Academic Announcement',
    'Registrar Advisory',
    'Maintenance',
    'Holiday',
    'General',
  ];

  // ============================================================
  // INITIALIZATION
  // ============================================================

  @override
  void initState() {
    super.initState();
    fetchAnnouncements();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  // ============================================================
  // API HELPERS
  // ============================================================

  Future<Map<String, String>> authHeaders() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception(
        'Please log in as an administrator.',
      );
    }

    final token = await user.getIdToken();

    if (token == null || token.isEmpty) {
      throw Exception(
        'Unable to obtain your authentication token.',
      );
    }

    return {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
  }

  String responseError(http.Response response) {
    try {
      final body = jsonDecode(response.body);

      if (body is Map && body['detail'] != null) {
        final detail = body['detail'];

        if (detail is String) {
          return detail;
        }

        return detail.toString();
      }
    } catch (_) {}

    return 'Request failed (${response.statusCode}).';
  }

  String cleanError(Object error) {
    return error
        .toString()
        .replaceFirst('Exception: ', '');
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> openAnnouncementLink(LinkableElement link) async {
    final uri = Uri.tryParse(link.url);
    if (uri == null ||
        !['http', 'https'].contains(uri.scheme.toLowerCase()) ||
        uri.host.isEmpty) {
      showMessage('Only valid HTTP and HTTPS links are supported.');
      return;
    }
    try {
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );
      if (!opened) showMessage('Unable to open this link.');
    } catch (_) {
      showMessage('Unable to open this link.');
    }
  }

  Widget linkedDescription(String content, Color color) {
    return SelectableLinkify(
      text: content,
      options: const LinkifyOptions(humanize: false),
      linkifiers: const [UrlLinkifier()],
      onOpen: openAnnouncementLink,
      style: TextStyle(color: color, fontSize: 13, height: 1.5),
      linkStyle: TextStyle(
        color: adminTheme.isDark
            ? const Color(0xFF90CAF9)
            : const Color(0xFF1565C0),
        decoration: TextDecoration.underline,
      ),
    );
  }

  String? expirationToApi(DateTime? value) {
    if (value == null) return null;

    final year = value.year.toString().padLeft(4, '0');
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  // ============================================================
  // FETCH ANNOUNCEMENTS FROM FASTAPI
  // ============================================================

  Future<void> fetchAnnouncements({
    bool showLoading = true,
  }) async {
    if (!mounted) return;

    if (showLoading) {
      setState(() {
        isLoading = true;
        loadError = null;
      });
    }

    try {
      final headers = await authHeaders();

      final response = await http.get(
        Uri.parse(
          '${ApiService.baseUrl}/announcements/admin',
        ),
        headers: headers,
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception(responseError(response));
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map ||
          decoded['announcements'] is! List) {
        throw Exception(
          'Unexpected announcement response from server.',
        );
      }

      final items = (decoded['announcements'] as List)
          .map(
            (item) => Announcement.fromJson(
          Map<String, dynamic>.from(item as Map),
        ),
      )
          .toList();

      items.sort(
            (a, b) => b.createdAt.compareTo(a.createdAt),
      );

      if (!mounted) return;

      setState(() {
        announcements
          ..clear()
          ..addAll(items);

        isLoading = false;
        loadError = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        loadError = cleanError(error);
      });

      showMessage(cleanError(error));
    }
  }

  // ============================================================
  // CREATE OR EDIT ANNOUNCEMENT
  // ============================================================

  Future<bool> saveAnnouncement({
    Announcement? existing,
    required String title,
    required String description,
    required String category,
    required bool isPublished,
    required DateTime? expirationDate,
  }) async {
    if (isSaving || isProcessing) return false;

    setState(() {
      isSaving = true;
    });

    try {
      final headers = await authHeaders();

      final payload = jsonEncode({
        'title': title.trim(),
        'content': description.trim(),
        'category': category,
        'is_published': isPublished,
        'expiration_date': expirationToApi(
          expirationDate,
        ),
      });

      final http.Response response;

      if (existing == null) {
        response = await http.post(
          Uri.parse(
            '${ApiService.baseUrl}/announcements',
          ),
          headers: headers,
          body: payload,
        ).timeout(const Duration(seconds: 20));
      } else {
        response = await http.patch(
          Uri.parse(
            '${ApiService.baseUrl}/announcements/${existing.id}',
          ),
          headers: headers,
          body: payload,
        ).timeout(const Duration(seconds: 20));
      }

      if (response.statusCode != 200 &&
          response.statusCode != 201) {
        throw Exception(responseError(response));
      }

      await fetchAnnouncements(showLoading: false);

      showMessage(
        existing == null
            ? 'Announcement created successfully.'
            : 'Announcement updated successfully.',
      );

      return true;
    } catch (error) {
      showMessage(cleanError(error));
      return false;
    } finally {
      if (mounted) {
        setState(() {
          isSaving = false;
        });
      }
    }
  }

  // ============================================================
  // PUBLISH OR UNPUBLISH
  // ============================================================

  Future<void> togglePublish(
      Announcement announcement,
      ) async {
    if (isProcessing || isSaving) return;

    setState(() {
      isProcessing = true;
    });

    try {
      final headers = await authHeaders();

      final newStatus = !announcement.isPublished;

      final response = await http.patch(
        Uri.parse(
          '${ApiService.baseUrl}/announcements/'
              '${announcement.id}/publish',
        ),
        headers: headers,
        body: jsonEncode({
          'is_published': newStatus,
        }),
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception(responseError(response));
      }

      await fetchAnnouncements(showLoading: false);

      showMessage(
        newStatus
            ? 'Announcement published successfully.'
            : 'Announcement unpublished successfully.',
      );
    } catch (error) {
      showMessage(cleanError(error));
    } finally {
      if (mounted) {
        setState(() {
          isProcessing = false;
        });
      }
    }
  }

  // ============================================================
  // DELETE ANNOUNCEMENT
  // ============================================================

  Future<void> deleteAnnouncement(
      Announcement announcement,
      ) async {
    if (isProcessing || isSaving) return;

    setState(() {
      isProcessing = true;
    });

    try {
      final headers = await authHeaders();

      final response = await http.delete(
        Uri.parse(
          '${ApiService.baseUrl}/announcements/'
              '${announcement.id}',
        ),
        headers: headers,
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode != 200 &&
          response.statusCode != 204) {
        throw Exception(responseError(response));
      }

      await fetchAnnouncements(showLoading: false);

      showMessage(
        'Announcement deleted successfully.',
      );
    } catch (error) {
      showMessage(cleanError(error));
    } finally {
      if (mounted) {
        setState(() {
          isProcessing = false;
        });
      }
    }
  }

  // ============================================================
  // DATE FORMATTING
  // ============================================================

  String formatDate(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr',
      'May', 'Jun', 'Jul', 'Aug',
      'Sep', 'Oct', 'Nov', 'Dec',
    ];

    return '${months[date.month - 1]} '
        '${date.day}, ${date.year}';
  }

  // ============================================================
  // INPUT DECORATION
  // ============================================================

  InputDecoration inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: muted),
      filled: true,
      fillColor: inputColor,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 14,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(
          color: borderColor,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(
          color: brightGreen,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(
          color: danger,
        ),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(
          color: danger,
        ),
      ),
    );
  }

  // ============================================================
  // STATISTICS
  // ============================================================

  int get totalCount => announcements.length;

  int get publishedCount => announcements
      .where((a) => a.isVisibleToStudents)
      .length;

  int get draftCount => announcements
      .where((a) => !a.isPublished)
      .length;

  int get expiredCount => announcements
      .where((a) => a.isExpired)
      .length;

  // ============================================================
  // FILTER ANNOUNCEMENTS
  // ============================================================

  List<Announcement> get filteredAnnouncements {
    final query = searchQuery.trim().toLowerCase();

    final result = announcements.where((announcement) {
      final matchesSearch =
          announcement.title.toLowerCase().contains(query) ||
              announcement.description.toLowerCase().contains(query) ||
              announcement.category.toLowerCase().contains(query);

      bool matchesFilter;

      switch (selectedFilter) {
        case 'Published':
          matchesFilter = announcement.isVisibleToStudents;
          break;

        case 'Drafts':
          matchesFilter = !announcement.isPublished;
          break;

        case 'Expired':
          matchesFilter = announcement.isExpired;
          break;

        default:
          matchesFilter = true;
      }

      return matchesSearch && matchesFilter;
    }).toList();

    result.sort(
          (a, b) => b.createdAt.compareTo(a.createdAt),
    );

    return result;
  }

  // ============================================================
  // CREATE / EDIT DIALOG
  // ============================================================

  Future<void> openAnnouncementDialog({
    Announcement? existing,
  }) async {
    if (isSaving || isProcessing) return;

    final titleController = TextEditingController(
      text: existing?.title ?? '',
    );

    final descriptionController = TextEditingController(
      text: existing?.description ?? '',
    );

    final formKey = GlobalKey<FormState>();

    String category = existing?.category ?? categories.first;

    if (!categories.contains(category)) {
      category = categories.first;
    }

    bool hasExpiration =
        existing?.expirationDate != null;

    DateTime? expirationDate =
        existing?.expirationDate;

    bool publishNow =
        existing?.isPublished ?? true;

    bool dialogSaving = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, updateDialog) {
            Future<void> pickExpirationDate() async {
              final now = DateTime.now();

              final today = DateTime(
                now.year,
                now.month,
                now.day,
              );

              final initialDate =
              expirationDate != null &&
                  !expirationDate!.isBefore(today)
                  ? expirationDate!
                  : today;

              final picked = await showDatePicker(
                context: dialogContext,
                initialDate: initialDate,
                firstDate: today,
                lastDate: DateTime(now.year + 10),
                builder: (context, child) {
                  final theme = Theme.of(context);
                  return Theme(
                    data: theme.copyWith(
                      colorScheme: theme.colorScheme.copyWith(
                        primary: brightGreen,
                        onPrimary: adminTheme.isDark ? background : Colors.white,
                        surface: cardColor,
                        onSurface: textPrimary,
                      ),
                    ),
                    child: child!,
                  );
                },
              );

              if (!dialogContext.mounted) return;

              if (picked != null) {
                updateDialog(() {
                  expirationDate = picked;
                });
              }
            }

            return AlertDialog(
              backgroundColor: cardColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: borderColor,
                ),
              ),
              title: Text(
                existing == null
                    ? 'Create announcement'
                    : 'Edit announcement',
                style: TextStyle(
                  color: textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: SizedBox(
                width: 520,
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Announcement title',
                          style: TextStyle(
                            color: muted,
                          ),
                        ),
                        const SizedBox(height: 7),

                        TextFormField(
                          controller: titleController,
                          enabled: !dialogSaving,
                          maxLength: 150,
                          style: TextStyle(
                            color: textPrimary,
                          ),
                          decoration: inputDecoration(
                            'Enter announcement title',
                          ),
                          validator: (value) {
                            if (value == null ||
                                value.trim().isEmpty) {
                              return 'Please enter a title';
                            }
                            return null;
                          },
                        ),

                        const SizedBox(height: 18),

                        Text(
                          'Category',
                          style: TextStyle(
                            color: muted,
                          ),
                        ),
                        const SizedBox(height: 7),

                        DropdownButtonFormField<String>(
                          key: ValueKey(category),
                          initialValue: category,
                          dropdownColor: cardColor,
                          style: TextStyle(
                            color: textPrimary,
                          ),
                          decoration: inputDecoration(
                            'Select category',
                          ),
                          items: categories.map((item) {
                            return DropdownMenuItem<String>(
                              value: item,
                              child: Text(item),
                            );
                          }).toList(),
                          onChanged: dialogSaving
                              ? null
                              : (value) {
                            if (value != null) {
                              updateDialog(() {
                                category = value;
                              });
                            }
                          },
                        ),

                        const SizedBox(height: 18),

                        Text(
                          'Description',
                          style: TextStyle(
                            color: muted,
                          ),
                        ),
                        const SizedBox(height: 7),

                        TextFormField(
                          controller: descriptionController,
                          enabled: !dialogSaving,
                          maxLength: 2000,
                          maxLines: 5,
                          style: TextStyle(
                            color: textPrimary,
                          ),
                          decoration: inputDecoration(
                            'Write your announcement...',
                          ),
                          validator: (value) {
                            if (value == null ||
                                value.trim().isEmpty) {
                              return 'Please enter a description';
                            }
                            return null;
                          },
                        ),

                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: descriptionController,
                          builder: (context, value, child) {
                            if (value.text.trim().isEmpty) {
                              return const SizedBox.shrink();
                            }
                            return Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(top: 8),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: inputColor,
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(color: borderColor),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Live preview', style: TextStyle(
                                    color: brightGreen,
                                    fontWeight: FontWeight.bold,
                                  )),
                                  const SizedBox(height: 5),
                                  Text('Click a link to test it before publishing.',
                                      style: TextStyle(color: muted, fontSize: 12)),
                                  const SizedBox(height: 10),
                                  linkedDescription(value.text, textPrimary),
                                ],
                              ),
                            );
                          },
                        ),

                        const SizedBox(height: 15),

                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          activeThumbColor: brightGreen,
                          title: Text(
                            'Set expiration date',
                            style: TextStyle(
                              color: textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            'Automatically hide the announcement '
                                'after the selected date.',
                            style: TextStyle(
                              color: muted,
                              fontSize: 12,
                            ),
                          ),
                          value: hasExpiration,
                          onChanged: dialogSaving
                              ? null
                              : (value) {
                            updateDialog(() {
                              hasExpiration = value;

                              if (!value) {
                                expirationDate = null;
                              }
                            });
                          },
                        ),

                        if (hasExpiration) ...[
                          const SizedBox(height: 8),

                          OutlinedButton.icon(
                            onPressed: dialogSaving
                                ? null
                                : pickExpirationDate,
                            icon: const Icon(
                              Icons.calendar_month,
                            ),
                            label: Text(
                              expirationDate == null
                                  ? 'Choose expiration date'
                                  : formatDate(
                                expirationDate!,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: brightGreen,
                              side: BorderSide(
                                color: borderColor,
                              ),
                            ),
                          ),
                        ],

                        const SizedBox(height: 12),

                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          activeThumbColor: brightGreen,
                          title: Text(
                            'Publish announcement',
                            style: TextStyle(
                              color: textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            publishNow
                                ? 'Published announcement'
                                : 'Save as unpublished draft',
                            style: TextStyle(
                              color: muted,
                              fontSize: 12,
                            ),
                          ),
                          value: publishNow,
                          onChanged: dialogSaving
                              ? null
                              : (value) {
                            updateDialog(() {
                              publishNow = value;
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: dialogSaving
                      ? null
                      : () {
                    Navigator.pop(dialogContext);
                  },
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: muted,
                    ),
                  ),
                ),

                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: green,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: dialogSaving
                      ? null
                      : () async {
                    if (!formKey.currentState!
                        .validate()) {
                      return;
                    }

                    if (hasExpiration &&
                        expirationDate == null) {
                      ScaffoldMessenger.of(
                        dialogContext,
                      ).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Please choose an expiration date.',
                          ),
                        ),
                      );
                      return;
                    }

                    updateDialog(() {
                      dialogSaving = true;
                    });

                    final success =
                    await saveAnnouncement(
                      existing: existing,
                      title:
                      titleController.text.trim(),
                      description:
                      descriptionController.text.trim(),
                      category: category,
                      isPublished: publishNow,
                      expirationDate: hasExpiration
                          ? expirationDate
                          : null,
                    );

                    if (!dialogContext.mounted) return;

                    if (success) {
                      Navigator.pop(dialogContext);
                    } else {
                      updateDialog(() {
                        dialogSaving = false;
                      });
                    }
                  },
                  child: dialogSaving
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                      : Text(
                    existing == null
                        ? 'Save announcement'
                        : 'Save changes',
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    // Dispose after dialog closes.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      titleController.dispose();
      descriptionController.dispose();
    });
  }

  // ============================================================
  // DELETE CONFIRMATION
  // ============================================================

  Future<void> confirmDelete(
      Announcement announcement,
      ) async {
    if (isProcessing || isSaving) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        bool deleting = false;

        return StatefulBuilder(
          builder: (dialogContext, updateDialog) {
            return AlertDialog(
              backgroundColor: cardColor,
              title: Text(
                'Delete announcement?',
                style: TextStyle(
                  color: textPrimary,
                ),
              ),
              content: Text(
                'Are you sure you want to delete '
                    '"${announcement.title}"?',
                style: TextStyle(
                  color: muted,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: deleting
                      ? null
                      : () {
                    Navigator.pop(dialogContext);
                  },
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: muted,
                    ),
                  ),
                ),

                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.shade700,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: deleting
                      ? null
                      : () async {
                    updateDialog(() {
                      deleting = true;
                    });

                    await deleteAnnouncement(
                      announcement,
                    );

                    if (dialogContext.mounted) {
                      Navigator.pop(dialogContext);
                    }
                  },
                  child: deleting
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                      : const Text('Delete'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ============================================================
  // STATISTIC CARD
  // ============================================================

  Widget statCard(
      String title,
      int count,
      IconData icon,
      Color color,
      ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: borderColor,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              color: color,
              size: 23,
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  '$count',
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  title,
                  style: TextStyle(
                    color: muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // STATISTICS GRID
  // ============================================================

  Widget buildStatistics() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns =
        constraints.maxWidth >= 900 ? 4 : 2;

        return GridView.count(
          crossAxisCount: columns,
          shrinkWrap: true,
          physics:
          const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio:
          columns == 4 ? 2.1 : 1.5,
          children: [
            statCard(
              'Total announcements',
              totalCount,
              Icons.campaign_outlined,
              Colors.blueAccent,
            ),
            statCard(
              'Published',
              publishedCount,
              Icons.public,
              brightGreen,
            ),
            statCard(
              'Unpublished',
              draftCount,
              Icons.edit_note,
              warning,
            ),
            statCard(
              'Expired',
              expiredCount,
              Icons.event_busy,
              danger,
            ),
          ],
        );
      },
    );
  }

  // ============================================================
  // STATUS BADGE
  // ============================================================

  Widget statusBadge(Announcement announcement) {
    String label;
    Color color;

    if (announcement.isExpired) {
      label = 'Expired';
      color = danger;
    } else if (!announcement.isPublished) {
      label = 'Unpublished';
      color = warning;
    } else {
      label = 'Published';
      color = brightGreen;
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 11,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: color.withValues(alpha: 0.4),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // ============================================================
  // ANNOUNCEMENT CARD
  // ============================================================

  Widget announcementCard(
      Announcement announcement,
      ) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 13),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: borderColor,
        ),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment:
            WrapCrossAlignment.center,
            children: [
              statusBadge(announcement),

              Text(
                announcement.category,
                style: TextStyle(
                  color: brightGreen,
                  fontSize: 12,
                ),
              ),
            ],
          ),

          const SizedBox(height: 13),

          Text(
            announcement.title,
            style: TextStyle(
              color: textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          linkedDescription(announcement.description, muted),

          const SizedBox(height: 15),

          Wrap(
            spacing: 18,
            runSpacing: 8,
            children: [
              Text(
                'Created: ${formatDate(announcement.createdAt)}',
                style: TextStyle(
                  color: muted,
                  fontSize: 11,
                ),
              ),

              Text(
                announcement.expirationDate == null
                    ? 'Expiration: None'
                    : 'Expires: ${formatDate(announcement.expirationDate!)}',
                style: TextStyle(
                  color: muted,
                  fontSize: 11,
                ),
              ),
            ],
          ),

          Divider(
            color: borderColor,
            height: 25,
          ),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: isProcessing || isSaving
                    ? null
                    : () {
                  openAnnouncementDialog(
                    existing: announcement,
                  );
                },
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 17,
                ),
                label: const Text('Edit'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: textPrimary,
                  side: BorderSide(
                    color: borderColor,
                  ),
                ),
              ),

              OutlinedButton.icon(
                onPressed: isProcessing || isSaving
                    ? null
                    : () {
                  togglePublish(announcement);
                },
                icon: Icon(
                  announcement.isPublished
                      ? Icons.visibility_off_outlined
                      : Icons.publish_outlined,
                  size: 17,
                ),
                label: Text(
                  announcement.isPublished
                      ? 'Unpublish'
                      : 'Publish',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: brightGreen,
                  side: BorderSide(
                    color: borderColor,
                  ),
                ),
              ),

              OutlinedButton.icon(
                onPressed: isProcessing || isSaving
                    ? null
                    : () {
                  confirmDelete(announcement);
                },
                icon: const Icon(
                  Icons.delete_outline,
                  size: 17,
                ),
                label: const Text('Delete'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: danger,
                  side: BorderSide(
                    color: borderColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SEARCH AND FILTER
  // ============================================================

  Widget buildSearchAndFilter() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final searchField = TextField(
          controller: searchController,
          onChanged: (value) {
            setState(() {
              searchQuery = value;
            });
          },
          style: TextStyle(
            color: textPrimary,
          ),
          decoration: inputDecoration(
            'Search announcements...',
          ).copyWith(
            prefixIcon: Icon(
              Icons.search,
              color: muted,
            ),
          ),
        );

        final filterField =
        DropdownButtonFormField<String>(
          key: ValueKey(selectedFilter),
          initialValue: selectedFilter,
          dropdownColor: cardColor,
          style: TextStyle(
            color: textPrimary,
          ),
          decoration: inputDecoration('Filter'),
          items: const [
            'All',
            'Published',
            'Drafts',
            'Expired',
          ].map((status) {
            return DropdownMenuItem<String>(
              value: status,
              child: Text(status),
            );
          }).toList(),
          onChanged: (value) {
            if (value != null) {
              setState(() {
                selectedFilter = value;
              });
            }
          },
        );

        if (constraints.maxWidth < 520) {
          return Column(
            children: [
              searchField,
              const SizedBox(height: 12),
              filterField,
            ],
          );
        }

        return Row(
          children: [
            Expanded(
              child: searchField,
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 180,
              child: filterField,
            ),
          ],
        );
      },
    );
  }

  // ============================================================
  // ANNOUNCEMENT LIST
  // ============================================================

  Widget buildAnnouncementList() {
    final items = filteredAnnouncements;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: borderColor,
        ),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Text(
            'Manage announcements',
            style: TextStyle(
              color: textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 16),

          buildSearchAndFilter(),

          const SizedBox(height: 20),

          if (isLoading)
            Padding(
              padding: EdgeInsets.symmetric(
                vertical: 40,
              ),
              child: Center(
                child: CircularProgressIndicator(
                  color: brightGreen,
                ),
              ),
            )
          else if (loadError != null)
            Padding(
              padding: const EdgeInsets.symmetric(
                vertical: 30,
              ),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.error_outline,
                      color: danger,
                      size: 42,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      loadError!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: muted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: fetchAnnouncements,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            )
          else if (items.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(
                  vertical: 35,
                ),
                child: Center(
                  child: Column(
                    children: [
                      Icon(
                        Icons.campaign_outlined,
                        size: 48,
                        color: muted,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'No announcements found.',
                        style: TextStyle(
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...items.map(announcementCard),
        ],
      ),
    );
  }

  // ============================================================
  // MAIN SCREEN
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Container(
      color: background,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [

            const SizedBox(height: 7),

            Text(
              'Announcement Manager',
              style: TextStyle(
                color: textPrimary,
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 7),

            const SizedBox(height: 23),

            Wrap(
              spacing: 12,
              runSpacing: 10,
              children: [
                ElevatedButton.icon(
                  onPressed: isSaving || isProcessing
                      ? null
                      : () {
                    openAnnouncementDialog();
                  },
                  icon: const Icon(
                    Icons.add,
                  ),
                  label: const Text(
                    'Create announcement',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 17,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius.circular(8),
                    ),
                  ),
                ),

                OutlinedButton.icon(
                  onPressed: isLoading
                      ? null
                      : () {
                    fetchAnnouncements();
                  },
                  icon: const Icon(
                    Icons.refresh,
                  ),
                  label: const Text('Refresh'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: brightGreen,
                    side: BorderSide(
                      color: borderColor,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 17,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),

            buildStatistics(),

            const SizedBox(height: 22),

            buildAnnouncementList(),
          ],
        ),
      ),
    );
  }
}
