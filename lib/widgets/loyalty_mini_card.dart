import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../providers/loyalty_provider.dart';
import '../screens/loyalty_screen.dart';
import '../widgets/app_ui.dart';
import '../widgets/dc_plus_logo_badge.dart';
import '../widgets/sign_in_prompt.dart';

/// Home-screen DrycleanPlus Digital Loyalty Pass hint card.
/// Hydrates synchronously in 0ms from pre-warmed cache and updates live per order.
class LoyaltyMiniCard extends StatelessWidget {
  const LoyaltyMiniCard({super.key});

  static const _navy = Color(0xFF081B4D);
  static const _blue = Color(0xFF1553D6);
  static const _blueBright = Color(0xFF2563EB);
  static const _skySoft = Color(0xFFEAF2FF);
  static const _emerald = Color(0xFF059669);
  static const _emeraldBright = Color(0xFF10B981);
  static const _gold = Color(0xFFFFD25E);
  static const _goldDeep = Color(0xFFD97706);
  static const _goldText = Color(0xFF7A5200);
  static const _muted = Color(0xFF566898);
  static const _trackEmpty = Color(0xFFD9E4F7);

  static TextStyle _ts(
    double size,
    FontWeight w,
    Color c, {
    double? height,
    double? ls,
    bool tabular = false,
  }) =>
      GoogleFonts.plusJakartaSans(
        fontSize: size,
        fontWeight: w,
        color: c,
        height: height,
        letterSpacing: ls,
        fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
      );

  static String _money(double v) => '£${v.toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      initialData: FirebaseAuth.instance.currentUser,
      builder: (context, authSnap) {
        final user = authSnap.data ?? FirebaseAuth.instance.currentUser;
        if (!isAuthenticatedCustomer(user)) {
          return const SizedBox.shrink();
        }

        return Consumer<LoyaltyProvider>(
          builder: (context, lp, _) {
            final bool hasCredit = lp.availableCredit > 0;
            final int count = lp.currentCount.clamp(0, 5);
            final int filledSteps = lp.filledStepCount;

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.selectionClick();
                Navigator.of(context).push(
                  smoothRoute(
                    LoyaltyScreen(initialTab: hasCredit ? 1 : 0),
                    name: '/loyalty',
                  ),
                );
              },
              child: MediaQuery.withClampedTextScaling(
                minScaleFactor: 0.9,
                maxScaleFactor: 1.12,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  child: hasCredit
                      ? _creditUnlockedPass(lp, filledSteps)
                      : _stampPassCard(lp, count, filledSteps),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ───────────────────── State 1: Free Credit Ready Pass ─────────────────────
  Widget _creditUnlockedPass(LoyaltyProvider lp, int filledSteps) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF061642), Color(0xFF0F3B9E), Color(0xFF075946)],
          stops: [0.0, 0.55, 1.0],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _gold.withValues(alpha: 0.65), width: 1.4),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF020D35).withValues(alpha: 0.32),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(child: CustomPaint(painter: _PassFoilPainter(light: true))),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 14, 14, 14),
              child: Row(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(color: _gold.withValues(alpha: 0.45)),
                        ),
                        child: const DCPlusLogoBadge(size: 36, showShadow: false),
                      ),
                      Positioned(
                        right: -4,
                        bottom: -4,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFFFE58F), Color(0xFFF59E0B)],
                            ),
                            shape: BoxShape.circle,
                            border: Border.all(color: _navy, width: 1.8),
                          ),
                          child: const Icon(Icons.card_giftcard_rounded, size: 11, color: _navy),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                'FREE CREDIT READY',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _ts(10, FontWeight.w900, _gold, ls: 0.6),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '#${lp.cardNumber}',
                                style: _ts(9.5, FontWeight.w700, Colors.white.withValues(alpha: 0.88), tabular: true),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  _money(lp.availableCredit),
                                  style: _ts(24, FontWeight.w900, Colors.white, height: 1.1, tabular: true),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                '$filledSteps/5 · Round ${lp.activeRound}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _ts(11.5, FontWeight.w600, Colors.white.withValues(alpha: 0.80)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 9, 10, 9),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFFFE27A), Color(0xFFFFB81C)],
                      ),
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.22),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Use', style: _ts(13, FontWeight.w900, _navy)),
                        const SizedBox(width: 2),
                        const Icon(Icons.arrow_forward_rounded, size: 15, color: _navy),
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

  // ───────────────────── State 2: Stamp Progress Pass ─────────────────────
  Widget _stampPassCard(LoyaltyProvider lp, int count, int filledSteps) {
    final int inProg = lp.inProgressCount;
    final int stepsLeft = lp.stepsRemaining;
    final double displayReward = inProg > 0 ? lp.projectedRewardBuilding : lp.nextRewardBuilding;

    final String headline;
    if (inProg > 0) {
      headline = stepsLeft == 0
          ? 'All 5 steps filled · Unlocks on delivery'
          : '$filledSteps of 5 steps filled · $stepsLeft left';
    } else if (count == 0) {
      headline = '5 orders = Average order FREE';
    } else {
      headline = '$count of 5 completed · ${lp.ordersRemaining} to go';
    }

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFFFF), Color(0xFFF6FAFF), Color(0xFFEBF3FF)],
          stops: [0.0, 0.6, 1.0],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: filledSteps > 0 ? const Color(0xFFFFE29A) : Colors.white.withValues(alpha: 0.96),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF031242).withValues(alpha: 0.22),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(child: CustomPaint(painter: _PassFoilPainter(light: false))),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 13, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top Pass Header
                  Row(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3.5),
                            decoration: BoxDecoration(
                              color: _skySoft,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: const Color(0xFFD2E2FC)),
                            ),
                            child: const DCPlusLogoBadge(size: 33, showShadow: false),
                          ),
                          if (inProg > 0)
                            Positioned(
                              right: -2,
                              top: -2,
                              child: Container(
                                width: 11,
                                height: 11,
                                decoration: BoxDecoration(
                                  color: _emeraldBright,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 1.8),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    'LOYALTY CARD',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: _ts(9.5, FontWeight.w900, _blue, ls: 0.5),
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFF4CE),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: const Color(0xFFF6C744)),
                                  ),
                                  child: Text(
                                    'Round ${lp.activeRound}',
                                    maxLines: 1,
                                    style: _ts(9, FontWeight.w800, _goldText),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              headline,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _ts(13, FontWeight.w800, _navy, ls: -0.2),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (displayReward > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: inProg > 0 ? _navy : const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: inProg > 0
                                  ? _gold.withValues(alpha: 0.55)
                                  : const Color(0xFFA7F3D0),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _money(displayReward),
                                style: _ts(
                                  14,
                                  FontWeight.w900,
                                  inProg > 0 ? _gold : _emerald,
                                  height: 1.05,
                                  tabular: true,
                                ),
                              ),
                              Text(
                                inProg > 0 ? 'est. free' : 'built',
                                style: _ts(
                                  9,
                                  FontWeight.w700,
                                  inProg > 0 ? Colors.white.withValues(alpha: 0.8) : _muted,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          decoration: BoxDecoration(
                            color: inProg > 0 ? _skySoft : const Color(0xFFFFF6D8),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: inProg > 0 ? const Color(0xFFBFDBFE) : const Color(0xFFF5C84B),
                            ),
                          ),
                          child: Text(
                            inProg > 0 ? '$filledSteps/5 live' : '20% BACK',
                            style: _ts(
                              10,
                              FontWeight.w900,
                              inProg > 0 ? _blue : _goldText,
                              ls: 0.2,
                            ),
                          ),
                        ),
                      const SizedBox(width: 3),
                      const Icon(Icons.chevron_right_rounded, size: 20, color: _muted),
                    ],
                  ),
                  const SizedBox(height: 11),
                  // Recessed 5-Coin + 24K Gold FREE Medallion Dock (responsive width)
                  Container(
                    padding: const EdgeInsets.fromLTRB(9, 8, 8, 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F6FF),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFD8E5FA)),
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        // Reserve ~64px for the FREE pill + ~40px minimum connector space
                        final double coinSize =
                            ((constraints.maxWidth - 104) / 5).clamp(21.0, 27.0);
                        return Row(
                          children: [
                            for (int i = 0; i < 5; i++) ...[
                              _stampCoin(
                                step: i + 1,
                                size: coinSize,
                                done: i < count,
                                active: i >= count && i < filledSteps,
                                next: i == filledSteps,
                              ),
                              Expanded(
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeOutCubic,
                                  height: 3.5,
                                  margin: const EdgeInsets.symmetric(horizontal: 2),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    color: i < count
                                        ? _emeraldBright
                                        : (i < filledSteps ? _blueBright : _trackEmpty),
                                  ),
                                ),
                              ),
                            ],
                            _goldFreePill(readySoon: filledSteps >= 5),
                          ],
                        );
                      },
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

  Widget _stampCoin({
    required int step,
    required double size,
    required bool done,
    required bool active,
    required bool next,
  }) {
    final bool filled = done || active;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutBack,
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: done
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_emeraldBright, _emerald],
              )
            : (active
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF3B82F6), _blue],
                  )
                : null),
        color: filled ? null : Colors.white,
        border: filled
            ? Border.all(color: Colors.white, width: 1.7)
            : Border.all(
                color: next ? _blueBright : const Color(0xFFCBD8EF),
                width: next ? 1.8 : 1.2,
              ),
        boxShadow: active
            ? [
                BoxShadow(
                  color: _blueBright.withValues(alpha: 0.35),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : (done
                ? [
                    BoxShadow(
                      color: _emerald.withValues(alpha: 0.28),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null),
      ),
      alignment: Alignment.center,
      child: filled
          ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
          : Text(
              '$step',
              style: _ts(
                10.5,
                FontWeight.w800,
                next ? _blue : _muted.withValues(alpha: 0.65),
                height: 1,
                tabular: true,
              ),
            ),
    );
  }

  Widget _goldFreePill({required bool readySoon}) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5.5),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: readySoon
              ? const [Color(0xFF34D399), Color(0xFF059669)]
              : const [Color(0xFFFFE588), Color(0xFFF59E0B)],
        ),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: readySoon ? Colors.white : _goldDeep.withValues(alpha: 0.45),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: (readySoon ? _emerald : const Color(0xFFF59E0B)).withValues(alpha: 0.30),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.card_giftcard_rounded,
            size: 13,
            color: readySoon ? Colors.white : _navy,
          ),
          const SizedBox(width: 3.5),
          Text(
            'FREE',
            style: _ts(
              10,
              FontWeight.w900,
              readySoon ? Colors.white : _navy,
              ls: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// Subtle wallet-pass diagonal sheen & watermark arcs.
class _PassFoilPainter extends CustomPainter {
  final bool light;
  const _PassFoilPainter({required this.light});

  @override
  void paint(Canvas canvas, Size size) {
    final sheen = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.0),
          Colors.white.withValues(alpha: light ? 0.07 : 0.45),
          Colors.white.withValues(alpha: 0.0),
        ],
        stops: const [0.32, 0.5, 0.68],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, sheen);

    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = light
          ? Colors.white.withValues(alpha: 0.10)
          : const Color(0xFF1553D6).withValues(alpha: 0.055);
    canvas.drawCircle(Offset(size.width - 14, -10), 56, ring);
    canvas.drawCircle(Offset(size.width - 14, -10), 34, ring);
  }

  @override
  bool shouldRepaint(covariant _PassFoilPainter oldDelegate) => oldDelegate.light != light;
}
