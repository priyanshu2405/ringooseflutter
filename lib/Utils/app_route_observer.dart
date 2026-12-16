import 'package:flutter/material.dart';

/// Tells screens when the user comes back to them (another screen on top was
/// closed). Only full screens count, not bottom sheets or dialogs.
final RouteObserver<PageRoute<dynamic>> appRouteObserver =
    RouteObserver<PageRoute<dynamic>>();
