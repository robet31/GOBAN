import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_event.dart';

/// Responsive shell for the three active admin routes.
class AdminShell extends StatelessWidget {
  final String title;
  final String currentRoute;
  final List<Widget>? actions;
  final Widget body;

  const AdminShell({
    super.key,
    required this.title,
    required this.currentRoute,
    this.actions,
    required this.body,
  });

  int get _selectedIndex {
    if (currentRoute == Routes.adminVerifyTechnicians) return 1;
    if (currentRoute == Routes.adminModerateLocations) return 2;
    return 0;
  }

  void _navigate(BuildContext context, int index) {
    final target = switch (index) {
      1 => Routes.adminVerifyTechnicians,
      2 => Routes.adminModerateLocations,
      _ => Routes.adminDashboard,
    };
    if (target != currentRoute) {
      context.go(target);
    }
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Keluar dari akun admin?'),
            content: const Text('Sesi admin pada perangkat ini akan diakhiri.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                style:
                    ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Keluar'),
              ),
            ],
          ),
        ) ??
        false;
    if (confirmed && context.mounted) {
      context.read<AuthBloc>().add(const AuthLogoutRequested());
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width >= 900) {
          return Scaffold(
            backgroundColor: AppColors.canvas,
            body: Row(
              children: [
                _DesktopSidebar(
                  selectedIndex: _selectedIndex,
                  onSelect: (i) => _navigate(context, i),
                  onLogout: () => _confirmLogout(context),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: Column(
                    children: [
                      AppBar(
                        automaticallyImplyLeading: false,
                        title: Text(title),
                        actions: actions,
                      ),
                      const Divider(height: 1),
                      Expanded(child: body),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        if (width >= 600) {
          return Scaffold(
            backgroundColor: AppColors.canvas,
            appBar: AppBar(
              title: Text(title),
              actions: [
                ...?actions,
                IconButton(
                  tooltip: 'Keluar',
                  icon: const Icon(Icons.logout),
                  onPressed: () => _confirmLogout(context),
                ),
              ],
            ),
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: (i) => _navigate(context, i),
                  labelType: NavigationRailLabelType.all,
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.dashboard_outlined),
                      selectedIcon: Icon(Icons.dashboard),
                      label: Text('Dashboard'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.verified_user_outlined),
                      selectedIcon: Icon(Icons.verified_user),
                      label: Text('Verifikasi'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.location_on_outlined),
                      selectedIcon: Icon(Icons.location_on),
                      label: Text('Moderasi'),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ],
            ),
          );
        }

        return Scaffold(
          backgroundColor: AppColors.canvas,
          appBar: AppBar(
            title: Text(title),
            actions: [
              ...?actions,
              IconButton(
                tooltip: 'Keluar',
                icon: const Icon(Icons.logout),
                onPressed: () => _confirmLogout(context),
              ),
            ],
          ),
          drawer: Drawer(
            child: SafeArea(
              child: _SidebarContent(
                selectedIndex: _selectedIndex,
                onSelect: (i) {
                  Navigator.pop(context);
                  _navigate(context, i);
                },
                onLogout: () {
                  Navigator.pop(context);
                  _confirmLogout(context);
                },
              ),
            ),
          ),
          body: body,
          bottomNavigationBar: DecoratedBox(
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.outlineVariant)),
            ),
            child: NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (i) => _navigate(context, i),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard),
                  label: 'Dashboard',
                ),
                NavigationDestination(
                  icon: Icon(Icons.verified_user_outlined),
                  selectedIcon: Icon(Icons.verified_user),
                  label: 'Verifikasi',
                ),
                NavigationDestination(
                  icon: Icon(Icons.location_on_outlined),
                  selectedIcon: Icon(Icons.location_on),
                  label: 'Moderasi',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onLogout;

  const _DesktopSidebar({
    required this.selectedIndex,
    required this.onSelect,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 240,
      child: ColoredBox(
        color: AppColors.surface,
        child: SafeArea(
          child: _SidebarContent(
            selectedIndex: selectedIndex,
            onSelect: onSelect,
            onLogout: onLogout,
          ),
        ),
      ),
    );
  }
}

class _SidebarContent extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onLogout;

  const _SidebarContent({
    required this.selectedIndex,
    required this.onSelect,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.medium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'GO-BAN',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: AppColors.greenDark,
                  fontWeight: FontWeight.w800,
                ),
          ),
          const Text(
            'ADMIN PANEL',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.inkMuted,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: AppSpacing.large),
          _SidebarItem(
            icon: Icons.dashboard_outlined,
            label: 'Dashboard',
            selected: selectedIndex == 0,
            onTap: () => onSelect(0),
          ),
          const SizedBox(height: 4),
          _SidebarItem(
            icon: Icons.verified_user_outlined,
            label: 'Verifikasi teknisi',
            selected: selectedIndex == 1,
            onTap: () => onSelect(1),
          ),
          const SizedBox(height: 4),
          _SidebarItem(
            icon: Icons.location_on_outlined,
            label: 'Moderasi lokasi',
            selected: selectedIndex == 2,
            onTap: () => onSelect(2),
          ),
          const Spacer(),
          const Divider(height: 24),
          ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            leading: const Icon(Icons.logout, color: AppColors.error),
            title: const Text(
              'Keluar',
              style: TextStyle(
                color: AppColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
            onTap: onLogout,
          ),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.greenLight : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        leading: Icon(
          icon,
          color: selected ? AppColors.greenDark : AppColors.inkMuted,
        ),
        title: Text(
          label,
          style: TextStyle(
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.greenDark : AppColors.ink,
          ),
        ),
        onTap: onTap,
      ),
    );
  }
}
