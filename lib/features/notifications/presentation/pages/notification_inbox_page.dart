import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/auth/user_identity_service.dart';
import '../../../../core/cache/page_snapshot_cache.dart';
import '../../../../core/locale/sedi_locale_controller.dart';
import '../../../../core/notifications/notification_action_coordinator.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/sedi_glass.dart';
import '../../../../core/theme/sedi_palette.dart';
import '../../../../core/widgets/app_states/app_error_state.dart';
import '../../../../core/widgets/app_states/app_loading_state.dart';
import '../../../../data/models/notification_item.dart';
import '../../../../core/navigation/app_gate_router.dart';
import '../../../../services/notifications/inbox_refresh_bus.dart';
import '../../../../services/notifications/notifications_service.dart';
import '../../../gate3_interactive/models/gate3_interaction_state.dart';
import '../../../gate3_interactive/presentation/widgets/a3_destination_surface.dart';
import '../../../gate3_interactive/presentation/widgets/a3_page_app_bar.dart';
import '../../../gate3_interactive/presentation/widgets/sedi_hologram_orb.dart';
import '../../../gate3_interactive/presentation/widgets/sedi_scene_backdrop.dart';
import '../notification_inbox_l10n.dart';
import '../widgets/dislike_reason_sheet.dart';

enum InboxFilter { all, unread }

class NotificationInboxPage extends StatefulWidget {
  const NotificationInboxPage({super.key});

  @override
  State<NotificationInboxPage> createState() => _NotificationInboxPageState();
}

class _NotificationInboxPageState extends State<NotificationInboxPage> {
  final NotificationsService _service = NotificationsService();
  final Set<int> _pendingReadIds = <int>{};
  final Set<int> _selectedIds = <int>{};
  final ScrollController _scrollController = ScrollController();

  List<NotificationItem> _items = const <NotificationItem>[];
  bool _loading = false;
  bool _refreshing = false;
  bool _loadingMore = false;
  bool _hasMore = false;
  bool _selectionMode = false;
  bool _hiding = false;
  bool _actionBusy = false;
  String? _nextCursor;
  String? _error;
  InboxFilter _filter = InboxFilter.all;
  StreamSubscription<void>? _refreshSub;

  NotificationInboxL10n get _l10n =>
      NotificationInboxL10n(SediLocaleController.instance.languageCode);

  @override
  void initState() {
    super.initState();
    SediLocaleController.instance.addListener(_onLocale);
    _scrollController.addListener(_onScroll);
    _refreshSub = InboxRefreshBus.instance.stream.listen((_) {
      _reload(soft: true);
    });
    // R-050: the first page seen last time paints at once; the fresh read replaces it behind it.
    final seen = PageSnapshotCache.get<_InboxFirstPage>(PageSnapshotCache.inbox);
    if (seen != null) {
      _items = seen.items;
      _nextCursor = seen.nextCursor;
      _hasMore = seen.hasMore;
    }
    _bootstrap(hasSeen: seen != null);
  }

  void _onLocale() {
    if (mounted) setState(() {});
  }

  Future<void> _bootstrap({bool hasSeen = false}) async {
    // The inbox read starts AT ONCE; the signed-in check runs beside it (it used to wait in front of the request).
    final idF = UserIdentityService.resolveUserId();
    final reloadF = _reload(soft: hasSeen);
    final userId = await idF;
    if (!mounted) return;
    if (userId == null) {
      AppGateRouter.goToLogin(context);
      return;
    }
    await reloadF;
  }

  @override
  void dispose() {
    SediLocaleController.instance.removeListener(_onLocale);
    _refreshSub?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_hasMore || _loadingMore || _loading) return;
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 240) {
      _loadMore();
    }
  }

  Future<void> _reload({bool soft = false}) async {
    if (_loading || _refreshing) return;
    if (soft) {
      _refreshing = true;
    } else {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    final resp = await _service.listInboxPage(
      unreadOnly: _filter == InboxFilter.unread,
      limit: 20,
    );
    if (!mounted) return;
    setState(() {
      _loading = false;
      _refreshing = false;
      if (resp.ok && resp.data != null) {
        _items = _dedupeById(resp.data!.items);
        _nextCursor = resp.data!.nextCursor;
        _hasMore = resp.data!.hasMore;
        _error = null;
        _selectedIds.removeWhere((id) => !_items.any((e) => e.id == id));
        if (_filter == InboxFilter.all) {
          PageSnapshotCache.put(
            PageSnapshotCache.inbox,
            _InboxFirstPage(_items, _nextCursor, _hasMore),
          );
        }
      } else {
        _error = resp.errorMessage;
      }
    });
  }

  Future<void> _loadMore() async {
    if (!_hasMore || _loadingMore || _nextCursor == null) return;
    setState(() => _loadingMore = true);
    final resp = await _service.listInboxPage(
      unreadOnly: _filter == InboxFilter.unread,
      limit: 20,
      cursor: _nextCursor,
    );
    if (!mounted) return;
    setState(() {
      _loadingMore = false;
      if (resp.ok && resp.data != null) {
        _items = _dedupeById([..._items, ...resp.data!.items]);
        _nextCursor = resp.data!.nextCursor;
        _hasMore = resp.data!.hasMore;
      }
    });
  }

  List<NotificationItem> _dedupeById(List<NotificationItem> list) {
    final byId = <int, NotificationItem>{};
    for (final item in list) {
      byId[item.id] = item;
    }
    final deduped = byId.values.toList()
      ..sort((a, b) {
        final aTs = a.sentAt ?? a.createdAt;
        final bTs = b.sentAt ?? b.createdAt;
        final cmp = bTs.compareTo(aTs);
        if (cmp != 0) return cmp;
        return b.id.compareTo(a.id);
      });
    return deduped;
  }

  void _enterSelection([int? seedId]) {
    setState(() {
      _selectionMode = true;
      if (seedId != null) _selectedIds.add(seedId);
    });
  }

  void _exitSelection() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  void _toggleSelected(int id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  Future<void> _deleteSelected() async {
    if (_hiding || _selectedIds.isEmpty) return;
    final l10n = _l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(l10n.deleteConfirmTitle),
          content: Text(l10n.deleteConfirmBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.cancelSelection),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l10n.deleteConfirmAction),
            ),
          ],
        );
      },
    );
    // Cancel leaves selection unchanged.
    if (confirmed != true) return;
    if (!mounted) return;

    setState(() => _hiding = true);
    final ids = _selectedIds.toList(growable: false);
    // Soft-hide only via POST /notifications/inbox/hide — never hard-deletes.
    final resp = await _service.hideInbox(ids);
    if (!mounted) return;
    setState(() => _hiding = false);
    if (!resp.ok) {
      _showMessage(l10n.hideFailed);
      return;
    }
    _exitSelection();
    InboxRefreshBus.instance.triggerDebounced();
    await _reload();
  }

  Future<void> _markReadOptimistic(NotificationItem item) async {
    if (item.isRead || _pendingReadIds.contains(item.id)) return;

    final previous = List<NotificationItem>.from(_items);
    setState(() {
      _pendingReadIds.add(item.id);
      _items = _items
          .map((e) => e.id == item.id ? e.copyWith(isRead: true) : e)
          .toList(growable: false);
    });

    final resp = await _service.markRead(item.id);
    if (!mounted) return;

    if (!resp.ok) {
      setState(() {
        _items = previous;
        _pendingReadIds.remove(item.id);
      });
      _showMessage(resp.errorMessage);
      return;
    }

    setState(() {
      _pendingReadIds.remove(item.id);
    });
    InboxRefreshBus.instance.triggerDebounced();
  }

  /// Dislike: the "why?" sheet opens AT ONCE (Javad 2026-10-31: no waiting). The server ACK and the list refresh run
  /// behind it; the reason is sent after the ACK. A failed ACK stays pending (retried by the drain) and says so.
  Future<void> _runDislike(NotificationItem item) async {
    setState(() => _actionBusy = true);
    final acked = NotificationActionCoordinator.submit(
      notificationId: item.id,
      actionId: 'dislike',
      showTrayProcessing: false,
    );
    setState(() {
      _items = _items
          .map((e) => e.id == item.id ? e.copyWith(isRead: true, hasUserResponse: true) : e)
          .toList(growable: false);
    });
    final picked = await showDislikeReasonSheet(context, _l10n);
    final ok = await acked;
    if (!mounted) return;
    setState(() => _actionBusy = false);
    if (!ok) _showMessage(_l10n.actionFailed);
    InboxRefreshBus.instance.triggerDebounced();
    if (ok && picked != null) await _service.sendDislikeReason(item.id, picked);
    if (mounted) await _reload(soft: true);
  }

  Future<void> _runDetailAction(NotificationItem item, String actionId) async {
    if (_actionBusy) return;
    if (actionId == 'dislike') {
      await _runDislike(item);
      return;
    }
    setState(() => _actionBusy = true);
    final ok = await NotificationActionCoordinator.submit(
      notificationId: item.id,
      actionId: actionId,
      // Inbox detail already has UI busy state; skip tray processing rewrite.
      showTrayProcessing: false,
    );
    if (!mounted) return;
    setState(() => _actionBusy = false);
    if (!ok) {
      _showMessage(_l10n.actionFailed);
      return;
    }
    // Successful Like/Dislike/Talk → immediate read+responded styling + refresh.
    setState(() {
      _items = _items
          .map(
            (e) => e.id == item.id
                ? e.copyWith(isRead: true, hasUserResponse: true)
                : e,
          )
          .toList(growable: false);
    });
    InboxRefreshBus.instance.triggerDebounced();
    await _reload(soft: true);
  }

  Future<void> _openDetails(
    NotificationItem item,
    NotificationInboxL10n l10n,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.backgroundWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTheme.radiusLarge),
        ),
      ),
      builder: (context) {
        final media = MediaQuery.of(context);
        final maxHeight = media.size.height * 0.85;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: 24 + media.viewInsets.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _categoryPill(item, l10n),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title.isEmpty
                                ? l10n.fallbackTitle
                                : item.title,
                            style: const TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            item.body.trim().isEmpty
                                ? l10n.noDetails
                                : item.body,
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 15,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            l10n.relativeTime(item.sentAt ?? item.createdAt),
                            style: TextStyle(
                              color: AppTheme.textSecondary.withOpacity(0.85),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: _actionBusy
                            ? null
                            : () async {
                                Navigator.of(context).pop();
                                await _runDetailAction(item, 'like');
                              },
                        child: Text(l10n.likeAction),
                      ),
                      OutlinedButton(
                        onPressed: _actionBusy
                            ? null
                            : () async {
                                Navigator.of(context).pop();
                                await _runDetailAction(item, 'dislike');
                              },
                        child: Text(l10n.dislikeAction),
                      ),
                      FilledButton(
                        onPressed: _actionBusy
                            ? null
                            : () async {
                                Navigator.of(context).pop();
                                await _runDetailAction(item, 'open_chat');
                              },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.ctaFill,
                          foregroundColor: AppTheme.ctaText,
                        ),
                        child: Text(l10n.talkToSedi),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      onPressed: item.isRead
                          ? null
                          : () async {
                              Navigator.of(context).pop();
                              await _markReadOptimistic(item);
                            },
                      style: TextButton.styleFrom(
                        foregroundColor: AppTheme.textSecondary,
                      ),
                      child: Text(l10n.markAsRead),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _displayBody(NotificationItem item, NotificationInboxL10n l10n) {
    if (item.body.trim().isNotEmpty) return item.body.trim();
    return l10n.noDetails;
  }

  String _categorySource(NotificationItem item) {
    final meta = item.metadata;
    if (meta != null) {
      final cat = meta['category'] ?? meta['gate4_category'];
      if (cat != null && cat.toString().trim().isNotEmpty) {
        return cat.toString();
      }
    }
    return item.channel;
  }

  Widget _categoryPill(NotificationItem item, NotificationInboxL10n l10n) {
    final label = l10n.categoryLabel(_categorySource(item));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.7),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: SediGlass.ink,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppTheme.primaryBlack),
    );
  }

  DateTime _dayOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  String _groupLabel(DateTime ts, NotificationInboxL10n l10n) {
    final now = DateTime.now();
    final today = _dayOnly(now);
    final day = _dayOnly(ts.toLocal());
    if (day == today) return l10n.groupToday;
    if (day == today.subtract(const Duration(days: 1))) {
      return l10n.groupYesterday;
    }
    final m = day.month.toString().padLeft(2, '0');
    final d = day.day.toString().padLeft(2, '0');
    return '${day.year}-$m-$d';
  }

  List<({String label, List<NotificationItem> items})> _groupedItems(
    NotificationInboxL10n l10n,
  ) {
    final groups = <String, List<NotificationItem>>{};
    final order = <String>[];
    for (final item in _items) {
      final label = _groupLabel(item.sentAt ?? item.createdAt, l10n);
      if (!groups.containsKey(label)) {
        groups[label] = <NotificationItem>[];
        order.add(label);
      }
      groups[label]!.add(item);
    }
    return [for (final label in order) (label: label, items: groups[label]!)];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = _l10n;
    final top = MediaQuery.of(context).padding.top + kToolbarHeight;
    Widget page = Scaffold(
      backgroundColor: A3DestinationSurface.canvas,
      extendBodyBehindAppBar: true,
      appBar: A3PageAppBar(
        // R-035: the small Sedi sphere sits on the START side of the title (right in fa/ar, left in en).
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SediHologramOrb(
              state: Gate3InteractionState.idle,
              diameter: 38,
              showRings: false,
              animate: false,
              keyedLogo: false,
            ),
            const SizedBox(width: 10),
            Text(
              l10n.title,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: SediGlass.inkDeep,
              ),
            ),
          ],
        ),
        backgroundColor: Colors.transparent,
        foregroundColor: AppTheme.textPrimary,
        actions: [
          // Selection mode: Cancel only. Standalone Select removed —
          // Delete chip in the top filter row enters selection mode.
          if (_selectionMode)
            TextButton(
              onPressed: _hiding ? null : _exitSelection,
              child: Text(l10n.cancelSelection),
            ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const SediSceneBackdrop(),
          Padding(
            padding: EdgeInsets.only(top: top),
            child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: Row(
              children: [
                _filterChip(
                  label: l10n.filterAll,
                  selected: _filter == InboxFilter.all && !_selectionMode,
                  onTap: () {
                    if (_selectionMode) return;
                    if (_filter == InboxFilter.all) return;
                    setState(() => _filter = InboxFilter.all);
                    _reload();
                  },
                ),
                const SizedBox(width: 8),
                _filterChip(
                  label: l10n.filterUnread,
                  selected: _filter == InboxFilter.unread && !_selectionMode,
                  onTap: () {
                    if (_selectionMode) return;
                    if (_filter == InboxFilter.unread) return;
                    setState(() => _filter = InboxFilter.unread);
                    _reload();
                  },
                ),
                const SizedBox(width: 8),
                _filterChip(
                  label: l10n.filterDelete,
                  selected: _selectionMode,
                  onTap: () {
                    if (_selectionMode) return;
                    _enterSelection();
                  },
                ),
              ],
            ),
          ),
          if (_selectionMode)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SizedBox(
                width: double.infinity,
                // Single Delete-selected action; soft-hide only (Javad 2026-10-28: solid once something is selected).
                child: _deleteSelectedButton(l10n),
              ),
            ),
          Expanded(child: _buildBody(l10n)),
        ],
            ),
          ),
        ],
      ),
    );

    return Directionality(
      textDirection: l10n.isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: page,
    );
  }

  Widget _deleteSelectedButton(NotificationInboxL10n l10n) {
    final label = Text(l10n.deleteSelected);
    if (_hiding || _selectedIds.isEmpty) {
      return OutlinedButton(onPressed: null, child: label);
    }
    // Something is selected: the button turns solid (deep wine) so the user feels the action is ready.
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: SediPalette.skin700,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(48),
      ),
      onPressed: _deleteSelected,
      child: label,
    );
  }

  Widget _filterChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: selected
            ? SediGlass.pistachioSphere().copyWith(
                shape: BoxShape.rectangle,
                borderRadius: BorderRadius.circular(999),
              )
            : BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Colors.white.withOpacity(0.78), Colors.white.withOpacity(0.32)],
                ),
                border: Border.all(color: Colors.white.withOpacity(0.92)),
              ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? SediGlass.inkDeep : SediGlass.ink,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _buildBody(NotificationInboxL10n l10n) {
    if (_loading) {
      return AppLoadingState(label: l10n.loading);
    }
    if (_error != null && _items.isEmpty) {
      return AppErrorState(message: _error!, onRetry: _reload);
    }
    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _reload,
        color: AppTheme.primaryBlack,
        child: ListView(
          children: [
            const SizedBox(height: 120),
            A3DestinationCard(
              child: Column(
                children: [
                  Text(
                    l10n.emptyTitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: SediGlass.inkDeep),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.emptySubtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14, height: 1.7, fontWeight: FontWeight.w600, color: SediGlass.ink),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final groups = _groupedItems(l10n);
    final rows = <Widget>[];
    for (final group in groups) {
      rows.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 10, 2, 6),
          child: Text(
            group.label,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
      for (final item in group.items) {
        rows.add(_buildItemCard(item, l10n));
      }
    }
    if (_loadingMore) {
      rows.add(
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _reload,
      color: AppTheme.primaryBlack,
      child: ListView(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 20),
        children: rows,
      ),
    );
  }

  Widget _buildItemCard(NotificationItem item, NotificationInboxL10n l10n) {
    // Attention = unread OR missing explicit user response (READ alone insufficient).
    final effectiveRead = item.isRead || _pendingReadIds.contains(item.id);
    final displayAttention = !effectiveRead || !item.hasUserResponse;
    final selected = _selectedIds.contains(item.id);
    // Dedicated selection gutter (>=48dp) — LTR physical left / RTL physical right
    // via Directionality + Row start placement. Does not overlap category/content.
    const selectionGutterWidth = 48.0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () async {
          if (_selectionMode) {
            _toggleSelected(item.id);
            return;
          }
          // Card tap opens detail ONLY — does not mark read.
          await _openDetails(item, l10n);
        },
        onLongPress: () {
          if (_selectionMode) {
            _toggleSelected(item.id);
          } else {
            _enterSelection(item.id);
          }
        },
        child: Container(
        padding: const EdgeInsets.all(14),
        decoration: SediGlass.cardGreen(BorderRadius.circular(24), strong: displayAttention),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_selectionMode)
              SizedBox(
                width: selectionGutterWidth,
                height: selectionGutterWidth,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: selectionGutterWidth,
                    minHeight: selectionGutterWidth,
                  ),
                  iconSize: 28,
                  onPressed: () => _toggleSelected(item.id),
                  icon: Icon(
                    selected
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    color: selected
                        ? AppTheme.gate2ButtonOlive
                        : AppTheme.textSecondary,
                    size: 28,
                  ),
                ),
              ),
            // Hologram avatar (static frame — no Ticker per list row).
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: SediHologramOrb(
                state: Gate3InteractionState.idle,
                diameter: 44,
                showRings: false,
                animate: false,
                keyedLogo: false,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _categoryPill(item, l10n),
                      const Spacer(),
                      if (displayAttention)
                        Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            color: Color(0xFF5F7B22),
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    item.title.isEmpty ? l10n.fallbackTitle : item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: SediGlass.inkDeep,
                      fontSize: 16,
                      fontWeight: displayAttention
                          ? FontWeight.w800
                          : FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _displayBody(item, l10n),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.justify,
                    style: TextStyle(
                      color: SediGlass.ink,
                      fontSize: 14,
                      height: 1.65,
                      fontWeight: displayAttention
                          ? FontWeight.w600
                          : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l10n.relativeTime(item.sentAt ?? item.createdAt),
                    style: TextStyle(
                      color: SediGlass.ink.withOpacity(0.75),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}

/// The first inbox page as last seen (R-050).
class _InboxFirstPage {
  final List<NotificationItem> items;
  final String? nextCursor;
  final bool hasMore;
  const _InboxFirstPage(this.items, this.nextCursor, this.hasMore);
}
