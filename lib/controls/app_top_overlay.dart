import 'package:flutter/material.dart';

import '../audio/altitude_announcement_speaker.dart';
import 'airspace_alert_banner.dart';
import 'announcement_caption_overlay.dart';

/// The app-wide status overlay anchored to the top edge of the screen.
///
/// Two surfaces want the same top strip: the airspace warning banner and the
/// caption of the announcement currently being spoken — altitude callouts, and
/// crucially the spoken airspace warnings themselves, which share one TTS
/// engine. Hosting them independently put both at `Alignment.topCenter`, so the
/// caption (mounted higher in the tree, above the Navigator) painted straight
/// over the banner exactly when the pilot needed to read it.
///
/// They are therefore laid out in one column here: the banner keeps the top
/// slot and the caption follows below it, so the two can never overlap
/// regardless of how tall either one grows.
///
/// Mounted once by `main.dart` as an entry in the root navigator's [Overlay].
/// That position gives both children an `Overlay` ancestor (the banner's
/// tooltips) and a `Navigator` ancestor (the modal sheets they open), and keeps
/// them above every route, while transient `AppNoticeOverlay` toasts still paint
/// above them.
class AppTopOverlay extends StatelessWidget {
  const AppTopOverlay({super.key, this.speaker});

  /// Overridable for tests; defaults to the app-wide speaker.
  final AltitudeAnnouncementSpeaker? speaker;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      // Shrink-wrap vertically: the overlay entry gives this widget the whole
      // screen, but the stack must only claim the strip it actually draws.
      heightFactor: 1,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AirspaceAlertBanner(),
          AnnouncementCaptionOverlay(speaker: speaker),
        ],
      ),
    );
  }
}
