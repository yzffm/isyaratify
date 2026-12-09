import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_nav_bar/google_nav_bar.dart';

import '../../core/layout/breakpoints.dart';
import '../../core/routing/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../brand/brand_logo.dart';
import 'sidebar_nav.dart';
import 'top_bar.dart';

const List<String> _kCompactNavRoutes = [
  AppRoutes.home,
  AppRoutes.dictionary,
  AppRoutes.practice,
  AppRoutes.quest,
  AppRoutes.profile,
];

/// Memetakan lokasi URI saat ini ke indeks tab bottom bar mobile (`0..4`).
int resolveCompactNavIndex(String location) {
  if (isNavRouteActive(location, AppRoutes.dictionary)) {
    return 1;
  }
  switch (location) {
    case AppRoutes.home:
      return 0;
    case AppRoutes.practice:
      return 2;
    case AppRoutes.quest:
    case AppRoutes.leaderboard:
      return 3;
    case AppRoutes.profile:
    case AppRoutes.progress:
    case AppRoutes.about:
      return 4;
    default:
      return 0;
  }
}

/// Kerangka navigasi persisten aplikasi untuk halaman terautentikasi:
/// - Desktop (`>= 1100`): Sidebar kiri penuh + TopBar
/// - Tablet (`700 .. < 1100`): NavigationRail ringkas + TopBar
/// - Mobile (`< 700`): TopBar dengan tombol Drawer + Drawer samping + GNav bawah
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    final layoutSize = AppBreakpoints.of(context);
    final ext = IsyaratifyColors.of(context);
    final selectedIndex = resolveNavIndex(widget.location);
    final compactIndex = resolveCompactNavIndex(widget.location);

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: ext.surfaceCanvas,
      drawer: layoutSize == AppLayoutSize.compact
          ? Drawer(
              child: SidebarNav(
                location: widget.location,
                onNavigate: () => Navigator.of(context).pop(),
              ),
            )
          : null,
      bottomNavigationBar: layoutSize == AppLayoutSize.compact
          ? DecoratedBox(
              key: const ValueKey('mobile_bottom_nav'),
              decoration: BoxDecoration(
                color: AppColors.midnight,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.midnight.withValues(alpha: 0.22),
                    blurRadius: 12,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  child: GNav(
                    backgroundColor: AppColors.midnight,
                    color: Colors.white60,
                    activeColor: ext.accentYellow,
                    tabBackgroundColor: AppColors.primary,
                    gap: 6,
                    iconSize: 22,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    selectedIndex: compactIndex,
                    tabs: const [
                      GButton(icon: Icons.grid_view_rounded, text: 'Beranda'),
                      GButton(icon: Icons.menu_book_rounded, text: 'Kamus'),
                      GButton(icon: Icons.videocam_rounded, text: 'Latihan'),
                      GButton(icon: Icons.military_tech_rounded, text: 'Misi'),
                      GButton(icon: Icons.person_rounded, text: 'Profil'),
                    ],
                    onTabChange: (index) {
                      if (index < 0 || index >= _kCompactNavRoutes.length) {
                        return;
                      }
                      final target = _kCompactNavRoutes[index];
                      if (widget.location != target) {
                        context.go(target);
                      }
                    },
                  ),
                ),
              ),
            )
          : null,
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (layoutSize == AppLayoutSize.expanded)
            SidebarNav(location: widget.location)
          else if (layoutSize == AppLayoutSize.medium)
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [AppColors.midnight, AppColors.headerIndigo],
                ),
              ),
              child: SafeArea(
                child: NavigationRail(
                  backgroundColor: Colors.transparent,
                  selectedIndex: selectedIndex,
                  labelType: NavigationRailLabelType.none,
                  indicatorColor: Colors.white.withValues(alpha: 0.14),
                  unselectedIconTheme: IconThemeData(
                    color: Colors.white.withValues(alpha: 0.70),
                  ),
                  selectedIconTheme: IconThemeData(color: ext.accentYellow),
                  leading: Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => context.go(AppRoutes.home),
                      child: const BrandLogoBadge(
                        size: 40,
                        padding: 5,
                        onDark: true,
                      ),
                    ),
                  ),
                  onDestinationSelected: (idx) {
                    context.go(kAppNavDestinations[idx].route);
                  },
                  destinations: kAppNavDestinations
                      .map(
                        (item) => NavigationRailDestination(
                          icon: Semantics(
                            label: item.label,
                            child: Tooltip(
                              message: item.label,
                              child: Icon(item.icon),
                            ),
                          ),
                          selectedIcon: Semantics(
                            label: item.label,
                            child: Tooltip(
                              message: item.label,
                              child: Icon(
                                item.selectedIcon,
                                color: ext.accentYellow,
                              ),
                            ),
                          ),
                          label: const SizedBox.shrink(),
                        ),
                      )
                      .toList(growable: false),
                ),
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TopBar(
                  currentLocation: widget.location,
                  onMenuPressed: layoutSize == AppLayoutSize.compact
                      ? () => _scaffoldKey.currentState?.openDrawer()
                      : null,
                ),
                Expanded(child: widget.child),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
