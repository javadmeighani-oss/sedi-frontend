import 'package:flutter/material.dart';

import '../../../../core/locale/sedi_locale_controller.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/sedi_glass.dart';
import '../../models/gate3_interaction_state.dart';
import '../gate3_localization.dart';
import 'a3_destination_surface.dart';
import 'a3_page_app_bar.dart';
import 'sedi_hologram_orb.dart';
import 'sedi_scene_backdrop.dart';

/// R-150 (Javad): the profile icon page is a MOSAIC. Every section of the profile is ONE tile of this registry; a tile shows its icon,
/// its title and one live line, and opens that section's own page. A new section later = ONE new [ProfileTileSpec] in the list the
/// profile page passes in - the grid, the section page frame and the navigation never change.
class ProfileTileSpec {
  /// Stable id (tests, analytics, future deep links).
  final String id;
  final IconData icon;
  final String title;

  /// One short live line under the title (a name, a state); may be empty.
  final String subtitle;

  /// A wide tile takes a whole row (the identity tile); the others sit two by two.
  final bool wide;

  /// The page the tile opens. Receives the tile's context so it can push a route of its own.
  final WidgetBuilder page;

  /// When true the tile opens [page] as it is (an existing full page such as «My memory»); otherwise [page] is the BODY of a
  /// [ProfileSectionPage] frame with this tile's title.
  final bool ownPage;

  /// R-151: an INLINE tile shows its body right in the mosaic (a full-width card, e.g. the user's details or the memory switch) and
  /// never navigates; [page] builds that body. It always takes a whole row.
  final bool inline;

  const ProfileTileSpec({
    required this.id,
    required this.icon,
    required this.title,
    required this.page,
    this.subtitle = '',
    this.wide = false,
    this.ownPage = false,
    this.inline = false,
  });
}

/// The mosaic: wide tiles take a row, the others pair up; every tile has the same height so the grid stays calm as it grows.
class ProfileTileGrid extends StatelessWidget {
  final List<ProfileTileSpec> tiles;
  final double tileHeight;

  const ProfileTileGrid({super.key, required this.tiles, this.tileHeight = 108});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    var i = 0;
    while (i < tiles.length) {
      final t = tiles[i];
      if (t.inline) {
        // R-151: the body is its own card; it fills the row and keeps the tile key for tests / deep links.
        rows.add(KeyedSubtree(key: Key('profile_tile_${t.id}'), child: Builder(builder: t.page)));
        rows.add(const SizedBox(height: 10));
        i += 1;
        continue;
      }
      final pair = !t.wide && i + 1 < tiles.length && !tiles[i + 1].wide && !tiles[i + 1].inline;
      rows.add(IntrinsicHeight(
          child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _ProfileTile(spec: t, height: tileHeight)),
          if (pair) ...[
            const SizedBox(width: 10),
            Expanded(child: _ProfileTile(spec: tiles[i + 1], height: tileHeight)),
          ] else if (!t.wide) ...[
            // an odd last tile keeps the width of a half tile
            const SizedBox(width: 10),
            const Expanded(child: SizedBox.shrink()),
          ],
        ],
      )));
      rows.add(const SizedBox(height: 10));
      i += pair ? 2 : 1;
    }
    if (rows.isNotEmpty) rows.removeLast();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }
}

class _ProfileTile extends StatelessWidget {
  final ProfileTileSpec spec;
  final double height;

  const _ProfileTile({required this.spec, required this.height});

  void _open(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (ctx) => spec.ownPage ? spec.page(ctx) : ProfileSectionPage(title: spec.title, child: spec.page(ctx)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(24);
    return Semantics(
      container: true,
      button: true,
      label: spec.subtitle.isEmpty ? spec.title : '${spec.title}: ${spec.subtitle}',
      excludeSemantics: true,
      onTap: () => _open(context),
      child: GestureDetector(
        key: Key('profile_tile_${spec.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _open(context),
        child: SediGlass.blur(
          radius: radius,
          sigma: 18,
          child: DecoratedBox(
            decoration: SediGlass.card(radius),
            // DEBT-156: [height] is a MINIMUM, so a large accessibility font grows the tile instead of overflowing it.
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: height),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: SediGlass.tile(),
                      child: Icon(spec.icon, size: 22, color: SediGlass.ink),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            spec.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: SediGlass.inkDeep),
                          ),
                          if (spec.subtitle.isNotEmpty)
                            Text(
                              spec.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The frame of every section page of the profile mosaic: the same back arrow, Sedi sphere on the START side of the title (R-035), scene
/// backdrop and scroll body as the profile page itself.
class ProfileSectionPage extends StatelessWidget {
  final String title;
  final Widget child;

  const ProfileSectionPage({super.key, required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final l10n = Gate3Localization(SediLocaleController.instance.languageCode);
    final top = MediaQuery.of(context).padding.top + kToolbarHeight + 8;
    return Directionality(
      textDirection: l10n.isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: A3DestinationSurface.canvas,
        extendBodyBehindAppBar: true,
        appBar: A3PageAppBar(
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SediHologramOrb(state: Gate3InteractionState.idle, diameter: 38, showRings: false, animate: false, keyedLogo: false),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: SediGlass.inkDeep),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.transparent,
        ),
        body: Stack(
          fit: StackFit.expand,
          children: [
            const SediSceneBackdrop(),
            SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(24, top, 24, 24),
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}
