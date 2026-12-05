import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../config/theme.dart';
import '../providers/loyalty_provider.dart';
import '../providers/user_provider.dart';
import '../widgets/dc_plus_logo_badge.dart';
import '../widgets/sign_in_prompt.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Design tokens aligned with DrycleanPlus signature Blue theme + green rewards
// ─────────────────────────────────────────────────────────────────────────────
class _C {
  static const blue = Color(0xFF1553D6); // primary brand royal blue
  static const navy = Color(0xFF0B1F5B); // deep ink / accent card
  static const skySoft = Color(0xFFEFF6FF); // active blue chip fill
  static const green = Color(0xFF0E4733); // deep reward green
  static const lime = Color(0xFF7AC943); // reward / success
  static const limeSoft = Color(0xFFDCFCE7);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF5B6B9A);
  static const line = Color(0xFFE2E8F0);
}

TextStyle _ts(double size, FontWeight weight, Color color, {double? height, double? letterSpacing}) =>
    GoogleFonts.plusJakartaSans(fontSize: size, fontWeight: weight, color: color, height: height, letterSpacing: letterSpacing);

String _money(double v) => '£${v.toStringAsFixed(2)}';
String _shortDate(DateTime d) => DateFormat('d MMM').format(d);
String _fullDate(DateTime d) => DateFormat('d MMM yyyy').format(d);

// ─────────────────────────────────────────────────────────────────────────────
// Screen
// ─────────────────────────────────────────────────────────────────────────────
class LoyaltyScreen extends StatefulWidget {
  final int initialTab;
  const LoyaltyScreen({super.key, this.initialTab = 0});

  @override
  State<LoyaltyScreen> createState() => _LoyaltyScreenState();
}

class _LoyaltyScreenState extends State<LoyaltyScreen> {
  late int _tabIndex;
  final Set<int> _expandedRounds = {};
  bool _shownAutoPopup = false;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTab.clamp(0, 2);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowUnlockPage());
  }

  void _maybeShowUnlockPage() {
    if (!mounted || _shownAutoPopup) return;
    if (!isAuthenticatedCustomer()) return;
    final lp = context.read<LoyaltyProvider>();
    final reward = lp.lastUnlockedReward;
    if (lp.hasUncelebratedReward && reward != null) {
      _shownAutoPopup = true;
      _showRewardUnlocked(reward, markCelebrated: true);
    }
  }

  /// Full-screen "Reward unlocked!" page (deep royal blue celebration).
  void _showRewardUnlocked(LoyaltyRewardRecord reward, {bool markCelebrated = false}) {
    if (markCelebrated) {
      context.read<LoyaltyProvider>().markRewardCelebrated(reward.round);
    }
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (ctx, _, __) => _RewardUnlockedPage(
          reward: reward,
          onSeeRewards: () {
            Navigator.of(ctx).pop();
            if (mounted) setState(() => _tabIndex = 1);
          },
          onBack: () {
            Navigator.of(ctx).pop();
            if (mounted) setState(() => _tabIndex = 0);
          },
        ),
        transitionsBuilder: (ctx, anim, _, child) {
          final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(begin: const Offset(0, 0.05), end: Offset.zero).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      initialData: FirebaseAuth.instance.currentUser,
      builder: (context, authSnap) {
        final authUser = authSnap.data ?? FirebaseAuth.instance.currentUser;
        final signedIn = isAuthenticatedCustomer(authUser);

        final lp = context.watch<LoyaltyProvider>();
        final user = context.watch<UserProvider>();
        final firstName = user.firstName.isNotEmpty
            ? user.firstName
            : (user.fullName.isNotEmpty
                ? user.fullName.split(' ').first
                : ((authUser?.displayName ?? '').trim().isNotEmpty
                    ? authUser!.displayName!.trim().split(' ').first
                    : ''));

        if (signedIn && lp.hasUncelebratedReward && !_shownAutoPopup) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowUnlockPage());
        }

        final Widget tab = switch (_tabIndex) {
          0 => _buildMyCardTab(lp),
          1 => _buildRewardsTab(lp),
          _ => _buildHowItWorksTab(),
        };

        final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;

        return Theme(
          data: ThemeData(
            useMaterial3: true,
            brightness: Brightness.light,
            colorScheme: ColorScheme.fromSeed(
              seedColor: _C.blue,
              brightness: Brightness.light,
              surface: Colors.white,
            ),
          ),
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.light,
            child: Scaffold(
              backgroundColor: const Color(0xFF1245B5),
              bottomNavigationBar: (signedIn && !keyboardOpen) ? _buildBottomBar(lp) : null,
              body: Container(
                decoration: const BoxDecoration(gradient: AppColors.bgGradient),
                child: Stack(
                  children: [
                    // Ambient glowing circles matching DrycleanPlus Blue pages
                    Positioned(
                      right: -140,
                      top: -130,
                      child: Container(
                        width: 340,
                        height: 340,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                    ),
                    Positioned(
                      left: -200,
                      bottom: 110,
                      child: Container(
                        width: 400,
                        height: 400,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.05),
                        ),
                      ),
                    ),
                    SafeArea(
                      bottom: false,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: SingleChildScrollView(
                            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _buildHeader(lp, firstName, signedIn: signedIn),
                                const SizedBox(height: 18),
                                if (!signedIn)
                                  SignInPromptCard(
                                    icon: Icons.card_giftcard_rounded,
                                    title: 'Sign in for your Loyalty Card',
                                    subtitle: 'Complete 5 paid orders and earn the average value as free cleaning credit.',
                                    onSignedIn: (_) {
                                      if (mounted) setState(() {});
                                    },
                                  )
                                else
                                  AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 220),
                                    child: KeyedSubtree(key: ValueKey(_tabIndex), child: tab),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ───────────────────────────── Header ─────────────────────────────
  String _title(LoyaltyProvider lp, String firstName) {
    switch (_tabIndex) {
      case 1:
        return 'My rewards';
      case 2:
        return 'How it works';
      default:
        final hi = firstName.isEmpty ? 'Hi there' : 'Hi $firstName';
        final filled = lp.filledStepCount;
        final n = lp.stepsRemaining;
        if (lp.availableCredit > 0 && filled == 0) return '$hi, your free credit is ready';
        if (n == 0 && lp.inProgressCount > 0) return '$hi, final step in progress!';
        return '$hi, $n order${n == 1 ? '' : 's'} to go';
    }
  }

  Widget _buildHeader(LoyaltyProvider lp, String firstName, {required bool signedIn}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _GlassBackButton(onTap: () => Navigator.of(context).maybePop()),
            const SizedBox(width: 12),
            const DCPlusLogoBadge(size: 36, showShadow: false),
            const SizedBox(width: 9),
            Text(
              'DrycleanPlus',
              style: _ts(18, FontWeight.w800, Colors.white, letterSpacing: -0.3),
            ),
            const Spacer(),
            if (signedIn)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
                ),
                child: Text('Card ${lp.cardNumber}', style: _ts(12, FontWeight.w700, Colors.white)),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          signedIn ? _title(lp, firstName) : 'Loyalty Card',
          style: _ts(26, FontWeight.w800, Colors.white, height: 1.18, letterSpacing: -0.5),
        ),
      ],
    );
  }

  // ───────────────────────────── Tab 1 · My card ─────────────────────────────
  Widget _buildMyCardTab(LoyaltyProvider lp) {
    final recent = <LoyaltyOrderEntry>[
      ...lp.currentRoundOrders.reversed,
      ...lp.rewardHistory.expand((r) => r.orders.reversed),
    ].take(4).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildProgressCard(lp),
        const SizedBox(height: 12),
        _buildQuickStatsRow(lp),
        const SizedBox(height: 12),
        _buildNextRewardCard(lp),
        if (lp.availableCredit > 0) ...[
          const SizedBox(height: 12),
          _buildCreditReadyBanner(lp),
        ],
        const SizedBox(height: 22),
        Text('Recent orders', style: _ts(17, FontWeight.w800, Colors.white)),
        const SizedBox(height: 10),
        _buildRecentOrders(recent, lp.inProgressOrders),
      ],
    );
  }

  Widget _buildQuickStatsRow(LoyaltyProvider lp) {
    Widget tile(String label, String value, IconData icon, Color accent, Color tint) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF02104C).withValues(alpha: 0.14),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(9)),
                child: Icon(icon, size: 16, color: accent),
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: _ts(16.5, FontWeight.w900, _C.navy)),
              ),
              const SizedBox(height: 1),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: _ts(11, FontWeight.w600, _C.muted)),
            ],
          ),
        ),
      );
    }

    return Row(
      children: [
        tile(
          'Paid stamps',
          '${lp.currentCount} / 5',
          Icons.verified_rounded,
          const Color(0xFF059669),
          const Color(0xFFECFDF5),
        ),
        const SizedBox(width: 9),
        tile(
          'Avg. order',
          lp.currentCount > 0 ? _money(lp.averageOrderSoFar) : '20% back',
          Icons.trending_up_rounded,
          _C.blue,
          _C.skySoft,
        ),
        const SizedBox(width: 9),
        tile(
          'Free credit',
          _money(lp.availableCredit),
          Icons.card_giftcard_rounded,
          const Color(0xFFB45309),
          const Color(0xFFFFF7ED),
        ),
      ],
    );
  }

  /// Flagship Wallet-Style Digital Loyalty Pass (Metallic Sapphire Face + Perforation + Pearl Stamp Deck).
  Widget _buildProgressCard(LoyaltyProvider lp) {
    final count = lp.currentCount.clamp(0, 5);
    final orders = lp.currentRoundOrders;
    final liveStamps = lp.stampLiveOrders;
    final filledSteps = lp.filledStepCount;
    final inProgCount = lp.inProgressCount;
    final displayReward = inProgCount > 0 ? lp.projectedRewardBuilding : lp.nextRewardBuilding;
    final hasCredit = lp.availableCredit > 0;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF020E3B).withValues(alpha: 0.34),
            blurRadius: 26,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Metallic Sapphire-Navy Wallet Pass Face
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF05133B), Color(0xFF0D338E), Color(0xFF1752CC)],
                  stops: [0.0, 0.54, 1.0],
                ),
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _BubblePainter(Colors.white.withValues(alpha: 0.10)),
                      ),
                    ),
                  ),
                  // Diagonal foil highlight
                  Positioned(
                    right: -40,
                    top: -50,
                    child: Transform.rotate(
                      angle: -0.45,
                      child: Container(
                        width: 150,
                        height: 220,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.white.withValues(alpha: 0.0),
                              Colors.white.withValues(alpha: 0.08),
                              Colors.white.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Brand Crest + Card Number
                        Row(
                          children: [
                            const DCPlusLogoBadge(size: 30, showShadow: false),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'DrycleanPlus',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _ts(15, FontWeight.w800, Colors.white, letterSpacing: -0.3),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFD25E).withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFFFFD25E).withValues(alpha: 0.55)),
                              ),
                              child: Text(
                                'VIP PASS',
                                style: _ts(9, FontWeight.w900, const Color(0xFFFFD25E), letterSpacing: 0.6),
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFD25E),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Round ${lp.activeRound}',
                                style: _ts(10.5, FontWeight.w900, _C.navy),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        // Big Stamp Counter + Frosted Gold Reward Meter
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (inProgCount > 0) ...[
                                    Container(
                                      margin: const EdgeInsets.only(bottom: 6),
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF065F46),
                                        borderRadius: BorderRadius.circular(999),
                                        border: Border.all(color: const Color(0xFF34D399).withValues(alpha: 0.6)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 6,
                                            height: 6,
                                            decoration: const BoxDecoration(
                                              color: Color(0xFF6EE7B7),
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            '$inProgCount ACTIVE ORDER${inProgCount == 1 ? '' : 'S'}',
                                            style: _ts(9.5, FontWeight.w800, Colors.white, letterSpacing: 0.4),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ] else
                                    Text(
                                      'CARD •••• ${lp.cardNumber}',
                                      style: _ts(10.5, FontWeight.w700, Colors.white.withValues(alpha: 0.68), letterSpacing: 0.9),
                                    ),
                                  const SizedBox(height: 2),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.baseline,
                                    textBaseline: TextBaseline.alphabetic,
                                    children: [
                                      Text(
                                        '$filledSteps',
                                        style: _ts(34, FontWeight.w900, Colors.white, height: 1.0),
                                      ),
                                      Text(
                                        ' / 5 ',
                                        style: _ts(20, FontWeight.w800, Colors.white.withValues(alpha: 0.72), height: 1.0),
                                      ),
                                      Flexible(
                                        child: Text(
                                          'orders',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: _ts(15, FontWeight.w700, Colors.white.withValues(alpha: 0.85)),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    lp.stepsRemaining == 0 && inProgCount > 0
                                        ? 'All 5 filled · Credit unlocks on delivery'
                                        : '${lp.stepsRemaining} more for your FREE average order',
                                    style: _ts(11.5, FontWeight.w600, const Color(0xFFBFDBFE)),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.11),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: const Color(0xFFFFD25E).withValues(alpha: 0.55)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    inProgCount > 0 ? 'EST. REWARD' : 'REWARD BUILT',
                                    style: _ts(9, FontWeight.w900, const Color(0xFFFFD25E), letterSpacing: 0.6),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _money(displayReward),
                                    style: _ts(22, FontWeight.w900, Colors.white, height: 1.1),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 2. Ticket Perforation Tear Strip
            Container(
              height: 18,
              color: Colors.white,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 18),
                    child: _DashedLine(color: Color(0xFFCBD8EE)),
                  ),
                  Positioned(
                    left: -9,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: const BoxDecoration(
                        color: Color(0xFF1958D8),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  Positioned(
                    right: -9,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: const BoxDecoration(
                        color: Color(0xFF1958D8),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 3. Lower Pearl Stamp Coin Deck
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFFFFF), Color(0xFFF3F7FF)],
                ),
              ),
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, c) {
                      final slot = c.maxWidth / 6;
                      final d = math.min(46.0, slot - 8);
                      final nextIdx = filledSteps;
                      return Stack(
                        alignment: Alignment.topCenter,
                        children: [
                          Positioned(
                            top: (d - 4.5) / 2,
                            left: slot * 0.5,
                            right: slot * 0.5,
                            child: Row(
                              children: [
                                for (int s = 0; s < 5; s++)
                                  Expanded(
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 320),
                                      curve: Curves.easeOutCubic,
                                      height: 4.5,
                                      decoration: BoxDecoration(
                                        color: s < count
                                            ? const Color(0xFF10B981)
                                            : (s < filledSteps
                                                ? const Color(0xFF2563EB)
                                                : const Color(0xFFDCE6F5)),
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (int i = 0; i < 5; i++)
                                Expanded(
                                  child: _StampItem(
                                    step: i + 1,
                                    diameter: d,
                                    entry: i < orders.length ? orders[i] : null,
                                    liveOrder: (i >= orders.length && (i - orders.length) < liveStamps.length)
                                        ? liveStamps[i - orders.length]
                                        : null,
                                    isNext: i == nextIdx,
                                  ),
                                ),
                              Expanded(child: _GiftStamp(diameter: d, readySoon: filledSteps >= 5)),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 15),
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 9, 9, 9),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF4FF),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFD8E5FA)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          inProgCount > 0 ? Icons.bolt_rounded : Icons.verified_rounded,
                          size: 16,
                          color: inProgCount > 0 ? _C.blue : const Color(0xFF059669),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            inProgCount > 0
                                ? '$count paid · $inProgCount order${inProgCount == 1 ? '' : 's'} filling live'
                                : (count == 0
                                    ? 'Every £1 spent adds 20p free credit'
                                    : '${_money(lp.currentTotalPaid)} paid across $count order${count == 1 ? '' : 's'}'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _ts(12, FontWeight.w700, _C.navy),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            if (hasCredit) {
                              setState(() => _tabIndex = 1);
                            } else {
                              Navigator.of(context).pushNamed('/select_services');
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFFFE27A), Color(0xFFFFB81C)],
                              ),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  hasCredit ? 'Use credit' : 'Book now',
                                  style: _ts(11.5, FontWeight.w900, _C.navy),
                                ),
                                const SizedBox(width: 3),
                                const Icon(Icons.arrow_forward_rounded, size: 13, color: _C.navy),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNextRewardCard(LoyaltyProvider lp) {
    final count = lp.currentCount.clamp(0, 5);
    final liveSlots = math.min(lp.inProgressCount, 5 - count);
    final hasLive = lp.inProgressCount > 0;
    final displayReward = hasLive ? lp.projectedRewardBuilding : lp.nextRewardBuilding;
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Next reward so far',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _ts(14, FontWeight.w700, _C.muted),
                      ),
                    ),
                    if (hasLive) ...[
                      const SizedBox(width: 7),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: _C.skySoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text('Live est.', style: _ts(10.5, FontWeight.w800, _C.blue)),
                      ),
                    ],
                  ],
                ),
              ),
              Text(_money(displayReward), style: _ts(28, FontWeight.w900, _C.blue)),
            ],
          ),
          const SizedBox(height: 10),
          _SegmentBar(
            filled: count,
            inProgress: liveSlots,
            fillColor: const Color(0xFF10B981),
            inProgressColor: _C.blue,
            emptyColor: const Color(0xFFE2E8F0),
          ),
          const SizedBox(height: 10),
          if (hasLive) ...[
            Text(
              'Step ${lp.filledStepCount} of 5 filled with Order #${lp.inProgressOrders.first.orderId}. Credit locks in automatically once delivered and paid.',
              style: _ts(12.5, FontWeight.w600, _C.blue, height: 1.4),
            ),
            if (count > 0) const SizedBox(height: 4),
          ],
          if (count > 0 || !hasLive)
            Text(
              count == 0
                  ? 'Place your first order to fill Step 1 instantly — every £1 adds 20p toward your free order.'
                  : '${_money(lp.currentTotalPaid)} confirmed paid. Every £1 adds 20p (avg order ${_money(lp.averageOrderSoFar)}).',
              style: _ts(12.5, FontWeight.w500, _C.muted, height: 1.4),
            ),
        ],
      ),
    );
  }

  Widget _buildCreditReadyBanner(LoyaltyProvider lp) {
    return GestureDetector(
      onTap: () => setState(() => _tabIndex = 1),
      child: _BrandCard(
        gradientColors: const [Color(0xFF061642), Color(0xFF0F3B9E), Color(0xFF075946)],
        bubbleColor: Colors.white,
        bubbleOpacity: 0.10,
        radius: 22,
        borderColor: const Color(0xFFFFD25E).withValues(alpha: 0.60),
        padding: const EdgeInsets.fromLTRB(16, 15, 14, 15),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFE588), Color(0xFFF59E0B)],
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.card_giftcard_rounded, color: _C.navy, size: 23),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('FREE CREDIT READY', style: _ts(10.5, FontWeight.w900, const Color(0xFFFFD25E), letterSpacing: 0.7)),
                  const SizedBox(height: 2),
                  Text(_money(lp.availableCredit), style: _ts(26, FontWeight.w900, Colors.white, height: 1.1)),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFFFE27A), Color(0xFFFFB81C)]),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Redeem', style: _ts(13, FontWeight.w900, _C.navy)),
                  const SizedBox(width: 3),
                  const Icon(Icons.arrow_forward_rounded, size: 15, color: _C.navy),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentOrders(List<LoyaltyOrderEntry> recent, List<LoyaltyLiveOrder> liveOrders) {
    if (recent.isEmpty && liveOrders.isEmpty) {
      return _Panel(
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(color: _C.skySoft, shape: BoxShape.circle),
              child: const Icon(Icons.local_laundry_service_outlined, color: _C.blue, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Place an order to fill Step 1 immediately. Once completed and paid, your 20% credit locks in.',
                style: _ts(13, FontWeight.w500, _C.muted, height: 1.4),
              ),
            ),
          ],
        ),
      );
    }
    return _Panel(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
      child: Column(
        children: [
          for (int i = 0; i < liveOrders.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: _C.skySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.bolt_rounded, color: _C.blue, size: 20),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Order #${liveOrders[i].orderId}', style: _ts(14, FontWeight.w800, _C.ink)),
                        const SizedBox(height: 2),
                        Text(
                          '${_shortDate(liveOrders[i].createdAt)} · In progress · Locks on delivery',
                          style: _ts(11.5, FontWeight.w600, _C.blue),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                    decoration: BoxDecoration(color: _C.skySoft, borderRadius: BorderRadius.circular(999)),
                    child: Text(
                      liveOrders[i].isEstimate && liveOrders[i].amount <= 0
                          ? 'In progress'
                          : _money(liveOrders[i].amount),
                      style: _ts(12.5, FontWeight.w800, _C.blue),
                    ),
                  ),
                ],
              ),
            ),
            if (i < liveOrders.length - 1 || recent.isNotEmpty) const Divider(height: 1, color: _C.line),
          ],
          for (int i = 0; i < recent.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.verified_rounded, color: Color(0xFF059669), size: 19),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Order #${recent[i].orderId}', style: _ts(14, FontWeight.w800, _C.ink)),
                        const SizedBox(height: 2),
                        Text('${_shortDate(recent[i].date)} · Completed & paid', style: _ts(11.5, FontWeight.w500, _C.muted)),
                      ],
                    ),
                  ),
                  Text(_money(recent[i].paidAmount), style: _ts(15, FontWeight.w900, _C.navy)),
                ],
              ),
            ),
            if (i < recent.length - 1) const Divider(height: 1, color: _C.line),
          ],
        ],
      ),
    );
  }

  // ───────────────────────────── Tab 2 · Rewards ─────────────────────────────
  Widget _buildRewardsTab(LoyaltyProvider lp) {
    final hasCredit = lp.availableCredit > 0;
    final latest = lp.rewardHistory.isNotEmpty ? lp.rewardHistory.first : null;
    final count = lp.currentCount.clamp(0, 5);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Available credit
        _BrandCard(
          gradientColors: const [Color(0xFF09235E), Color(0xFF154DB8)],
          bubbleColor: Colors.white,
          bubbleOpacity: 0.12,
          radius: 22,
          borderColor: Colors.white.withValues(alpha: 0.22),
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Available free credit', style: _ts(14, FontWeight.w600, Colors.white70)),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(_money(lp.availableCredit), style: _ts(48, FontWeight.w900, Colors.white, height: 1.1)),
              ),
              const SizedBox(height: 4),
              Text(
                latest != null
                    ? 'From Round ${latest.round} · earned ${_fullDate(latest.unlockedAt)}'
                    : 'Complete 5 paid orders to unlock your first credit',
                style: _ts(12.5, FontWeight.w500, Colors.white70),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: hasCredit
                      ? () {
                          lp.setUseCreditInCheckout(true);
                          Navigator.of(context).pushNamed('/service_selection');
                        }
                      : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: _C.lime,
                    foregroundColor: _C.green,
                    disabledBackgroundColor: Colors.white.withValues(alpha: 0.14),
                    disabledForegroundColor: Colors.white54,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text(
                    hasCredit ? 'Use credit on your next order' : 'No credit available yet',
                    textAlign: TextAlign.center,
                    style: _ts(14.5, FontWeight.w800, hasCredit ? _C.green : Colors.white54),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Current round
        _BrandCard(
          gradientColors: const [Color(0xFFFFFFFF), Color(0xFFEAF3FF)],
          bubbleColor: _C.blue,
          bubbleOpacity: 0.08,
          radius: 22,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Round ${lp.activeRound} reward', style: _ts(16, FontWeight.w800, _C.navy)),
                        const SizedBox(height: 2),
                        Text(
                          '${lp.filledStepCount} of 5 orders · ${lp.stepsRemaining} to go',
                          style: _ts(12.5, FontWeight.w600, _C.muted),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _money(lp.inProgressCount > 0 ? lp.projectedRewardBuilding : lp.nextRewardBuilding),
                    style: _ts(26, FontWeight.w900, _C.blue),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _SegmentBar(
                filled: count,
                inProgress: math.min(lp.inProgressCount, 5 - count),
                fillColor: const Color(0xFF10B981),
                inProgressColor: _C.blue,
                emptyColor: const Color(0xFFDCE7F7),
              ),
              const SizedBox(height: 10),
              Text(
                'Unlocks when order 5 is completed and paid. Every placed order fills its step immediately.',
                style: _ts(12, FontWeight.w500, _C.muted, height: 1.4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),

        Text('Reward history', style: _ts(17, FontWeight.w800, Colors.white)),
        const SizedBox(height: 10),
        if (lp.rewardHistory.isEmpty)
          _Panel(
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(color: _C.skySoft, shape: BoxShape.circle),
                  child: const Icon(Icons.history_rounded, color: _C.blue, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Finish a round of 5 orders and your free credit is added here automatically.',
                    style: _ts(13, FontWeight.w500, _C.muted, height: 1.4),
                  ),
                ),
              ],
            ),
          )
        else
          for (int i = 0; i < lp.rewardHistory.length; i++)
            _buildHistoryTile(lp.rewardHistory[i], showUnused: i == 0 && hasCredit),
      ],
    );
  }

  Widget _buildHistoryTile(LoyaltyRewardRecord rec, {required bool showUnused}) {
    final expanded = _expandedRounds.contains(rec.round);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Round ${rec.round} reward', style: _ts(15, FontWeight.w800, _C.navy)),
                      const SizedBox(height: 2),
                      Text(
                        '${_shortDate(rec.unlockedAt)} · 5 orders · ${_money(rec.totalSpent)} paid',
                        style: _ts(12, FontWeight.w500, _C.muted),
                      ),
                      if (showUnused) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(color: _C.limeSoft, borderRadius: BorderRadius.circular(999)),
                          child: Text('Not used yet', style: _ts(10.5, FontWeight.w700, _C.green)),
                        ),
                      ],
                    ],
                  ),
                ),
                Text('+${_money(rec.creditEarned)}', style: _ts(18, FontWeight.w900, const Color(0xFF16A34A))),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => setState(() {
                if (expanded) {
                  _expandedRounds.remove(rec.round);
                } else {
                  _expandedRounds.add(rec.round);
                }
              }),
              style: OutlinedButton.styleFrom(
                foregroundColor: _C.blue,
                side: const BorderSide(color: _C.blue, width: 1.3),
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
              ),
              child: Text(expanded ? 'Hide the 5 orders' : 'Show the 5 orders', style: _ts(13.5, FontWeight.w700, _C.blue)),
            ),
            if (expanded) ...[
              const SizedBox(height: 10),
              for (final o in rec.orders)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(child: Text('#${o.orderId} · ${_shortDate(o.date)}', style: _ts(13, FontWeight.w500, _C.muted))),
                      Text(_money(o.paidAmount), style: _ts(13, FontWeight.w800, _C.ink)),
                    ],
                  ),
                ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(color: _C.skySoft, borderRadius: BorderRadius.circular(10)),
                child: Row(
                  children: [
                    Expanded(child: Text('${_money(rec.totalSpent)} ÷ 5', style: _ts(13, FontWeight.w700, _C.navy))),
                    Text(_money(rec.creditEarned), style: _ts(15, FontWeight.w900, _C.blue)),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ───────────────────────────── Tab 3 · How it works ─────────────────────────────
  Widget _buildHowItWorksTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Panel(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
          child: Column(
            children: [
              _guideStep(1, 'Order as usual', 'Each completed and paid order is added to your card automatically.'),
              const Divider(height: 24, color: _C.line),
              _guideStep(2, 'Reach 5 orders', 'Watch your progress and reward grow in the app.'),
              const Divider(height: 24, color: _C.line),
              _guideStep(3, 'Get free credit', 'You receive the average value of those 5 orders. Then a new round starts.', lime: true),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _BrandCard(
          gradientColors: const [Color(0xFFFFFFFF), Color(0xFFEAF3FF)],
          bubbleColor: _C.blue,
          bubbleOpacity: 0.08,
          radius: 20,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            children: [
              Text('Example', style: _ts(12.5, FontWeight.w800, _C.blue)),
              const SizedBox(height: 4),
              Text('You spend £150.00 across 5 orders', style: _ts(14, FontWeight.w600, _C.navy)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 10),
                decoration: BoxDecoration(
                  color: _C.skySoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Text('£150 ÷ 5 = £30', style: _ts(24, FontWeight.w900, _C.blue)),
              ),
              const SizedBox(height: 10),
              Text('£30.00 free cleaning credit', style: _ts(13.5, FontWeight.w800, const Color(0xFF16A34A))),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _Panel(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('What counts', style: _ts(16, FontWeight.w800, _C.navy)),
              const SizedBox(height: 14),
              _ruleRow(true, 'Orders that are both completed and paid'),
              const SizedBox(height: 11),
              _ruleRow(true, 'The amount you pay yourself'),
              const SizedBox(height: 11),
              _ruleRow(false, 'Cancelled or refunded orders do not count'),
              const SizedBox(height: 11),
              _ruleRow(false, 'Any part paid with free credit does not count'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _guideStep(int n, String title, String sub, {bool lime = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(color: lime ? _C.lime : _C.blue, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Text('$n', style: _ts(14, FontWeight.w800, lime ? _C.green : Colors.white)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: _ts(15, FontWeight.w800, _C.navy)),
              const SizedBox(height: 2),
              Text(sub, style: _ts(12.5, FontWeight.w500, _C.muted, height: 1.45)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _ruleRow(bool ok, String text) {
    return Row(
      children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(color: ok ? _C.lime : const Color(0xFFE3EAF2), shape: BoxShape.circle),
          child: Icon(ok ? Icons.check_rounded : Icons.close_rounded, size: 14, color: ok ? Colors.white : _C.muted),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: _ts(13.5, FontWeight.w600, _C.ink))),
      ],
    );
  }

  // ───────────────────────────── Bottom bar ─────────────────────────────
  Widget _buildBottomBar(LoyaltyProvider lp) {
    final items = <(IconData, IconData, String)>[
      (Icons.credit_card_outlined, Icons.credit_card_rounded, 'My card'),
      (Icons.card_giftcard_outlined, Icons.card_giftcard_rounded, 'Rewards'),
      (Icons.help_outline_rounded, Icons.help_rounded, 'How it works'),
    ];
    final hasCredit = lp.availableCredit > 0;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: const Border(top: BorderSide(color: Color(0xFFE3ECFB), width: 1)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF02104C).withValues(alpha: 0.16),
            blurRadius: 20,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(
            children: [
              for (int i = 0; i < items.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _tabIndex = i);
                    },
                    child: Center(
                      heightFactor: 1,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                        decoration: BoxDecoration(
                          color: _tabIndex == i ? _C.skySoft : Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                          border: _tabIndex == i
                              ? Border.all(color: const Color(0xFFBFDBFE))
                              : Border.all(color: Colors.transparent),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Icon(
                                  _tabIndex == i ? items[i].$2 : items[i].$1,
                                  size: 22,
                                  color: _tabIndex == i ? _C.blue : _C.muted,
                                ),
                                if (i == 1 && hasCredit)
                                  Positioned(
                                    right: -4,
                                    top: -3,
                                    child: Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF10B981),
                                        shape: BoxShape.circle,
                                        border: Border.all(color: Colors.white, width: 1.4),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              items[i].$3,
                              maxLines: 1,
                              style: _ts(
                                11,
                                _tabIndex == i ? FontWeight.w800 : FontWeight.w600,
                                _tabIndex == i ? _C.blue : _C.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Full-screen "Reward unlocked!" page
// ─────────────────────────────────────────────────────────────────────────────
class _RewardUnlockedPage extends StatelessWidget {
  final LoyaltyRewardRecord reward;
  final VoidCallback onSeeRewards;
  final VoidCallback onBack;
  const _RewardUnlockedPage({required this.reward, required this.onSeeRewards, required this.onBack});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onBack();
      },
      child: Theme(
        data: ThemeData(useMaterial3: true, brightness: Brightness.dark),
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: Scaffold(
            backgroundColor: const Color(0xFF09235E),
            body: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF1553D6), Color(0xFF0B1F5B)],
                ),
              ),
              child: Stack(
                children: [
                  const Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _ConfettiPainter()))),
                  SafeArea(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                          child: Column(
                            children: [
                              Expanded(
                                child: SingleChildScrollView(
                                  physics: const BouncingScrollPhysics(),
                                  child: Column(
                                    children: [
                                      const SizedBox(height: 32),
                                      TweenAnimationBuilder<double>(
                                        tween: Tween(begin: 0.6, end: 1.0),
                                        duration: const Duration(milliseconds: 800),
                                        curve: Curves.elasticOut,
                                        builder: (_, v, child) => Transform.scale(scale: v, child: child),
                                        child: Container(
                                          width: 88,
                                          height: 88,
                                          decoration: BoxDecoration(
                                            color: _C.blue,
                                            shape: BoxShape.circle,
                                            border: Border.all(color: Colors.white, width: 3),
                                          ),
                                          child: const Icon(Icons.card_giftcard_rounded, color: Colors.white, size: 44),
                                        ),
                                      ),
                                      const SizedBox(height: 18),
                                      Text('Reward unlocked!', style: _ts(22, FontWeight.w700, Colors.white)),
                                      const SizedBox(height: 2),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          _money(reward.creditEarned),
                                          style: _ts(68, FontWeight.w900, _C.lime, height: 1.1),
                                        ),
                                      ),
                                      Text('free cleaning credit', style: _ts(15, FontWeight.w500, Colors.white70)),
                                      const SizedBox(height: 22),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text('Your 5 orders', style: _ts(13, FontWeight.w700, _C.muted)),
                                            const SizedBox(height: 8),
                                            for (final o in reward.orders)
                                              Padding(
                                                padding: const EdgeInsets.symmetric(vertical: 5),
                                                child: Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        '#${o.orderId} · ${_shortDate(o.date)}',
                                                        overflow: TextOverflow.ellipsis,
                                                        style: _ts(14, FontWeight.w500, _C.ink),
                                                      ),
                                                    ),
                                                    Text(_money(o.paidAmount), style: _ts(14, FontWeight.w700, _C.ink)),
                                                  ],
                                                ),
                                              ),
                                            const SizedBox(height: 8),
                                            const _DashedLine(color: Color(0xFFB8C4D0)),
                                            const SizedBox(height: 10),
                                            Row(
                                              children: [
                                                Expanded(child: Text('Total paid', style: _ts(14, FontWeight.w800, _C.ink))),
                                                Text(_money(reward.totalSpent), style: _ts(15, FontWeight.w900, _C.ink)),
                                              ],
                                            ),
                                            const SizedBox(height: 12),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                                              decoration: BoxDecoration(color: _C.skySoft, borderRadius: BorderRadius.circular(10)),
                                              child: Row(
                                                children: [
                                                  Expanded(child: Text('${_money(reward.totalSpent)} ÷ 5', style: _ts(14, FontWeight.w700, _C.navy))),
                                                  Text(_money(reward.creditEarned), style: _ts(17, FontWeight.w900, _C.blue)),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                    ],
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: double.infinity,
                                height: 54,
                                child: FilledButton(
                                  onPressed: onSeeRewards,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: _C.lime,
                                    foregroundColor: _C.green,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                                  ),
                                  child: Text('See my rewards', style: _ts(16, FontWeight.w800, _C.green)),
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextButton(
                                onPressed: onBack,
                                child: Text('Back to my card', style: _ts(14, FontWeight.w600, Colors.white)),
                              ),
                            ],
                          ),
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
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Reusable building blocks
// ─────────────────────────────────────────────────────────────────────────────

class _GlassBackButton extends StatelessWidget {
  final VoidCallback onTap;
  const _GlassBackButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.28), width: 1.5),
        ),
        child: const Center(
          child: Icon(Icons.arrow_back_ios_new_rounded, size: 17, color: Colors.white),
        ),
      ),
    );
  }
}

/// White rounded surface used for list/info blocks.
class _Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const _Panel({required this.child, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF02104C).withValues(alpha: 0.16),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Gradient card with soft soap-bubble rings matching DrycleanPlus artwork.
class _BrandCard extends StatelessWidget {
  final List<Color> gradientColors;
  final Color bubbleColor;
  final double bubbleOpacity;
  final Color? borderColor;
  final double radius;
  final EdgeInsets padding;
  final Widget child;

  const _BrandCard({
    required this.gradientColors,
    required this.bubbleColor,
    required this.child,
    this.bubbleOpacity = 0.2,
    this.borderColor,
    this.radius = 22,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        borderRadius: BorderRadius.circular(radius),
        border: borderColor != null ? Border.all(color: borderColor!, width: 1.2) : null,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF02104C).withValues(alpha: 0.22),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _BubblePainter(bubbleColor.withValues(alpha: bubbleOpacity))),
              ),
            ),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  final Color color;
  const _BubblePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = color;
    final w = size.width, h = size.height, r = math.min(w, h);
    canvas.drawCircle(Offset(w * 0.92, h * 0.06), r * 0.30, p);
    canvas.drawCircle(Offset(w * 0.04, h * 0.96), r * 0.24, p);
    canvas.drawCircle(Offset(w * 0.66, h * 1.0), r * 0.10, p);
    canvas.drawCircle(Offset(w * 0.30, h * 0.0), r * 0.07, p);
  }

  @override
  bool shouldRepaint(covariant _BubblePainter old) => old.color != color;
}

/// 5-segment progress bar.
class _SegmentBar extends StatelessWidget {
  final int filled;
  final int inProgress;
  final Color fillColor;
  final Color inProgressColor;
  final Color emptyColor;
  const _SegmentBar({
    required this.filled,
    this.inProgress = 0,
    required this.fillColor,
    this.inProgressColor = const Color(0xFF93C5FD),
    required this.emptyColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (int i = 0; i < 5; i++)
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 350),
              height: 8,
              margin: EdgeInsets.only(right: i < 4 ? 5 : 0),
              decoration: BoxDecoration(
                color: i < filled
                    ? fillColor
                    : (i < filled + inProgress ? inProgressColor : emptyColor),
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
      ],
    );
  }
}

/// One stamp: done (emerald check + paid amount), live active (filled royal blue + amount), next (dashed), or upcoming.
class _StampItem extends StatelessWidget {
  final int step;
  final double diameter;
  final LoyaltyOrderEntry? entry;
  final LoyaltyLiveOrder? liveOrder;
  final bool isNext;
  const _StampItem({
    required this.step,
    required this.diameter,
    required this.entry,
    this.liveOrder,
    required this.isNext,
  });

  @override
  Widget build(BuildContext context) {
    final done = entry != null;
    final active = !done && liveOrder != null;
    final filled = done || active;
    final d = diameter;

    Widget circle;
    if (done) {
      circle = Container(
        width: d,
        height: d,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF10B981), Color(0xFF059669)],
          ),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2.4),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF059669).withValues(alpha: 0.30),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Icon(Icons.check_rounded, size: d * 0.46, color: Colors.white),
      );
    } else if (active) {
      circle = Container(
        width: d,
        height: d,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF3B82F6), _C.blue],
          ),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2.4),
          boxShadow: [
            BoxShadow(
              color: _C.blue.withValues(alpha: 0.34),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Icon(Icons.check_rounded, size: d * 0.46, color: Colors.white),
      );
    } else {
      circle = CustomPaint(
        painter: _DashedCirclePainter(
          color: isNext ? _C.blue : const Color(0xFFCBD5E1),
          fill: isNext ? _C.skySoft : Colors.white,
          width: isNext ? 2.2 : 1.6,
        ),
        child: SizedBox(
          width: d,
          height: d,
          child: Center(
            child: Text(
              '$step',
              style: _ts(d * 0.35, FontWeight.w800, isNext ? _C.blue : _C.muted.withValues(alpha: 0.60)),
            ),
          ),
        ),
      );
    }

    final String caption;
    if (done) {
      caption = _money(entry!.paidAmount);
    } else if (active) {
      caption = (liveOrder!.amount <= 0)
          ? 'Active'
          : _money(liveOrder!.amount);
    } else if (isNext) {
      caption = 'Next';
    } else {
      caption = 'Step $step';
    }

    final badgeWidget = SizedBox(
      width: d,
      height: d,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          circle,
          if (filled)
            Positioned(
              left: -2,
              top: -2,
              child: Container(
                width: 17,
                height: 17,
                decoration: BoxDecoration(
                  color: done ? _C.navy : const Color(0xFF10B981),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                alignment: Alignment.center,
                child: Text('$step', style: _ts(9, FontWeight.w900, Colors.white, height: 1)),
              ),
            ),
        ],
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TweenAnimationBuilder<double>(
          key: ValueKey('stamp-$step-$done-$active'),
          tween: Tween(begin: filled ? 0.84 : 1.0, end: 1.0),
          duration: const Duration(milliseconds: 360),
          curve: Curves.easeOutBack,
          builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
          child: badgeWidget,
        ),
        const SizedBox(height: 7),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            caption,
            style: _ts(
              10.5,
              filled ? FontWeight.w800 : FontWeight.w700,
              done
                  ? const Color(0xFF047857)
                  : (active
                      ? _C.blue
                      : (isNext ? _C.navy : _C.muted.withValues(alpha: 0.55))),
            ),
          ),
        ),
      ],
    );
  }
}

/// The 24K Gold FREE gift medallion at the end of the stamp row.
class _GiftStamp extends StatelessWidget {
  final double diameter;
  final bool readySoon;
  const _GiftStamp({required this.diameter, this.readySoon = false});

  @override
  Widget build(BuildContext context) {
    final d = diameter;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: d,
          height: d,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: d,
                height: d,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: readySoon
                        ? const [Color(0xFF34D399), Color(0xFF059669)]
                        : const [Color(0xFFFFE68A), Color(0xFFF59E0B)],
                  ),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.4),
                  boxShadow: [
                    BoxShadow(
                      color: (readySoon ? const Color(0xFF059669) : const Color(0xFFF59E0B)).withValues(alpha: 0.36),
                      blurRadius: 11,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.card_giftcard_rounded,
                  size: d * 0.48,
                  color: readySoon ? Colors.white : _C.navy,
                ),
              ),
              Positioned(
                right: -2,
                top: -2,
                child: Container(
                  width: 17,
                  height: 17,
                  decoration: BoxDecoration(
                    color: readySoon ? const Color(0xFFF59E0B) : _C.navy,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: 10,
                    color: readySoon ? Colors.white : const Color(0xFFFFD25E),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 7),
        Text(
          'FREE',
          style: _ts(10.5, FontWeight.w900, readySoon ? const Color(0xFF047857) : const Color(0xFFB45309)),
        ),
      ],
    );
  }
}

class _DashedCirclePainter extends CustomPainter {
  final Color color;
  final Color fill;
  final double width;
  const _DashedCirclePainter({required this.color, required this.fill, required this.width});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawCircle(rect.center, size.shortestSide / 2, Paint()..color = fill);

    final path = Path()..addOval(rect.deflate(width / 2));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = color;
    const dash = 4.5, gap = 3.5;
    for (final metric in path.computeMetrics()) {
      double dist = 0;
      while (dist < metric.length) {
        final end = math.min(dist + dash, metric.length);
        canvas.drawPath(metric.extractPath(dist, end), paint);
        dist += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCirclePainter old) =>
      old.color != color || old.fill != fill || old.width != width;
}

class _DashedLine extends StatelessWidget {
  final Color color;
  const _DashedLine({required this.color});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, c) {
        final n = (c.maxWidth / 8).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(n, (_) => Container(width: 4, height: 1.4, color: color)),
        );
      },
    );
  }
}

/// Soft outlined circles + little dashes behind the "Reward unlocked!" page.
class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;

    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = Colors.white.withValues(alpha: 0.14);
    canvas.drawCircle(Offset(w * 0.08, h * 0.10), w * 0.12, ring);
    canvas.drawCircle(Offset(w * 0.93, h * 0.20), w * 0.09, ring);
    canvas.drawCircle(Offset(w * 0.12, h * 0.46), w * 0.05, ring);
    canvas.drawCircle(Offset(w * 0.90, h * 0.55), w * 0.14, ring);

    final dashes = <(double, double, double, bool)>[
      (0.22, 0.07, -0.7, true),
      (0.74, 0.06, 0.8, false),
      (0.84, 0.11, -0.3, true),
      (0.14, 0.17, 0.6, false),
      (0.30, 0.13, 0.2, false),
      (0.66, 0.14, -0.9, true),
      (0.90, 0.30, 0.5, false),
      (0.08, 0.30, -0.5, true),
    ];
    for (final (dx, dy, angle, isLime) in dashes) {
      final paint = Paint()
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..color = isLime ? _C.lime : Colors.white.withValues(alpha: 0.7);
      final c = Offset(w * dx, h * dy);
      final v = Offset(math.cos(angle), math.sin(angle)) * 8;
      canvas.drawLine(c - v, c + v, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => false;
}
