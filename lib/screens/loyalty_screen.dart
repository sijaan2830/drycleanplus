import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/loyalty_provider.dart';
import '../providers/user_provider.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Design tokens (sampled from the DrycleanPlus loyalty mockups)
// ─────────────────────────────────────────────────────────────────────────────
class _C {
  static const green = Color(0xFF0E4733); // deep brand green
  static const greenMid = Color(0xFF145A41);
  static const lime = Color(0xFF7AC943); // reward / success
  static const limeSoft = Color(0xFFDDF2CC);
  static const sky = Color(0xFF4DBFF2); // progress card
  static const canvas = Color(0xFFEDF5FB);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF5B6B7F);
  static const line = Color(0xFFE1EAF3);
  static const logoRed = Color(0xFFE0605A);
}

/// One place to change the font for the whole screen.
TextStyle _ts(double size, FontWeight weight, Color color, {double? height, double? letterSpacing}) =>
    GoogleFonts.roboto(fontSize: size, fontWeight: weight, color: color, height: height, letterSpacing: letterSpacing);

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
    final lp = context.read<LoyaltyProvider>();
    final reward = lp.lastUnlockedReward;
    if (lp.hasUncelebratedReward && reward != null) {
      _shownAutoPopup = true;
      _showRewardUnlocked(reward, markCelebrated: true);
    }
  }

  /// Full-screen "Reward unlocked!" page (dark green, like the mockup).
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
    final lp = context.watch<LoyaltyProvider>();
    final user = context.watch<UserProvider>();
    final firstName = user.firstName.isNotEmpty
        ? user.firstName
        : (user.fullName.isNotEmpty ? user.fullName.split(' ').first : '');

    if (lp.hasUncelebratedReward && !_shownAutoPopup) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowUnlockPage());
    }

    final Widget tab = switch (_tabIndex) {
      0 => _buildMyCardTab(lp),
      1 => _buildRewardsTab(lp),
      _ => _buildHowItWorksTab(),
    };

    return Theme(
      data: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: _C.canvas,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _C.green,
          brightness: Brightness.light,
          surface: Colors.white,
        ),
      ),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
        ),
        child: Scaffold(
          backgroundColor: _C.canvas,
          bottomNavigationBar: _buildBottomBar(),
          body: SafeArea(
            bottom: false,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildHeader(lp, firstName),
                      const SizedBox(height: 16),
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
        ),
      ),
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
        final n = lp.ordersRemaining;
        if (lp.availableCredit > 0 && lp.currentCount == 0) return '$hi, your free credit is ready';
        return '$hi, $n order${n == 1 ? '' : 's'} to go';
    }
  }

  Widget _buildHeader(LoyaltyProvider lp, String firstName) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _RoundIconButton(
              icon: Icons.arrow_back_ios_new_rounded,
              onTap: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(width: 10),
            const _DcLogo(size: 30),
            const SizedBox(width: 8),
            Text('DrycleanPlus', style: _ts(18, FontWeight.w800, _C.green)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: _C.line),
              ),
              child: Text('Card ${lp.cardNumber}', style: _ts(12, FontWeight.w700, _C.green)),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(_title(lp, firstName), style: _ts(24, FontWeight.w800, _C.ink, height: 1.2)),
      ],
    );
  }

  // ───────────────────────────── Tab 1 · My card ─────────────────────────────
  Widget _buildMyCardTab(LoyaltyProvider lp) {
    final recent = <LoyaltyOrderEntry>[
      ...lp.currentRoundOrders.reversed,
      ...lp.rewardHistory.expand((r) => r.orders.reversed),
    ].take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildProgressCard(lp),
        const SizedBox(height: 12),
        _buildNextRewardCard(lp),
        if (lp.availableCredit > 0) ...[
          const SizedBox(height: 12),
          _buildCreditReadyBanner(lp),
        ],
        const SizedBox(height: 22),
        Text('Recent orders', style: _ts(17, FontWeight.w800, _C.ink)),
        const SizedBox(height: 10),
        _buildRecentOrders(recent),
      ],
    );
  }

  /// Sky-blue card: "3 of 5 orders" + the five stamps and the FREE gift.
  Widget _buildProgressCard(LoyaltyProvider lp) {
    final count = lp.currentCount.clamp(0, 5);
    final orders = lp.currentRoundOrders;

    return _BrandCard(
      color: _C.sky,
      bubbleColor: Colors.white,
      bubbleOpacity: 0.32,
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Row(
              children: [
                Expanded(child: Text('$count of 5 orders', style: _ts(20, FontWeight.w800, _C.green))),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                  child: Text('Round ${lp.activeRound}', style: _ts(12, FontWeight.w800, _C.green)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, c) {
              final slot = c.maxWidth / 6;
              final d = math.min(46.0, slot - 8);
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int i = 0; i < 5; i++)
                    Expanded(
                      child: _StampItem(
                        step: i + 1,
                        diameter: d,
                        entry: i < orders.length ? orders[i] : null,
                        isNext: i == orders.length,
                      ),
                    ),
                  Expanded(child: _GiftStamp(diameter: d)),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildNextRewardCard(LoyaltyProvider lp) {
    final count = lp.currentCount.clamp(0, 5);
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Next reward so far', style: _ts(14, FontWeight.w600, _C.muted))),
              Text(_money(lp.nextRewardBuilding), style: _ts(28, FontWeight.w900, _C.green)),
            ],
          ),
          const SizedBox(height: 10),
          _SegmentBar(filled: count, fillColor: _C.green, emptyColor: const Color(0xFFE3EBF3)),
          const SizedBox(height: 10),
          Text(
            count == 0
                ? 'Complete and pay your first order to start building credit.'
                : '${_money(lp.currentTotalPaid)} spent. Every £1 you pay adds 20p. Your average order is ${_money(lp.averageOrderSoFar)}.',
            style: _ts(12, FontWeight.w500, _C.muted, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _buildCreditReadyBanner(LoyaltyProvider lp) {
    return GestureDetector(
      onTap: () => setState(() => _tabIndex = 1),
      child: _BrandCard(
        color: _C.green,
        bubbleColor: Colors.white,
        bubbleOpacity: 0.10,
        radius: 18,
        padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Free credit ready to use', style: _ts(12.5, FontWeight.w600, Colors.white70)),
                  const SizedBox(height: 2),
                  Text(_money(lp.availableCredit), style: _ts(30, FontWeight.w900, Colors.white)),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(color: _C.lime, borderRadius: BorderRadius.circular(999)),
              child: Text('View', style: _ts(14, FontWeight.w800, _C.green)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentOrders(List<LoyaltyOrderEntry> recent) {
    if (recent.isEmpty) {
      return _Panel(
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: const BoxDecoration(color: Color(0xFFE6F5FD), shape: BoxShape.circle),
              child: const Icon(Icons.local_laundry_service_outlined, color: Color(0xFF1B8FC4), size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Place an order. Once it is completed and paid, it shows up here and fills your card.',
                style: _ts(13, FontWeight.w500, _C.muted, height: 1.4),
              ),
            ),
          ],
        ),
      );
    }
    return _Panel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(
        children: [
          for (int i = 0; i < recent.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Order #${recent[i].orderId}', style: _ts(14, FontWeight.w700, _C.ink)),
                        const SizedBox(height: 2),
                        Text('${_shortDate(recent[i].date)} · Completed, paid', style: _ts(11.5, FontWeight.w500, _C.muted)),
                      ],
                    ),
                  ),
                  Text(_money(recent[i].paidAmount), style: _ts(15, FontWeight.w800, _C.ink)),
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
    final remaining = lp.ordersRemaining;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Available credit
        _BrandCard(
          color: _C.green,
          bubbleColor: Colors.white,
          bubbleOpacity: 0.12,
          radius: 22,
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
                    backgroundColor: Colors.white,
                    foregroundColor: _C.green,
                    disabledBackgroundColor: Colors.white.withValues(alpha: 0.14),
                    disabledForegroundColor: Colors.white54,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(
                    hasCredit ? 'Choose it at checkout on your next order' : 'No credit available yet',
                    textAlign: TextAlign.center,
                    style: _ts(14, FontWeight.w800, hasCredit ? _C.green : Colors.white54),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Current round
        _BrandCard(
          color: _C.sky,
          bubbleColor: Colors.white,
          bubbleOpacity: 0.32,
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
                        Text('Round ${lp.activeRound} reward', style: _ts(16, FontWeight.w800, _C.green)),
                        const SizedBox(height: 2),
                        Text(
                          '$count of 5 orders · $remaining to go',
                          style: _ts(12.5, FontWeight.w600, _C.green.withValues(alpha: 0.8)),
                        ),
                      ],
                    ),
                  ),
                  Text(_money(lp.nextRewardBuilding), style: _ts(26, FontWeight.w900, _C.green)),
                ],
              ),
              const SizedBox(height: 12),
              _SegmentBar(filled: count, fillColor: _C.green, emptyColor: Colors.white),
              const SizedBox(height: 10),
              Text(
                'Unlocks when order 5 is completed and paid. The amount grows with each order.',
                style: _ts(12, FontWeight.w500, _C.green.withValues(alpha: 0.85), height: 1.4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),

        Text('Reward history', style: _ts(17, FontWeight.w800, _C.ink)),
        const SizedBox(height: 10),
        if (lp.rewardHistory.isEmpty)
          _Panel(
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(color: Color(0xFFE6F5FD), shape: BoxShape.circle),
                  child: const Icon(Icons.history_rounded, color: Color(0xFF1B8FC4), size: 22),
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
                      Text('Round ${rec.round} reward', style: _ts(15, FontWeight.w800, _C.ink)),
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
                Text('+${_money(rec.creditEarned)}', style: _ts(18, FontWeight.w900, _C.green)),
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
                foregroundColor: _C.green,
                side: const BorderSide(color: _C.green, width: 1.3),
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
              ),
              child: Text(expanded ? 'Hide the 5 orders' : 'Show the 5 orders', style: _ts(13.5, FontWeight.w700, _C.green)),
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
                decoration: BoxDecoration(color: _C.limeSoft, borderRadius: BorderRadius.circular(10)),
                child: Row(
                  children: [
                    Expanded(child: Text('${_money(rec.totalSpent)} ÷ 5', style: _ts(13, FontWeight.w700, _C.green))),
                    Text(_money(rec.creditEarned), style: _ts(15, FontWeight.w900, _C.green)),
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
          color: _C.sky,
          bubbleColor: Colors.white,
          bubbleOpacity: 0.32,
          radius: 20,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            children: [
              Text('Example', style: _ts(12.5, FontWeight.w800, _C.green)),
              const SizedBox(height: 4),
              Text('You spend £150.00 across 5 orders', style: _ts(14, FontWeight.w600, _C.green)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 10),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                child: Text('£150 ÷ 5 = £30', style: _ts(24, FontWeight.w900, _C.green)),
              ),
              const SizedBox(height: 10),
              Text('£30.00 free cleaning credit', style: _ts(13.5, FontWeight.w800, _C.green)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _Panel(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('What counts', style: _ts(16, FontWeight.w800, _C.ink)),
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
          decoration: BoxDecoration(color: lime ? _C.lime : _C.green, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Text('$n', style: _ts(14, FontWeight.w800, lime ? _C.green : Colors.white)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: _ts(15, FontWeight.w800, _C.ink)),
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
  Widget _buildBottomBar() {
    final items = <(IconData, String)>[
      (Icons.credit_card_rounded, 'My card'),
      (Icons.card_giftcard_rounded, 'Rewards'),
      (Icons.help_outline_rounded, 'How it works'),
    ];
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: _C.ink.withValues(alpha: 0.07), blurRadius: 18, offset: const Offset(0, -4))],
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
                    onTap: () => setState(() => _tabIndex = i),
                    child: Center(
                      heightFactor: 1, // keep the bar as tall as its content, not full-screen
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                        decoration: BoxDecoration(
                          color: _tabIndex == i ? _C.limeSoft : Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(items[i].$1, size: 22, color: _tabIndex == i ? _C.green : _C.muted),
                            const SizedBox(height: 2),
                            Text(
                              items[i].$2,
                              maxLines: 1,
                              style: _ts(11, _tabIndex == i ? FontWeight.w800 : FontWeight.w600, _tabIndex == i ? _C.green : _C.muted),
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
            backgroundColor: _C.green,
        body: Stack(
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
                                      color: _C.greenMid,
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
                                        decoration: BoxDecoration(color: const Color(0xFFD3EFBD), borderRadius: BorderRadius.circular(10)),
                                        child: Row(
                                          children: [
                                            Expanded(child: Text('${_money(reward.totalSpent)} ÷ 5', style: _ts(14, FontWeight.w700, _C.green))),
                                            Text(_money(reward.creditEarned), style: _ts(17, FontWeight.w900, _C.green)),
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
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Reusable building blocks
// ─────────────────────────────────────────────────────────────────────────────

/// DC+ brand mark.
class _DcLogo extends StatelessWidget {
  final double size;
  const _DcLogo({required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: size,
      padding: EdgeInsets.symmetric(horizontal: size * 0.26),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _C.green,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(size * 0.52),
          topRight: Radius.circular(size * 0.40),
          bottomRight: Radius.circular(size * 0.22),
          bottomLeft: Radius.circular(size * 0.52),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('DC', style: _ts(size * 0.42, FontWeight.w900, Colors.white, height: 1)),
          Text('+', style: _ts(size * 0.46, FontWeight.w900, _C.logoRed, height: 1)),
        ],
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _RoundIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: _C.line),
        ),
        child: Icon(icon, size: 16, color: _C.green),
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
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _C.line),
      ),
      child: child,
    );
  }
}

/// Coloured card with the soft "soap bubble" outlines from the mockups.
class _BrandCard extends StatelessWidget {
  final Color color;
  final Color bubbleColor;
  final double bubbleOpacity;
  final double radius;
  final EdgeInsets padding;
  final Widget child;

  const _BrandCard({
    required this.color,
    required this.bubbleColor,
    required this.child,
    this.bubbleOpacity = 0.2,
    this.radius = 20,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius)),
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
  final Color fillColor;
  final Color emptyColor;
  const _SegmentBar({required this.filled, required this.fillColor, required this.emptyColor});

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
                color: i < filled ? fillColor : emptyColor,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
      ],
    );
  }
}

/// One stamp: done (check + amount), next (dashed, highlighted) or upcoming.
class _StampItem extends StatelessWidget {
  final int step;
  final double diameter;
  final LoyaltyOrderEntry? entry;
  final bool isNext;
  const _StampItem({required this.step, required this.diameter, required this.entry, required this.isNext});

  @override
  Widget build(BuildContext context) {
    final done = entry != null;
    final d = diameter;

    Widget circle;
    if (done) {
      circle = Container(
        width: d,
        height: d,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: _C.green, width: 2.2),
        ),
        alignment: Alignment.center,
        child: Container(
          width: d * 0.48,
          height: d * 0.48,
          decoration: const BoxDecoration(color: _C.lime, shape: BoxShape.circle),
          child: Icon(Icons.check_rounded, size: d * 0.32, color: Colors.white),
        ),
      );
    } else {
      circle = CustomPaint(
        painter: _DashedCirclePainter(
          color: isNext ? _C.green : _C.green.withValues(alpha: 0.4),
          fill: Colors.white.withValues(alpha: isNext ? 0.9 : 0.4),
          width: isNext ? 2.2 : 1.8,
        ),
        child: SizedBox(
          width: d,
          height: d,
          child: Center(
            child: Text(
              '$step',
              style: _ts(d * 0.36, FontWeight.w800, isNext ? _C.green : _C.green.withValues(alpha: 0.5)),
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: d,
          height: d,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              circle,
              if (done)
                Positioned(
                  left: -3,
                  top: -3,
                  child: Container(
                    width: 17,
                    height: 17,
                    decoration: const BoxDecoration(color: _C.green, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Text('$step', style: _ts(9.5, FontWeight.w800, Colors.white, height: 1)),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 7),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            done ? _money(entry!.paidAmount) : (isNext ? 'Next' : ''),
            style: _ts(10.5, done ? FontWeight.w800 : FontWeight.w700, _C.green),
          ),
        ),
      ],
    );
  }
}

/// The lime FREE gift at the end of the stamp row.
class _GiftStamp extends StatelessWidget {
  final double diameter;
  const _GiftStamp({required this.diameter});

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
                  color: _C.lime,
                  shape: BoxShape.circle,
                  border: Border.all(color: _C.green, width: 2.2),
                ),
                child: Icon(Icons.card_giftcard_rounded, size: d * 0.5, color: Colors.white),
              ),
              Positioned(
                left: -3,
                top: -3,
                child: Container(
                  width: 17,
                  height: 17,
                  decoration: const BoxDecoration(color: _C.green, shape: BoxShape.circle),
                  child: const Icon(Icons.star_border_rounded, size: 11, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 7),
        Text('FREE', style: _ts(10.5, FontWeight.w900, _C.green)),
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