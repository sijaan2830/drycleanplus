import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../providers/loyalty_provider.dart';
import '../screens/loyalty_screen.dart';
import '../widgets/app_ui.dart';

/// Home-screen hint card that leads to the full Loyalty Card.
/// Two states, same visual language as LoyaltyScreen:
///  • building  → white card with mini stamps (3 of 5 orders · £19.60 building)
///  • has credit → deep-green card (Free credit ready to use £30.00 · Use)
class LoyaltyMiniCard extends StatelessWidget {
  const LoyaltyMiniCard({super.key});

  static const _green = Color(0xFF0E4733);
  static const _lime = Color(0xFF7AC943);
  static const _sky = Color(0xFF4DBFF2);
  static const _ink = Color(0xFF0F172A);
  static const _muted = Color(0xFF5B6B7F);
  static const _line = Color(0xFFE1EAF3);
  static const _emptyDot = Color(0xFFE6EEF6);

  static TextStyle _ts(double size, FontWeight w, Color c, {double? height}) =>
      GoogleFonts.roboto(fontSize: size, fontWeight: w, color: c, height: height);

  static String _money(double v) => '£${v.toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    return Consumer<LoyaltyProvider>(
      builder: (context, lp, _) {
        if (!lp.isSignedIn) return const SizedBox.shrink();

        final bool hasCredit = lp.availableCredit > 0;
        final int count = lp.currentCount.clamp(0, 5);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).push(smoothRoute(const LoyaltyScreen(), name: '/loyalty')),
          child: Container(
            margin: const EdgeInsets.only(bottom: 14),
            child: hasCredit ? _creditCard(lp, count) : _buildingCard(lp, count),
          ),
        );
      },
    );
  }

  // ───────────────────────── Has credit ─────────────────────────
  Widget _creditCard(LoyaltyProvider lp, int count) {
    return Container(
      decoration: BoxDecoration(
        color: _green,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: _green.withValues(alpha: 0.35), blurRadius: 16, offset: const Offset(0, 8))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          children: [
            // soft bubble outlines, like the card artwork
            Positioned(right: -18, top: -26, child: _ring(78, 0.12)),
            Positioned(right: 60, bottom: -22, child: _ring(40, 0.10)),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(color: _lime, borderRadius: BorderRadius.circular(13)),
                    child: const Icon(Icons.card_giftcard_rounded, size: 22, color: _green),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Free credit ready to use',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _ts(12, FontWeight.w600, Colors.white70),
                        ),
                        const SizedBox(height: 1),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(_money(lp.availableCredit), style: _ts(22, FontWeight.w900, Colors.white, height: 1.15)),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                '$count/5 in Round ${lp.activeRound}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _ts(11.5, FontWeight.w500, Colors.white70),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 9, 12, 9),
                    decoration: BoxDecoration(color: _lime, borderRadius: BorderRadius.circular(999)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Use', style: _ts(13.5, FontWeight.w800, _green)),
                        const SizedBox(width: 2),
                        const Icon(Icons.chevron_right_rounded, size: 17, color: _green),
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

  // ───────────────────────── Building (no credit yet) ─────────────────────────
  Widget _buildingCard(LoyaltyProvider lp, int count) {
    final remaining = lp.ordersRemaining;
    final inProg = lp.inProgressCount;
    final liveSlots = (count + inProg).clamp(0, 5);
    final String subtitle;
    if (inProg > 0) {
      final firstId = lp.inProgressOrders.first.orderId;
      subtitle = count == 0
          ? 'Order #$firstId in progress · Stamp 1/5'
          : '$count/5 done · $inProg order${inProg == 1 ? '' : 's'} in progress';
    } else if (count == 0) {
      subtitle = 'Complete 5 orders, get the average FREE';
    } else {
      subtitle = '$count of 5 orders · $remaining to go';
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
        boxShadow: [BoxShadow(color: _ink.withValues(alpha: 0.10), blurRadius: 16, offset: const Offset(0, 8))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: _green, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.card_giftcard_rounded, size: 20, color: Colors.white),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Loyalty Card', style: _ts(14.5, FontWeight.w800, _ink)),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _ts(11.5, FontWeight.w500, _muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: _sky, borderRadius: BorderRadius.circular(999)),
                child: Text('Round ${lp.activeRound}', style: _ts(11, FontWeight.w800, _green)),
              ),
              const SizedBox(width: 2),
              const Icon(Icons.chevron_right_rounded, size: 20, color: _muted),
            ],
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              for (int i = 0; i < 5; i++) ...[
                _stampDot(
                  done: i < count,
                  inProgress: i >= count && i < liveSlots,
                  next: i == liveSlots,
                ),
                const SizedBox(width: 6),
              ],
              _giftDot(),
              const SizedBox(width: 12),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: count == 0
                      ? Text(
                          inProg > 0 ? 'Live tracking' : 'Average order FREE',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _ts(11.5, FontWeight.w700, inProg > 0 ? const Color(0xFF1553D6) : _green),
                        )
                      : Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: _money(lp.nextRewardBuilding), style: _ts(14, FontWeight.w900, _green)),
                              TextSpan(text: ' building', style: _ts(11.5, FontWeight.w500, _muted)),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ───────────────────────── Small pieces ─────────────────────────
  Widget _stampDot({required bool done, required bool inProgress, required bool next}) {
    const blue = Color(0xFF1553D6);
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: done ? _lime : (inProgress ? const Color(0xFFE8F0FF) : (next ? Colors.white : _emptyDot)),
        shape: BoxShape.circle,
        border: inProgress
            ? Border.all(color: blue, width: 1.8)
            : (next ? Border.all(color: _green, width: 1.8) : null),
      ),
      child: done
          ? const Icon(Icons.check_rounded, size: 13, color: Colors.white)
          : (inProgress ? const Icon(Icons.schedule_rounded, size: 12, color: blue) : null),
    );
  }

  Widget _giftDot() {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: _lime,
        shape: BoxShape.circle,
        border: Border.all(color: _green, width: 1.6),
      ),
      child: const Icon(Icons.card_giftcard_rounded, size: 12, color: Colors.white),
    );
  }

  Widget _ring(double size, double opacity) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: opacity), width: 1.6),
      ),
    );
  }
}
