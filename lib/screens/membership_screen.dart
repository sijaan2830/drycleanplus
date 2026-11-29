import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../widgets/app_ui.dart';
import '../widgets/persistent_footer_app.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Palette: same navy / royal blue / gold scheme as before, used with restraint.
// Gold appears only on the brand mark, the plan tag and the primary action.
// ─────────────────────────────────────────────────────────────────────────────
class _M {
  static const navy = Color(0xFF07194A);
  static const ink = Color(0xFF091E5B); // headings
  static const muted = Color(0xFF5B6B9A); // body copy
  static const blue = Color(0xFF1350D1); // interactive / selected
  static const tint = Color(0xFFEEF4FF); // selected surface, icon tiles
  static const gold = Color(0xFFFFD25E);
  static const goldSoft = Color(0xFFFFF1C9);
  static const goldText = Color(0xFF7A5200);
  static const canvas = Color(0xFFF3F6FB);
  static const line = Color(0xFFE3EAF5);
  static const green = Color(0xFF086846); // positive savings only
}

TextStyle _t(double size, FontWeight weight, Color color,
        {double? height, double? ls, bool tabular = false}) =>
    GoogleFonts.plusJakartaSans(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: ls,
      fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
    );

String _money(double v) => '£${v.toStringAsFixed(2)}';

/// DrycleanPlus+ VIP membership screen.
class MembershipScreen extends StatefulWidget {
  const MembershipScreen({super.key});

  @override
  State<MembershipScreen> createState() => _MembershipScreenState();
}

class _MembershipScreenState extends State<MembershipScreen> {
  // Plan: 'a' for Annual, 'm' for Monthly
  String _selectedPlan = 'a';
  double _ordersPerMonth = 3.0;
  final Set<int> _expandedFaqs = {0};

  // ───────────────────────────── Actions ─────────────────────────────
  Future<void> _callToSubscribe() async {
    HapticFeedback.lightImpact();
    final Uri phoneUri = Uri(scheme: 'tel', path: '+447424866802');
    try {
      if (!await launchUrl(phoneUri) && mounted) {
        showAppSnack(context, 'Could not open phone. Call +44 7424 866802', error: true);
      }
    } catch (_) {
      if (mounted) showAppSnack(context, 'Could not open phone. Call +44 7424 866802', error: true);
    }
  }

  Future<void> _openWhatsApp() async {
    HapticFeedback.lightImpact();
    final plan = _isAnnual ? 'Annual' : 'Monthly';
    final Uri waUri = Uri.parse(
        'https://wa.me/447424866802?text=Hello%20DrycleanPlus!%20I%20would%20like%20to%20subscribe%20to%20the%20$plan%20DrycleanPlus%2B%20Membership.');
    try {
      if (!await launchUrl(waUri, mode: LaunchMode.externalApplication) && mounted) {
        showAppSnack(context, 'Could not open WhatsApp. Call +44 7424 866802', error: true);
      }
    } catch (_) {
      if (mounted) showAppSnack(context, 'Could not open WhatsApp. Call +44 7424 866802', error: true);
    }
  }

  void _goBack() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      final state = persistentFooterAppState ?? persistentFooterKey.currentState;
      if (state != null && state.tabHistory.length > 1) {
        state.tabHistory.removeLast();
        final prevTab = state.tabHistory.last;
        state.setTab(prevTab, addToHistory: false);
      } else {
        Navigator.of(context).pushReplacementNamed('/more');
      }
    }
  }

  // ───────────────────────────── Pricing maths ─────────────────────────────
  bool get _isAnnual => _selectedPlan == 'a';
  double get _planCost => _isAnnual ? 35.88 : 47.88;
  double get _feesSaved => _ordersPerMonth * 12 * 2.99;
  double get _netSavings => (_feesSaved - _planCost).clamp(0.0, 9999.0);

  /// Orders per month at which the plan pays for itself (integer pence, no float drift).
  int get _breakEvenOrders {
    final planPence = _isAnnual ? 3588 : 4788;
    const yearlyFeePerOrder = 299 * 12;
    return (planPence + yearlyFeePerOrder - 1) ~/ yearlyFeePerOrder;
  }

  // ───────────────────────────── Build ─────────────────────────────
  @override
  Widget build(BuildContext context) {
    final caption = _isAnnual
        ? 'Annual plan · £2.99 a month, billed as £35.88 a year'
        : 'Monthly plan · £3.99 a month, cancel anytime';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: _M.canvas,
          body: Stack(
            children: [
              // Keeps the top edge blue when iOS overscroll bounces.
              const Positioned(top: 0, left: 0, right: 0, height: 160, child: ColoredBox(color: Color(0xFF266FE6))),
              CustomScrollView(
                physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                slivers: [
                  SliverToBoxAdapter(child: _buildHeader()),
                  SliverToBoxAdapter(
                    child: ColoredBox(
                      color: _M.canvas,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 28, 16, 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _section(title: 'Choose a plan', child: _buildPlanSelector()),
                                _section(
                                  title: 'Savings estimator',
                                  subtitle: 'Based on the £2.99 service fee you would otherwise pay per order.',
                                  child: _buildCalculator(),
                                ),
                                _section(title: 'What’s included', child: _buildBenefits()),
                                _section(title: 'Standard vs VIP member', child: _buildComparison()),
                                _section(title: 'Questions', child: _buildFaq()),
                                _buildCta(caption),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section({required String title, String? subtitle, required Widget child}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: _t(18, FontWeight.w800, _M.ink, ls: -0.3)),
          if (subtitle != null) ...[
            const SizedBox(height: 3),
            Text(subtitle, style: _t(13, FontWeight.w500, _M.muted, height: 1.35)),
          ],
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  // ───────────────────────────── Header ─────────────────────────────
  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF266FE6), Color(0xFF1652CF), Color(0xFF0D3AA7)],
          stops: [0.0, 0.5, 1.0],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _goBack,
                        child: Container(
                          width: 44,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                          child: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 17),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text.rich(
                        TextSpan(
                          style: _t(17, FontWeight.w800, Colors.white, ls: -0.3),
                          children: const [
                            TextSpan(text: 'Dryclean'),
                            TextSpan(text: 'Plus+', style: TextStyle(color: _M.gold)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 26),
                  Text('VIP MEMBERSHIP', style: _t(11.5, FontWeight.w700, _M.gold, ls: 1.4)),
                  const SizedBox(height: 10),
                  Text(
                    'Skip the service fee.\nSave on every order.',
                    style: _t(30, FontWeight.w800, Colors.white, height: 1.16, ls: -0.8),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Unlimited collections, priority booking slots, and 10% bonus credit on all prepaid packages.',
                    style: _t(14, FontWeight.w500, const Color(0xFFD2E1FF), height: 1.5),
                  ),
                  const SizedBox(height: 24),
                  _buildStatsStrip(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatsStrip() {
    Widget stat(String value, String label) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Column(
              children: [
                Text(value, style: _t(18, FontWeight.w800, Colors.white, ls: -0.3)),
                const SizedBox(height: 2),
                Text(label, style: _t(11.5, FontWeight.w500, Colors.white70)),
              ],
            ),
          ),
        );
    Widget divider() => Container(
          width: 1,
          margin: const EdgeInsets.symmetric(vertical: 12),
          color: Colors.white.withValues(alpha: 0.16),
        );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            stat('£0', 'Service fee'),
            divider(),
            stat('+10%', 'Prepaid bonus'),
            divider(),
            stat('Priority', 'Booking slots'),
          ],
        ),
      ),
    );
  }

  // ───────────────────────────── Plan selector ─────────────────────────────
  Widget _buildPlanSelector() {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _planOption(
              planKey: 'm',
              title: 'Monthly',
              price: '£3.99',
              billing: 'Billed monthly. Cancel anytime.',
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _planOption(
              planKey: 'a',
              title: 'Annual',
              price: '£2.99',
              billing: '£35.88 billed annually',
              tag: 'Save £12 a year',
            ),
          ),
        ],
      ),
    );
  }

  Widget _planOption({
    required String planKey,
    required String title,
    required String price,
    required String billing,
    String? tag,
  }) {
    final selected = _selectedPlan == planKey;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedPlan = planKey);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? _M.tint : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? _M.blue : _M.line, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 22,
              child: tag == null
                  ? null
                  : Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: _M.goldSoft, borderRadius: BorderRadius.circular(6)),
                        child: Text(tag, style: _t(10.5, FontWeight.w800, _M.goldText, ls: 0.2)),
                      ),
                    ),
            ),
            Row(
              children: [
                Expanded(child: Text(title, style: _t(14, FontWeight.w700, _M.ink))),
                _Radio(selected: selected),
              ],
            ),
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: price, style: _t(26, FontWeight.w800, _M.ink, ls: -0.6, tabular: true)),
                  TextSpan(text: ' / month', style: _t(12.5, FontWeight.w600, _M.muted)),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(billing, style: _t(12, FontWeight.w500, _M.muted, height: 1.35)),
          ],
        ),
      ),
    );
  }

  // ───────────────────────────── Savings estimator ─────────────────────────────
  Widget _buildCalculator() {
    final int orders = _ordersPerMonth.round();
    final double net = _netSavings;
    final bool hasSaving = net > 0.05;
    final int n = _breakEvenOrders;

    Widget line(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Expanded(child: Text(label, style: _t(13, FontWeight.w500, _M.muted))),
              Text(value, style: _t(13.5, FontWeight.w700, _M.ink, tabular: true)),
            ],
          ),
        );

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Orders per month', style: _t(14, FontWeight.w700, _M.ink))),
              Text('$orders', style: _t(22, FontWeight.w800, _M.blue, tabular: true)),
            ],
          ),
          const SizedBox(height: 4),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              activeTrackColor: _M.blue,
              inactiveTrackColor: const Color(0xFFDCE6F7),
              thumbColor: _M.blue,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10, elevation: 0, pressedElevation: 0),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              overlayColor: _M.blue.withValues(alpha: 0.12),
              tickMarkShape: SliderTickMarkShape.noTickMark,
            ),
            child: Slider(
              value: _ordersPerMonth,
              min: 1.0,
              max: 8.0,
              divisions: 7,
              onChanged: (val) {
                if (val != _ordersPerMonth) HapticFeedback.selectionClick();
                setState(() => _ordersPerMonth = val);
              },
            ),
          ),
          // Tick labels, centred under each slider stop.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (int i = 1; i <= 8; i++)
                  SizedBox(
                    width: 16,
                    child: Center(
                      child: Text(
                        '$i',
                        style: _t(11, i == orders ? FontWeight.w800 : FontWeight.w600, i == orders ? _M.blue : _M.muted),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: _M.line),
          const SizedBox(height: 10),
          line('Service fees avoided', _money(_feesSaved)),
          line('${_isAnnual ? 'Annual' : 'Monthly'} plan, 12 months', '−${_money(_planCost)}'),
          const SizedBox(height: 6),
          const Divider(height: 1, color: _M.line),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: Text('Estimated net saving', style: _t(13.5, FontWeight.w700, _M.ink))),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: _money(net),
                      style: _t(28, FontWeight.w800, hasSaving ? _M.green : _M.ink, ls: -0.6, tabular: true),
                    ),
                    TextSpan(text: ' / year', style: _t(12.5, FontWeight.w600, _M.muted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'The ${_isAnnual ? 'Annual' : 'Monthly'} plan pays for itself from $n order${n == 1 ? '' : 's'} a month.',
            style: _t(12, FontWeight.w500, _M.muted, height: 1.4),
          ),
        ],
      ),
    );
  }

  // ───────────────────────────── Benefits ─────────────────────────────
  Widget _buildBenefits() {
    const items = <(IconData, String, String)>[
      (Icons.receipt_long_outlined, '£0 service fees', 'Save £2.99 on every booking, with no order limit or cap.'),
      (Icons.schedule_outlined, 'Priority collection slots', 'First choice of morning and evening collection times.'),
      (Icons.add_card_outlined, '10% bonus on prepaid credit', 'Extra credit added on top of every prepaid top-up package.'),
      (Icons.headset_mic_outlined, 'Direct support line', 'Phone and WhatsApp support with a dedicated representative.'),
    ];

    return _Card(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: _M.line),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: _M.tint, borderRadius: BorderRadius.circular(12)),
                    child: Icon(items[i].$1, color: _M.blue, size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(items[i].$2, style: _t(14.5, FontWeight.w700, _M.ink)),
                        const SizedBox(height: 2),
                        Text(items[i].$3, style: _t(12.5, FontWeight.w500, _M.muted, height: 1.4)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ───────────────────────────── Comparison ─────────────────────────────
  Widget _buildComparison() {
    const rows = <(String, String, String)>[
      ('Service fee', '£2.99 per order', '£0'),
      ('Collection slot', 'Standard', 'Priority'),
      ('Prepaid bonus', 'None', '+10%'),
      ('Support', 'Queue', 'Direct line'),
      ('Cancellation', 'N/A', 'Anytime, no fee'),
    ];

    return _Card(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                const Expanded(flex: 4, child: SizedBox.shrink()),
                Expanded(flex: 3, child: Text('Standard', style: _t(12, FontWeight.w700, _M.muted))),
                Expanded(flex: 3, child: Text('VIP member', style: _t(12, FontWeight.w800, _M.blue))),
              ],
            ),
          ),
          for (final r in rows) ...[
            const Divider(height: 1, color: _M.line),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 4, child: Text(r.$1, style: _t(13, FontWeight.w600, _M.ink))),
                  Expanded(flex: 3, child: Text(r.$2, style: _t(12.5, FontWeight.w500, _M.muted))),
                  Expanded(flex: 3, child: Text(r.$3, style: _t(12.5, FontWeight.w800, _M.blue))),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ───────────────────────────── FAQ ─────────────────────────────
  Widget _buildFaq() {
    const faqs = <(String, String)>[
      (
        'How does the free service fee work?',
        'Once your membership is activated on your phone number, the £2.99 service fee is automatically waived on every collection and delivery you book.'
      ),
      (
        'Can I cancel anytime?',
        'Yes. There is no lock-in contract and no penalty fee. Call or WhatsApp us and the cancellation takes effect at the end of your current billing cycle.'
      ),
      (
        'Is there a minimum spend per order?',
        'No. The £0 service fee applies whether you send a single shirt or several laundry bags.'
      ),
      (
        'How do I activate my membership?',
        'Tap “Call to subscribe” below or message us on WhatsApp (+44 7424 866802). Our team will link the VIP pass to your account, usually in under 2 minutes.'
      ),
    ];

    return _Card(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          for (int i = 0; i < faqs.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: _M.line),
            _faqItem(index: i, question: faqs[i].$1, answer: faqs[i].$2),
          ],
        ],
      ),
    );
  }

  Widget _faqItem({required int index, required String question, required String answer}) {
    final expanded = _expandedFaqs.contains(index);
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          if (expanded) {
            _expandedFaqs.remove(index);
          } else {
            _expandedFaqs.add(index);
          }
        });
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(question, style: _t(14.5, FontWeight.w700, _M.ink))),
                const SizedBox(width: 8),
                AnimatedRotation(
                  turns: expanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.keyboard_arrow_down_rounded, color: _M.muted, size: 22),
                ),
              ],
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: expanded
                  ? Padding(
                      padding: const EdgeInsets.only(top: 8, right: 24),
                      child: Text(answer, style: _t(13, FontWeight.w500, _M.muted, height: 1.5)),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }

  // ───────────────────────────── Call to action ─────────────────────────────
  Widget _buildCta(String caption) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: _M.navy, borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Join DrycleanPlus+ VIP', style: _t(20, FontWeight.w800, Colors.white, ls: -0.4)),
          const SizedBox(height: 6),
          Text(caption, style: _t(13, FontWeight.w500, const Color(0xFFB4C8FA), height: 1.4)),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _callToSubscribe,
            icon: const Icon(Icons.phone_rounded, size: 19),
            label: const Text('Call to subscribe'),
            style: FilledButton.styleFrom(
              backgroundColor: _M.gold,
              foregroundColor: _M.navy,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              textStyle: _t(15.5, FontWeight.w800, _M.navy),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _openWhatsApp,
            icon: const Icon(Icons.chat_rounded, size: 19, color: Color(0xFF25D366)),
            label: const Text('Message on WhatsApp'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(52),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.28)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              textStyle: _t(15, FontWeight.w700, Colors.white),
            ),
          ),
          const SizedBox(height: 16),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _callToSubscribe,
            child: Text(
              '+44 7424 866802',
              textAlign: TextAlign.center,
              style: _t(13.5, FontWeight.w600, const Color(0xFFB4C8FA), tabular: true),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Activation by phone or WhatsApp. No lock-in contract.',
            textAlign: TextAlign.center,
            style: _t(11.5, FontWeight.w500, Colors.white.withValues(alpha: 0.55)),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Shared pieces
// ─────────────────────────────────────────────────────────────────────────────

/// Flat white surface with a hairline border. Same radius and padding everywhere.
class _Card extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const _Card({required this.child, this.padding = const EdgeInsets.all(18)});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _M.line),
      ),
      child: child,
    );
  }
}

class _Radio extends StatelessWidget {
  final bool selected;
  const _Radio({required this.selected});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: 20,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: selected ? _M.blue : const Color(0xFFB9C6DE), width: 1.8),
      ),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: selected ? 10 : 0,
        height: selected ? 10 : 0,
        decoration: const BoxDecoration(color: _M.blue, shape: BoxShape.circle),
      ),
    );
  }
}
