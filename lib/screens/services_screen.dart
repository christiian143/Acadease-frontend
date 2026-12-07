

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'request_service_screen.dart';
import 'notifications_screen.dart';
import 'notifications_dot.dart';

class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key});

  @override
  State<ServicesScreen> createState() =>
      _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {

  // ================= COLORS =================

  bool get isDark => Theme.of(context).brightness == Brightness.dark;
  ColorScheme get scheme => Theme.of(context).colorScheme;
  Color get navy => scheme.onSurface;
  Color get blue => isDark ? scheme.primary : const Color(0xFF2857D9);
  Color get muted => scheme.onSurfaceVariant;
  Color get borderColor => scheme.outline;
  Color get background => isDark
      ? Theme.of(context).scaffoldBackgroundColor
      : const Color(0xFFF7F9FC);
  Color get cardBackground => scheme.surface;
  Color get lightBlue => isDark
      ? const Color(0xFF253B60)
      : const Color(0xFFEAF1FF);
  Color get selectedText => scheme.onPrimary;

  // ================= SEARCH AND CATEGORY =================

  String searchQuery = '';
  String selectedCategory = 'All';

  // ================= SERVICE DATA =================

  final List<Map<String, String>> services = [
    {
      'title': 'Certificate of Enrollment',
      'description': 'Proof of current enrollment',
      'category': 'Certificates',
    },
    {
      'title': 'Transcript of Records (TOR)',
      'description': 'Official academic history',
      'category': 'Records',
    },
    {
      'title': 'Good Moral Certificate',
      'description': 'Character certification',
      'category': 'Certificates',
    },
    {
      'title': 'Registration Form',
      'description': 'When student enrolled (OVRF)',
      'category': 'Records',
    },
    {
      'title': 'Certified True Copy of Documents',
      'description': 'For currently enrolled students',
      'category': 'Certificates',
    },
    {
      'title': 'Request for Student Records',
      'description': 'Other student record copies',
      'category': 'Records',
    },
    {
      'title': 'Statement of Grades (SOG)',
      'description': 'Student SOG copy',
      'category': 'Records',
    },
    {
      'title': 'Certificate of Graduation',
      'description': 'For students who do not have a diploma',
      'category': 'Certificates',
    },
    {
      'title': 'Diploma',
      'description': 'Student diploma request',
      'category': 'Certificates',
    },
    {
      'title': 'Other Registrar Concerns',
      'description': 'Get guidance from the registrar',
      'category': 'Support',
    },
  ];

  // ================= FILTER SERVICES =================

  List<Map<String, String>> get filteredServices {
    final query = searchQuery.trim().toLowerCase();

    return services.where((service) {
      final matchesSearch =
          service['title']!.toLowerCase().contains(query) ||
              service['description']!.toLowerCase().contains(query);

      final matchesCategory =
          selectedCategory == 'All' ||
              service['category'] == selectedCategory;

      return matchesSearch && matchesCategory;
    }).toList();
  }

  // ================= OPEN SERVICE REQUEST FORM =================

  Future<void> openRequestService(String serviceTitle) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RequestServiceScreen(
          selectedService: serviceTitle,
        ),
      ),
    );
  }

  // ================= MOBILE NAVY HEADER =================

  Widget mobileHeader() {
    final canGoBack = Navigator.canPop(context);

    return _AnimatedDashboardGradient(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
      child: Row(
        children: [
          if (canGoBack)
            IconButton(
              tooltip: 'Back',
              onPressed: () => Navigator.maybePop(context),
              icon: const Icon(Icons.arrow_back, color: Colors.white),
            ),
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.description_outlined,
                color: Colors.white, size: 25),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Registrar Services',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Center(
              child: NotificationDot(
                child: IconButton(
                  tooltip: 'Notifications',
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const NotificationsScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.notifications_none,
                      color: Color(0xFF071E42), size: 26),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ================= CATEGORY BUTTON =================

  Widget categoryButton(
      String category,
      bool isDesktop,
      ) {
    final isSelected = selectedCategory == category;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(category),
        selected: isSelected,
        onSelected: (_) {
          setState(() {
            selectedCategory = category;
          });
        },
        selectedColor: blue,
        backgroundColor: cardBackground,
        showCheckmark: false,
        padding: EdgeInsets.symmetric(
          horizontal: isDesktop ? 10 : 8,
          vertical: isDesktop ? 7 : 6,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            isDesktop ? 12 : 16,
          ),
          side: BorderSide(
            color: isSelected ? blue : borderColor,
            width: 1.5,
          ),
        ),
        labelStyle: TextStyle(
          color: isSelected ? selectedText : navy,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // ================= MOBILE RECTANGULAR SERVICE TILE =================

  Widget mobileServiceCard(
      Map<String, String> service,
      ) {
    return Material(
      color: cardBackground,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: borderColor,
          width: 1.5,
        ),
      ),
      child: InkWell(
        onTap: () {
          openRequestService(service['title']!);
        },
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(
            minHeight: 88,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [

              // SERVICE ICON

              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: lightBlue,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.receipt_long_outlined,
                  color: blue,
                  size: 25,
                ),
              ),

              const SizedBox(width: 13),

              // SERVICE TITLE AND DESCRIPTION

              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [

                    Text(
                      service['title']!,
                      softWrap: true,
                      style: TextStyle(
                        color: navy,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        height: 1.3,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      service['description']!,
                      softWrap: true,
                      style: TextStyle(
                        color: muted,
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 10),

              // RIGHT ARROW

              Icon(
                Icons.arrow_forward_ios_rounded,
                color: blue,
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ================= ORIGINAL DESKTOP SERVICE CARD =================

  Widget desktopServiceCard(
      Map<String, String> service,
      ) {
    return InkWell(
      onTap: () {
        openRequestService(service['title']!);
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: cardBackground,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: borderColor,
            width: 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // SERVICE ICON

            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: lightBlue,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.receipt_long_outlined,
                color: blue,
                size: 23,
              ),
            ),

            const SizedBox(height: 14),

            // SERVICE TITLE

            Text(
              service['title']!,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: navy,
              ),
            ),

            const SizedBox(height: 7),

            // SERVICE DESCRIPTION

            Expanded(
              child: Text(
                service['description']!,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: muted,
                  height: 1.4,
                ),
              ),
            ),

            const SizedBox(height: 10),

            // REQUEST SERVICE

            Text(
              'Request Service →',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: blue,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================= SEARCH FIELD =================

  Widget searchField(bool isDesktop) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: isDesktop ? 520 : double.infinity,
      ),
      child: TextField(
        onChanged: (value) {
          setState(() {
            searchQuery = value;
          });
        },
        style: TextStyle(
          fontSize: 14,
          color: navy,
        ),
        decoration: InputDecoration(
          hintText: 'Search documents or concerns',
          hintStyle: TextStyle(
            color: muted,
            fontSize: 13,
          ),
          prefixIcon: Icon(
            Icons.search,
            color: muted,
            size: 21,
          ),
          filled: true,
          fillColor: cardBackground,
          contentPadding: EdgeInsets.symmetric(
            horizontal: 16,
            vertical: isDesktop ? 14 : 16,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(
              isDesktop ? 14 : 16,
            ),
            borderSide: BorderSide(
              color: borderColor,
              width: 1.5,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(
              isDesktop ? 14 : 16,
            ),
            borderSide: BorderSide(
              color: blue,
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  // ================= CATEGORY FILTERS =================

  Widget categoryFilters(bool isDesktop) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          categoryButton('All', isDesktop),
          categoryButton('Certificates', isDesktop),
          categoryButton('Records', isDesktop),
          categoryButton('Support', isDesktop),
        ],
      ),
    );
  }

  // ================= SERVICE LIST =================

  Widget buildServiceList(
      bool isDesktop,
      int columns,
      ) {
    final items = filteredServices;

    // NO SEARCH RESULTS

    if (items.isEmpty) {
      return Padding(
        padding: EdgeInsets.all(30),
        child: Center(
          child: Column(
            children: [
              Icon(
                Icons.search_off_rounded,
                color: muted,
                size: 40,
              ),

              SizedBox(height: 12),

              Text(
                'No services found.',
                style: TextStyle(
                  color: muted,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // DESKTOP GRID LAYOUT

    if (isDesktop) {
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: items.length,
        gridDelegate:
        SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          mainAxisExtent: 235,
        ),
        itemBuilder: (context, index) {
          return desktopServiceCard(
            items[index],
          );
        },
      );
    }

    // MOBILE COMPACT RECTANGULAR LIST

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      separatorBuilder: (context, index) {
        return const SizedBox(height: 10);
      },
      itemBuilder: (context, index) {
        return mobileServiceCard(
          items[index],
        );
      },
    );
  }

  // ================= MAIN PAGE =================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {

            final isDesktop =
                constraints.maxWidth >= 600;

            final columns =
            constraints.maxWidth >= 1000
                ? 3
                : constraints.maxWidth >= 600
                ? 2
                : 1;

            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isDesktop) mobileHeader(),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      isDesktop ? 28 : 18,
                      isDesktop ? 26 : 18,
                      isDesktop ? 28 : 18,
                      25,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [

                        //============ DESKTOP HEADER ===========

                        if (isDesktop) ...[
                          const SizedBox(height: 6),

                          Row(
                            children: [
                              if (Navigator.canPop(context)) ...[
                                IconButton(
                                  icon: Icon(
                                    Icons.arrow_back,
                                    color: navy,
                                  ),
                                  tooltip: 'Back',
                                  onPressed: () {
                                    Navigator.maybePop(context);
                                  },
                                ),
                                const SizedBox(width: 8),
                              ],

                              // DESKTOP HEADER ICON

                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: lightBlue,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.description_outlined,
                                  color: blue,
                                  size: 25,
                                ),
                              ),

                              const SizedBox(width: 12),

                              Expanded(
                                child: Text(
                                  'Registrar Services',
                                  style: TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.bold,
                                    color: navy,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 26),
                        ],

                        // SEARCH LABEL

                        Text(
                          'Search services',
                          style: TextStyle(
                            fontSize: isDesktop ? 15 : 14,
                            fontWeight: FontWeight.bold,
                            color: navy,
                          ),
                        ),

                        SizedBox(
                          height: isDesktop ? 10 : 8,
                        ),

                        // SEARCH FIELD

                        searchField(isDesktop),

                        SizedBox(
                          height: isDesktop ? 18 : 14,
                        ),

                        // CATEGORY FILTERS

                        categoryFilters(isDesktop),

                        SizedBox(
                          height: isDesktop ? 24 : 16,
                        ),

                        // SERVICE CARDS

                        buildServiceList(
                          isDesktop,
                          columns,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// Animated background only; dashboard content is not rebuilt each frame.
class _AnimatedDashboardGradient extends StatefulWidget {
  final double? width;
  final EdgeInsetsGeometry? padding;
  final Widget child;
  final List<Color>? tileColors;
  final Color? tileAccent;

  const _AnimatedDashboardGradient({
    this.width,
    this.padding,
    this.tileColors,
    this.tileAccent,
    required this.child,
  });

  @override
  State<_AnimatedDashboardGradient> createState() =>
      _AnimatedDashboardGradientState();
}

class _AnimatedDashboardGradientState
    extends State<_AnimatedDashboardGradient>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_controller.value);
        return CustomPaint(
          painter: _DashboardAuraPainter(t, widget.tileColors, widget.tileAccent),
          child: Container(
            width: widget.width,
            padding: widget.padding,
            child: child,
          ),
        );
      },
    );
  }
}

// Soft moving light fields, painted behind the dashboard content.
class _DashboardAuraPainter extends CustomPainter {
  final double t;
  final List<Color>? tileColors;
  final Color? tileAccent;
  const _DashboardAuraPainter(this.t, this.tileColors, this.tileAccent);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRect(rect);
    canvas.drawRect(rect, Paint()..shader = LinearGradient(
      colors: tileColors ?? const [Color(0xFF173A9E), Color(0xFF2857D9), Color(0xFF397DE8)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ).createShader(rect));

    void glow(Alignment center, double radius, Color color) {
      canvas.drawRect(rect, Paint()..shader = RadialGradient(
        center: center,
        radius: radius,
        colors: [color, color.withOpacity(0.0)],
        stops: const [0.0, 1.0],
      ).createShader(rect));
    }

    if (tileColors != null && tileAccent != null) {
      final dark = ThemeData.estimateBrightnessForColor(tileColors!.first) == Brightness.dark;
      glow(Alignment(-1.2 + 2.4 * t, -0.8 + 1.4 * t),
          1.1, tileAccent!.withOpacity(dark ? 0.38 : 0.29));
      glow(Alignment(1.1 - 2.2 * t, 0.9 - 1.8 * t),
          0.95, Colors.white.withOpacity(dark ? 0.12 : 0.65));
      glow(Alignment(0.7 - 1.4 * t, -1.0 + 2.0 * t),
          0.8, tileAccent!.withOpacity(dark ? 0.24 : 0.18));
      canvas.restore();
      return;
    }

    glow(Alignment(-1.0 + 1.8 * t, -0.9 + 0.8 * t),
        1.15, const Color(0xE0559BFF));
    glow(Alignment(0.9 - 1.6 * t, 0.8 - 1.5 * t),
        1.25, const Color(0xB046C8FF));
    glow(Alignment(-0.7 + 1.3 * t, 1.0 - 0.6 * t),
        0.95, const Color(0xB04A55F5));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DashboardAuraPainter oldDelegate) =>
      oldDelegate.t != t ||
          oldDelegate.tileColors != tileColors ||
          oldDelegate.tileAccent != tileAccent;
}
