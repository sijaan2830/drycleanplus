import 'package:flutter/material.dart';
import '../widgets/persistent_footer_app.dart';
import 'guest_helper.dart';

/// Global navigator key for accessing the Navigator from outside the Navigator's context
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Global key for the persistent footer app state — typed correctly
final GlobalKey<PersistentFooterAppState> persistentFooterKey =
    GlobalKey<PersistentFooterAppState>();

/// Helper function to create a route with no transition animation
Route<dynamic> noTransitionRoute(Widget page, {String? routeName}) {
  return PageRouteBuilder(
    settings: RouteSettings(name: routeName ?? '/home'),
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return child;
    },
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
  );
}

/// Routes where the footer should be hidden
const Set<String> hiddenFooterRoutes = {
  '/onboarding',
  '/service_request',
  '/time_slots',
  '/booking_overview',
  '/payment',
  '/booking_confirmation',
};

/// A value notifier that tracks the current route for footer visibility.
/// Uses SchedulerBinding to safely update during or after build phase
/// — avoids the race condition caused by bare Future.delayed(Duration.zero).
class RouteNotifier extends ValueNotifier<String?> {
  static final RouteNotifier _instance = RouteNotifier._internal();
  factory RouteNotifier() => _instance;
  RouteNotifier._internal() : super(null);

  bool _isLoggingOut = false;
  bool get isLoggingOut => _isLoggingOut;

  /// True whenever any dialog, bottom sheet, dropdown, or popup route is open.
  final ValueNotifier<bool> hasOpenPopup = ValueNotifier<bool>(false);

  void setHasOpenPopup(bool open) {
    if (hasOpenPopup.value == open) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (hasOpenPopup.value != open) {
        hasOpenPopup.value = open;
      }
    });
  }

  /// Call immediately when logout begins to prevent footer from flashing
  /// or staying visible during splash loader transitions.
  void startLogout() {
    _isLoggingOut = true;
    value = '/onboarding';
    notifyListeners();
  }

  /// Reset logout lock (called once user lands on Onboarding or logs in)
  void endLogout() {
    _isLoggingOut = false;
  }

  void forceRoute(String? newValue) {
    value = newValue;
    notifyListeners();
  }

  void updateRoute(String? newValue) {
    if (_isLoggingOut) {
      if (newValue == '/home') {
        _isLoggingOut = false;
      } else {
        return;
      }
    }
    if (value == newValue) return;

    // Always defer to post-frame callback to avoid setState/markNeedsBuild during widget tree build/mount
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (value != newValue && !_isLoggingOut) {
        super.value = newValue;
      }
    });
  }
}

/// Navigator observer to track the current route and active popups for footer visibility
class FooterNavigatorObserver extends NavigatorObserver {
  static String? currentRoute;
  final RouteNotifier _routeNotifier = RouteNotifier();
  final Set<Route<dynamic>> _activePopups = <Route<dynamic>>{};

  bool _isPopupOverlay(Route<dynamic> route) => route is! PageRoute;

  void _syncPopups() {
    _activePopups.removeWhere((r) => r.navigator == null);
    _routeNotifier.setHasOpenPopup(_activePopups.isNotEmpty);
  }

  @override
  void didPush(Route route, Route? previousRoute) {
    super.didPush(route, previousRoute);
    if (_isPopupOverlay(route)) {
      _activePopups.add(route);
      _syncPopups();
    } else {
      _updateRoute(route);
    }
  }

  @override
  void didPop(Route route, Route? previousRoute) {
    super.didPop(route, previousRoute);
    if (_isPopupOverlay(route)) {
      _activePopups.remove(route);
      _syncPopups();
      return;
    }
    if (previousRoute != null && !_isPopupOverlay(previousRoute)) {
      _updateRoute(previousRoute);
    } else {
      // Popped back to tab shell or root: restore active tab route
      final idx = mainTabNotifier.value;
      final routes = ['/home', GuestHelper.getPriceRoute(), '/prepaid', '/more'];
      final fallback = (idx >= 0 && idx < routes.length) ? routes[idx] : '/home';
      _routeNotifier.updateRoute(fallback);
    }
  }

  @override
  void didReplace({Route? newRoute, Route? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    if (oldRoute != null) _activePopups.remove(oldRoute);
    if (newRoute != null) {
      if (_isPopupOverlay(newRoute)) {
        _activePopups.add(newRoute);
      } else {
        _updateRoute(newRoute);
      }
    }
    _syncPopups();
  }

  @override
  void didRemove(Route route, Route? previousRoute) {
    super.didRemove(route, previousRoute);
    _activePopups.remove(route);
    _syncPopups();
    if (!_isPopupOverlay(route)) {
      if (currentRoute == route.settings.name &&
          previousRoute != null &&
          !_isPopupOverlay(previousRoute)) {
        _updateRoute(previousRoute);
      }
    }
  }

  void _updateRoute(Route route) {
    final name = route.settings.name;
    currentRoute = name;
    if (name != null && name.isNotEmpty) {
      _routeNotifier.updateRoute(name);
    } else {
      final idx = mainTabNotifier.value;
      final routes = ['/home', GuestHelper.getPriceRoute(), '/prepaid', '/more'];
      final fallback = (idx >= 0 && idx < routes.length) ? routes[idx] : '/home';
      _routeNotifier.updateRoute(fallback);
    }
  }
}
