import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../providers/loyalty_provider.dart';
import '../screens/loyalty_screen.dart';
import '../widgets/app_ui.dart';
import '../widgets/sign_in_prompt.dart';

/// Home-screen Loyalty Pass card with 0ms instant hydration and real-time
/// connected per-order stamp progression.
class LoyaltyMiniCard extends StatelessWidget {
  const LoyaltyMiniCard({super.key});

  static const _navy = Color(0xFF091B52);
  static const _blue = Color(0xFF1553D6);
  static const _blueBright = Color(0xFF2563EB);
  static const _skySoft = Color(0xFFEAF2FF);
  static const _trayBg = Color(0xFFF3F7FF);
  static const _trayLine = Color(0xFFDCE7FA);
  static const _emerald = Color(0xFF059669);
  static const _emeraldBright = Color(0xFF10B981);
  static const _greenDeep = Color(0xFF064E3B);
  static const _lime = Color(0xFF84E14E);
  static const _muted = Color(0xFF566898);
  static const _trackEmpty = Color(0xFFDCE6F7);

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
              child: Container(
                margin: const EdgeInsets.only(bottom: 14),
                child: hasCredit
                    ? _creditCard(lp, filledSteps)
                    : _buildingCard(lp, count, filledSteps),
              ),
            );
          },
        );
      },
    );
  }

  // ───────────────────────── Has free credit ready ─────────────────────────
  Widget _creditCard(LoyaltyProvider lp, int filledSteps) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF071B4D), Color(0xFF103FA4), Color(0xFF08634B)],
          stops: [0.0, 0.56, 1.0],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.28), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF020E38).withValues(alpha: 0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned(right: -24, top: -30, child: _ring(100, 0.14)),
            Positioned(left: -18, bottom: -28, child: _ring(68, 0.09)),
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 14, 14, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFFA7F56E), _lime],
                          ),
                          borderRadius: BorderRadius.circular(15),
                          boxShadow: [
                            BoxShadow(
                              color: _lime.withValues(alpha: 0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(Icons.card_giftcard_rounded, size: 24, color: _greenDeep),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'FREE CREDIT READY',
                                  style: _ts(10.5, FontWeight.w800, const Color(0xFFA7F3D0), ls: 0.7),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'Pass ${lp.cardNumber}',
                                    style: _ts(9.5, FontWeight.w700, Colors.white.withValues(alpha: 0.85)),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  _money(lp.availableCredit),
                                  style: _ts(24, FontWeight.w900, Colors.white, height: 1.1, tabular: true),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    '$filledSteps/5 · Round ${lp.activeRound}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: _ts(11.5, FontWeight.w600, Colors.white.withValues(alpha: 0.78)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.fromLTRB(15, 9, 11, 9),
                        decoration: BoxDecoration(
                          color: _lime,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.18),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('Use', style: _ts(13, FontWeight.w800, _greenDeep)),
                            const SizedBox(width: 2),
                            const Icon(Icons.chevron_right_rounded, size: 17, color: _greenDeep),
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
    );
  }

  // ───────────────────────── Building / Active Pass ─────────────────────────
  Widget _buildingCard(LoyaltyProvider lp, int count, int filledSteps) {
    final int inProg = lp.inProgressCount;
    final int stepsLeft = lp.stepsRemaining;
    final double displayReward = inProg > 0 ? lp.projectedRewardBuilding : lp.nextRewardBuilding;

    final String subtitle;
    if (inProg > 0) {
      subtitle = stepsLeft == 0
          ? 'All 5 steps filled · Credit unlocks on delivery'
          : '$filledSteps of 5 steps filled · $stepsLeft more for FREE';
    } else if (count == 0) {
      subtitle = 'Complete 5 orders · Average order FREE';
    } else {
      subtitle = '$count of 5 completed · ${lp.ordersRemaining} more for FREE';
    }

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFFFF), Color(0xFFF6F9FF), Color(0xFFECF3FF)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.96), width: 1.4),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF041446).withValues(alpha: 0.20),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned(
              right: -28,
              top: -32,
              child: Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: _blue.withValues(alpha: 0.06), width: 1.6),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFF2B6EF6), _navy],
                              ),
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color: _blue.withValues(alpha: 0.28),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.workspace_premium_rounded,
                              size: 22,
                              color: Color(0xFFFFD86B),
                            ),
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
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    'Loyalty Card',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: _ts(15.5, FontWeight.w800, _navy, ls: -0.3),
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                                  decoration: BoxDecoration(
                                    color: _skySoft,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: const Color(0xFFBFD7FE)),
                                  ),
                                  child: Text(
                                    'Round ${lp.activeRound}',
                                    style: _ts(10, FontWeight.w800, _blue),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2.5),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _ts(
                                11.5,
                                inProg > 0 ? FontWeight.w700 : FontWeight.w600,
                                inProg > 0 ? _blue : _muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (displayReward > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: inProg > 0 ? _skySoft : const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: inProg > 0 ? const Color(0xFFBFDBFE) : const Color(0xFFA7F3D0),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _money(displayReward),
                                style: _ts(
                                  14.5,
                                  FontWeight.w900,
                                  inProg > 0 ? _blue : _emerald,
                                  height: 1.05,
                                  tabular: true,
                                ),
                              ),
                              Text(
                                inProg > 0 ? 'est. credit' : 'built',
                                style: _ts(9.5, FontWeight.w700, _muted),
                              ),
                            ],
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          decoration: BoxDecoration(
                            color: inProg > 0 ? _skySoft : const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: inProg > 0 ? const Color(0xFFBFDBFE) : const Color(0xFFA7F3D0),
                            ),
                          ),
                          child: Text(
                            inProg > 0 ? '$filledSteps/5 live' : '20% back',
                            style: _ts(
                              10.5,
                              FontWeight.w800,
                              inProg > 0 ? _blue : _emerald,
                            ),
                          ),
                        ),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right_rounded, size: 20, color: _muted),
                    ],
                  ),
                  const SizedBox(height: 11),
                  // Recessed stamp tray holding connected 5-step track + FREE medallion
                  Container(
                    padding: const EdgeInsets.fromLTRB(10, 9, 9, 9),
                    decoration: BoxDecoration(
                      color: _trayBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _trayLine),
                    ),
                    child: Row(
                      children: [
                        for (int i = 0; i < 5; i++) ...[
                          _stepNode(
                            step: i + 1,
                            done: i < count,
                            active: i >= count && i < filledSteps,
                            next: i == filledSteps,
                          ),
                          Expanded(
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeOutCubic,
                              height: 3.5,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                color: i < count
                                    ? _emeraldBright
                                    : (i < filledSteps ? _blueBright : _trackEmpty),
                              ),
                            ),
                          ),
                        ],
                        _freeSeal(unlockedSoon: filledSteps >= 5),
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

  Widget _stepNode({
    required int step,
    required bool done,
    required bool active,
    required bool next,
  }) {
    final bool filled = done || active;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutBack,
      width: 26,
      height: 26,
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
                    colors: [_blueBright, _blue],
                  )
                : null),
        color: filled ? null : Colors.white,
        border: filled
            ? Border.all(color: Colors.white, width: 1.6)
            : Border.all(
                color: next ? _blueBright : const Color(0xFFCBD8EF),
                width: next ? 1.8 : 1.2,
              ),
        boxShadow: active
            ? [
                BoxShadow(
                  color: _blueBright.withValues(alpha: 0.34),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : (done
                ? [
                    BoxShadow(
                      color: _emerald.withValues(alpha: 0.25),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null),
      ),
      alignment: Alignment.center,
      child: filled
          ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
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

  Widget _freeSeal({required bool unlockedSoon}) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: unlockedSoon
              ? const [Color(0xFF10B981), Color(0xFF047857)]
              : const [Color(0xFF1E5EEB), _navy],
        ),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: unlockedSoon ? const Color(0xFFA7F3D0) : const Color(0xFFFFD86B),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: (unlockedSoon ? _emerald : _blue).withValues(alpha: 0.26),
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
            color: unlockedSoon ? Colors.white : const Color(0xFFFFD86B),
          ),
          const SizedBox(width: 4),
          Text('FREE', style: _ts(10, FontWeight.w900, Colors.white, ls: 0.4)),
        ],
      ),
    );
  }

  Widget _ring(double size, double opacity) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: opacity), width: 1.5),
      ),
    );
  }
}
