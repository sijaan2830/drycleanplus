import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../providers/user_provider.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../utils/guest_helper.dart';

/// Returns true only when the user is signed into a real (non-anonymous) account.
bool isAuthenticatedCustomer([User? user]) {
  final u = user ?? FirebaseAuth.instance.currentUser;
  return u != null && !u.isAnonymous;
}

/// Shows an in-place Sign-In bottom sheet offering both Google and Apple Sign-In
/// (Apple Sign-In is required alongside Google Sign-In on iOS per App Store Guideline 4.8).
Future<UserCredential?> showQuickSignInSheet(
  BuildContext context, {
  String title = 'Sign in to continue',
  String subtitle = 'Sign in once with Google or Apple to unlock your account, track orders, and earn Loyalty rewards.',
  String? badgeText,
}) {
  return showModalBottomSheet<UserCredential?>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _QuickSignInModal(
      title: title,
      subtitle: subtitle,
      badgeText: badgeText,
    ),
  );
}

class _QuickSignInModal extends StatelessWidget {
  final String title;
  final String subtitle;
  final String? badgeText;

  const _QuickSignInModal({
    required this.title,
    required this.subtitle,
    this.badgeText,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(
        22,
        12,
        22,
        20 + MediaQuery.of(context).padding.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.verified_user_rounded,
                  color: Color(0xFF1553D6),
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0B1F5B),
                      ),
                    ),
                    if (badgeText != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        badgeText!,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF16A34A),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            subtitle,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF64748B),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          SignInButtonsColumn(
            onSignedIn: (cred) => Navigator.of(context).pop(cred),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: Text(
              'Cancel',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF64748B),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-card guest gate used across Account, Orders, Past Orders, and Loyalty.
class SignInPromptCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final void Function(UserCredential cred)? onSignedIn;

  const SignInPromptCard({
    super.key,
    this.icon = Icons.person_outline_rounded,
    required this.title,
    required this.subtitle,
    this.onSignedIn,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF02104C).withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 68,
              height: 68,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFFEFF6FF),
              ),
              child: Icon(icon, size: 32, color: const Color(0xFF1553D6)),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF0B1F5B),
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF5B6B9A),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 20),
          SignInButtonsColumn(onSignedIn: onSignedIn),
        ],
      ),
    );
  }
}

/// Shared Google + Apple Sign-In button stack used in sheets and guest gates.
class SignInButtonsColumn extends StatefulWidget {
  final void Function(UserCredential cred)? onSignedIn;

  const SignInButtonsColumn({super.key, this.onSignedIn});

  @override
  State<SignInButtonsColumn> createState() => _SignInButtonsColumnState();
}

class _SignInButtonsColumnState extends State<SignInButtonsColumn> {
  final AuthService _authService = AuthService();
  bool _googleBusy = false;
  bool _appleBusy = false;
  String? _error;

  Future<void> _signIn(Future<UserCredential?> Function() fn, {required bool isGoogle}) async {
    if (_googleBusy || _appleBusy) return;
    setState(() {
      if (isGoogle) {
        _googleBusy = true;
      } else {
        _appleBusy = true;
      }
      _error = null;
    });

    try {
      final cred = await fn();
      if (!mounted) return;
      if (cred != null && cred.user != null) {
        await GuestHelper.setGuestStatus(false);
        try {
          await FirestoreService().initializeUserData();
        } catch (_) {}
        if (mounted) {
          try {
            await context.read<UserProvider>().loadUserDataFromFirestore(cred.user!.uid);
          } catch (_) {}
        }
        if (mounted) widget.onSignedIn?.call(cred);
        return;
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _googleBusy = false;
          _appleBusy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final showApple = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Text(
              _error!,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFFB91C1C),
              ),
            ),
          ),
        ],
        InkWell(
          onTap: (_googleBusy || _appleBusy)
              ? null
              : () => _signIn(_authService.signInWithGoogle, isGoogle: true),
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0xFFDCE4F2), width: 1.5),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFFE8F0FF),
                  ),
                  child: Center(
                    child: CustomPaint(
                      size: const Size(17, 17),
                      painter: _GoogleMarkPainter(),
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'Continue with Google',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF14213D),
                    ),
                  ),
                ),
                SizedBox(
                  width: 34,
                  child: Center(
                    child: _googleBusy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2.2),
                          )
                        : const Icon(
                            Icons.arrow_forward_rounded,
                            size: 18,
                            color: Color(0xFF6F7D96),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (showApple) ...[
          const SizedBox(height: 10),
          InkWell(
            onTap: (_googleBusy || _appleBusy)
                ? null
                : () => _signIn(_authService.signInWithApple, isGoogle: false),
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.16),
                    ),
                    child: const Icon(Icons.apple, color: Colors.white, size: 19),
                  ),
                  Expanded(
                    child: Text(
                      'Continue with Apple',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 34,
                    child: Center(
                      child: _appleBusy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                              color: Colors.white70,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _GoogleMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 48.0, size.height / 48.0);
    canvas.drawPath(
      Path()
        ..moveTo(24, 9.5)
        ..cubicTo(27.54, 9.5, 30.71, 10.72, 33.21, 13.1)
        ..lineTo(40.06, 6.25)
        ..cubicTo(35.9, 2.38, 30.47, 0, 24, 0)
        ..cubicTo(14.62, 0, 6.51, 5.38, 2.56, 13.22)
        ..lineTo(10.54, 19.41)
        ..cubicTo(12.43, 13.72, 17.74, 9.5, 24, 9.5)
        ..close(),
      Paint()..color = const Color(0xFFEA4335),
    );
    canvas.drawPath(
      Path()
        ..moveTo(46.98, 24.55)
        ..cubicTo(46.98, 22.98, 46.83, 21.46, 46.6, 20)
        ..lineTo(24, 20)
        ..lineTo(24, 29.02)
        ..lineTo(36.94, 29.02)
        ..cubicTo(36.36, 31.98, 34.68, 34.5, 32.16, 36.2)
        ..lineTo(39.89, 42.2)
        ..cubicTo(44.4, 38.02, 46.98, 31.84, 46.98, 24.55)
        ..close(),
      Paint()..color = const Color(0xFF4285F4),
    );
    canvas.drawPath(
      Path()
        ..moveTo(10.53, 28.59)
        ..cubicTo(10.05, 27.14, 9.77, 25.6, 9.77, 24)
        ..cubicTo(9.77, 22.4, 10.05, 20.86, 10.53, 19.41)
        ..lineTo(2.55, 13.22)
        ..cubicTo(0.92, 16.46, 0, 20.12, 0, 24)
        ..cubicTo(0, 27.88, 0.92, 31.54, 2.56, 34.78)
        ..lineTo(10.53, 28.59)
        ..close(),
      Paint()..color = const Color(0xFFFBBC05),
    );
    canvas.drawPath(
      Path()
        ..moveTo(24, 48)
        ..cubicTo(30.48, 48, 35.93, 45.87, 39.89, 42.19)
        ..lineTo(32.16, 36.19)
        ..cubicTo(30.01, 37.64, 27.24, 38.49, 24, 38.49)
        ..cubicTo(17.74, 38.49, 12.43, 34.27, 10.53, 28.58)
        ..lineTo(2.55, 34.77)
        ..cubicTo(6.51, 42.62, 14.62, 48, 24, 48)
        ..close(),
      Paint()..color = const Color(0xFF34A853),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
