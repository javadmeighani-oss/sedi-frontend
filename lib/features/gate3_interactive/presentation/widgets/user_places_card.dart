import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/places/user_places_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/sedi_glass.dart';
import '../gate3_localization.dart';

/// One GPS fix taken on request (never in the background).
enum PlaceFixStatus { ok, permissionDenied, serviceOff, failed }

class PlaceFix {
  final PlaceFixStatus status;
  final double lat;
  final double lon;
  final double? accuracyM;

  const PlaceFix(this.status, {this.lat = 0, this.lon = 0, this.accuracyM});
}

typedef PlaceLocator = Future<PlaceFix> Function();

/// Opens the point in the user's OWN map app so they can check it (the point goes to their phone's map, never to a Sedi service).
typedef MapOpener = Future<void> Function(double lat, double lon);

Future<void> openOnMap(double lat, double lon) async {
  final geo = Uri.parse('geo:$lat,$lon?q=$lat,$lon');
  try {
    if (await launchUrl(geo, mode: LaunchMode.externalApplication)) return;
  } catch (_) {}
  try {
    await launchUrl(Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lon'), mode: LaunchMode.externalApplication);
  } catch (_) {}
}

/// The real device locator: asks the permission only when the user taps «set here», takes ONE high-accuracy fix.
Future<PlaceFix> deviceLocator() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return const PlaceFix(PlaceFixStatus.serviceOff);
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      return const PlaceFix(PlaceFixStatus.permissionDenied);
    }
    // The FIRST fix indoors is usually a rough network one: listen for up to ~30 s and keep the BEST fix, stopping early at <= 100 m (Javad 2026-12-04).
    Position? best;
    final done = Completer<void>();
    void finish() {
      if (!done.isCompleted) done.complete();
    }

    // ONE overall 30 s window (a per-event timeout would cut a slow first fix or a gap between fixes short).
    final window = Timer(const Duration(seconds: 30), finish);
    final sub = Geolocator.getPositionStream(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 1),
      ),
    ).listen(
      (p) {
        if (best == null || p.accuracy < best!.accuracy) best = p;
        if (best!.accuracy <= kPlaceMaxAccuracyM) finish(); // good enough: stop early
      },
      onError: (_) => finish(),
      cancelOnError: true,
    );
    await done.future;
    window.cancel();
    await sub.cancel();
    final fix = best;
    if (fix == null) return const PlaceFix(PlaceFixStatus.failed);
    return PlaceFix(PlaceFixStatus.ok, lat: fix.latitude, lon: fix.longitude, accuracyM: fix.accuracy);
  } catch (_) {
    return const PlaceFix(PlaceFixStatus.failed);
  }
}

/// R-130 (Javad 2026-12-04): «مکان‌های من» - home and work, set once with the phone location and reused by every «near me» search
/// (doctors, physiotherapy, later pools and gyms). The point is sent once and never shown again; the user can replace or delete it.
class UserPlacesCard extends StatefulWidget {
  final Gate3Localization l10n;
  final UserPlacesService? service;
  final PlaceLocator? locator;
  final MapOpener? mapOpener;

  /// R-150: on its own mosaic page the page title already says «My places», so the card can drop its own title row.
  final bool showTitle;

  const UserPlacesCard({super.key, required this.l10n, this.service, this.locator, this.mapOpener, this.showTitle = true});

  @override
  State<UserPlacesCard> createState() => _UserPlacesCardState();
}

class _UserPlacesCardState extends State<UserPlacesCard> {
  late final UserPlacesService _service = widget.service ?? UserPlacesService();
  late final PlaceLocator _locate = widget.locator ?? deviceLocator;
  late final MapOpener _openMap = widget.mapOpener ?? openOnMap;
  final Map<String, UserPlace> _places = {};
  String? _busy; // label being located / saved
  String? _message;
  bool _messageIsError = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final list = await _service.list();
    if (!mounted || list == null) return; // a failed load never turns saved places into «not set»
    setState(() {
      _places
        ..clear()
        ..addEntries(list.map((p) => MapEntry(p.label, p)));
    });
  }

  void _say(String text, {bool error = false}) {
    if (!mounted) return;
    setState(() {
      _message = text;
      _messageIsError = error;
      _busy = null;
    });
  }

  Future<void> _setHere(String label) async {
    final l10n = widget.l10n;
    setState(() {
      _busy = label;
      _message = l10n.placeLocating;
      _messageIsError = false;
    });
    final fix = await _locate();
    switch (fix.status) {
      case PlaceFixStatus.permissionDenied:
        return _say(l10n.placePermissionDenied, error: true);
      case PlaceFixStatus.serviceOff:
        return _say(l10n.placeServiceOff, error: true);
      case PlaceFixStatus.failed:
        return _say(l10n.placeFailed, error: true);
      case PlaceFixStatus.ok:
        break;
    }
    final acc = fix.accuracyM;
    if (acc != null && acc > kPlaceMaxAccuracyM) {
      return _say(l10n.placeAccuracyLowAt(acc.round()), error: true);
    }
    // NOTHING is saved until the user has seen the position and confirmed it.
    if (!mounted) return;
    setState(() {
      _busy = null;
      _message = null;
    });
    final confirmed = await _confirm(label, fix);
    if (!mounted) return;
    if (!confirmed) return _say(l10n.placeCancelled);
    setState(() => _busy = label);
    final result = await _service.save(label, fix.lat, fix.lon, acc);
    switch (result) {
      case PlaceSaveResult.saved:
        await _reload();
        return _say(l10n.placeSavedOk);
      case PlaceSaveResult.accuracyTooLow:
        return _say(l10n.placeAccuracyLow, error: true);
      case PlaceSaveResult.consentRequired:
        return _say(l10n.placeConsentNeeded, error: true);
      case PlaceSaveResult.failed:
        return _say(l10n.placeFailed, error: true);
    }
  }

  Future<bool> _confirm(String label, PlaceFix fix) async {
    final l10n = widget.l10n;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        key: const Key('place_confirm_dialog'),
        title: Text(l10n.placeConfirmTitle(label)),
        content: Text(l10n.placeConfirmBody((fix.accuracyM ?? 0).round())),
        actions: [
          TextButton(
            key: const Key('place_confirm_map'),
            onPressed: () => _openMap(fix.lat, fix.lon),
            child: Text(l10n.placeShowOnMap),
          ),
          TextButton(
            key: const Key('place_confirm_cancel'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.placeCancel),
          ),
          FilledButton(
            key: const Key('place_confirm_ok'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.placeConfirm),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _delete(String label) async {
    setState(() => _busy = label);
    final ok = await _service.remove(label);
    if (ok) await _reload();
    _say(ok ? widget.l10n.placeDeleted : widget.l10n.placeFailed, error: !ok);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showTitle) ...[
          Row(
            children: [
              const Icon(Icons.place_rounded, size: 20, color: SediGlass.ink),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.placesTitle,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        Text(
          l10n.placesHint,
          style: const TextStyle(color: AppTheme.textPrimary, fontSize: 12.5, height: 1.5),
        ),
        const SizedBox(height: 8),
        _row('home', Icons.home_rounded),
        const SizedBox(height: 8),
        _row('work', Icons.work_rounded),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _message!,
              key: const Key('places_message'),
              style: TextStyle(
                color: _messageIsError ? AppTheme.dangerRed : AppTheme.textPrimary,
                fontSize: 13,
              ),
            ),
          ),
      ],
    );
  }

  Widget _row(String label, IconData icon) {
    final l10n = widget.l10n;
    final isSet = _places.containsKey(label);
    final busy = _busy == label;
    return Row(
      children: [
        Icon(icon, size: 20, color: SediGlass.ink),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.placeName(label),
                style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14, fontWeight: FontWeight.w500),
              ),
              Text(
                isSet ? l10n.placeSet : l10n.placeNotSet,
                key: Key('place_status_$label'),
                style: const TextStyle(color: AppTheme.textPrimary, fontSize: 12),
              ),
            ],
          ),
        ),
        if (busy)
          const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
        else ...[
          TextButton(
            key: Key('place_set_$label'),
            onPressed: _busy == null ? () => _setHere(label) : null,
            child: Text(isSet ? l10n.placeReplaceHere : l10n.placeSetHere),
          ),
          if (isSet)
            IconButton(
              key: Key('place_delete_$label'),
              tooltip: l10n.placeDelete,
              onPressed: _busy == null ? () => _delete(label) : null,
              icon: const Icon(Icons.delete_outline_rounded, size: 20),
            ),
        ],
      ],
    );
  }
}
