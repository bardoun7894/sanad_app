import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/soft_glass_tokens.dart';
import '../../../core/widgets/sanad_glass_background.dart';
import '../../../routes/app_routes.dart';
import '../../booking/screens/user_bookings_screen.dart';
import '../models/therapist.dart';
import '../widgets/therapy_type_card.dart';
import '../providers/therapist_provider.dart';
import '../widgets/therapy_intake_sheet.dart';
import '../../auth/providers/auth_provider.dart';
import '../../profile/services/profile_service.dart';

class TherapySelectionScreen extends ConsumerStatefulWidget {
  const TherapySelectionScreen({super.key});

  @override
  ConsumerState<TherapySelectionScreen> createState() =>
      _TherapySelectionScreenState();
}

class _TherapySelectionScreenState extends ConsumerState<TherapySelectionScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(bookingsTabTriggerProvider, (previous, next) {
      if (next != null) {
        _tabController.animateTo(next);
        ref.read(bookingsTabTriggerProvider.notifier).state = null;
      }
    });

    final s = ref.watch(stringsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SanadGlassBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                child: Column(
                  children: [
                    Text(
                      s.selectTherapyType,
                      textAlign: TextAlign.center,
                      style: AppTypography.headingMedium.copyWith(
                        color: isDark ? Colors.white : const Color(0xFF0F2933),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TabBar(
                      controller: _tabController,
                      labelColor: tokens.tealPrimary,
                      unselectedLabelColor: isDark
                          ? Colors.white60
                          : const Color(0xFF536E77),
                      indicatorColor: tokens.tealPrimary,
                      indicatorWeight: 3,
                      dividerColor: tokens.glassBorder,
                      labelStyle: AppTypography.labelLarge.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                      tabs: [
                        Tab(text: s.findTherapist),
                        Tab(text: s.myBookings),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  physics: const NeverScrollableScrollPhysics(),
                  children: const [
                    _SelectionContent(),
                    UserBookingsScreen(embed: true),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectionContent extends ConsumerStatefulWidget {
  const _SelectionContent();

  @override
  ConsumerState<_SelectionContent> createState() => _SelectionContentState();
}

class _SelectionContentState extends ConsumerState<_SelectionContent> {
  TherapyType? _selectedType;

  void _showIntakeSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => TherapyIntakeSheet(
        selectedType: _selectedType!,
        onConfirm: (issues, note) {
          ref.read(therapistProvider.notifier).clearFilters();
          ref.read(therapistProvider.notifier).setTherapyType(_selectedType);
          ref.read(therapistProvider.notifier).setIntakeData(issues, note);

          final uid = ref.read(currentUserProvider)?.uid;
          if (uid != null && issues.isNotEmpty) {
            ref.read(profileServiceProvider).saveInterests(uid, issues);
          }

          context.push(AppRoutes.therapists);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = SoftGlassTokens.of(context);

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.selectTherapyTypeSubtitle,
                  style: AppTypography.bodyMedium.copyWith(
                    color: isDark ? Colors.white70 : const Color(0xFF4F6B75),
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                ...TherapyType.values.map(
                  (type) => Hero(
                    tag: 'therapy_card_${type.name}',
                    child: TherapyTypeCard(
                      type: type,
                      isSelected: _selectedType == type,
                      onTap: () => setState(() => _selectedType = type),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
              ],
            ),
          ),
        ),

        // Soft-Glass bottom CTA bar
        Container(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            MediaQuery.of(context).padding.bottom + 98,
          ),
          decoration: BoxDecoration(
            color: tokens.glassSurface,
            border: Border(top: BorderSide(color: tokens.glassBorder)),
          ),
          child: SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton(
              onPressed: _selectedType != null ? _showIntakeSheet : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                disabledBackgroundColor: isDark
                    ? const Color(0xFF283A42)
                    : const Color(0xFFD5E4E8),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              child: Text(
                s.continueText,
                style: AppTypography.labelLarge.copyWith(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
