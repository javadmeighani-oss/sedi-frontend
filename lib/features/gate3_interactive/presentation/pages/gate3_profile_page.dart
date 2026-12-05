import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/auth/auth_helper.dart';
import '../../../../core/auth/auth_otp_service.dart';
import '../../../../core/auth/auth_profile_service.dart';
import '../../../../core/copy/sedi_copy.dart';
import '../../../../core/locale/calendar_date_math.dart';
import '../../../../core/locale/sedi_locale_controller.dart';
import '../../../../core/profile/profile_snapshot_cache.dart';
import '../../../../core/profile/profile_snapshot_loader.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/sedi_glass.dart';
import '../../../../core/theme/sedi_palette.dart';
import '../../../../data/dto/auth/me_profile.dart';
import '../../../auth_otp/presentation/a2_phone_e164.dart';
import '../../../auth_otp/presentation/gate2_otp_input.dart';
import '../../models/gate3_interaction_state.dart';
import '../gate3_localization.dart';
import '../gate3_memory_l10n.dart';
import '../profile_language_change.dart';
import 'gate3_memory_page.dart';
import '../../../../services/plans/plans_service.dart';
import '../../../plans/presentation/pages/usage_page.dart';
import '../widgets/a3_destination_surface.dart';
import '../widgets/a3_page_app_bar.dart';
import '../widgets/gate3_profile_memory_control.dart';
import '../widgets/profile_identity_editor.dart';
import '../widgets/profile_language_picker.dart';
import '../widgets/profile_tile_grid.dart';
import '../widgets/sedi_hologram_orb.dart';
import '../widgets/sedi_scene_backdrop.dart';
import '../widgets/user_places_card.dart';

/// A3 Profile — user info, user summary, Memory & Privacy, Log out.
/// Pilot V1 (R-034/R-035): one glass screen, icons before words, the Sedi sphere beside the title.
class Gate3ProfilePage extends StatefulWidget {
  const Gate3ProfilePage({super.key, this.plansService});

  /// Test seam: the plan name on the «اشتراک من» tile comes from the usage read.
  final PlansService? plansService;

  @override
  State<Gate3ProfilePage> createState() => _Gate3ProfilePageState();
}

class _Gate3ProfilePageState extends State<Gate3ProfilePage> {
  final _profile = AuthProfileService();
  final _otp = AuthOtpService();
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _otpFocus = FocusNode();
  // R-150: the section pages of the mosaic are pushed routes; this notifier makes them rebuild when this state changes (an edited name, a refreshed summary, a phone step).
  final _rev = ValueNotifier<int>(0);

  // Painted at once from the snapshot cache (A1 already read /auth/me; A3 reads the rest in the background): the page
  // has no loading state (Javad 2026-10-31). The silent refresh below only updates what changed.
  MeProfileDto? _me = ProfileSnapshotCache.me;
  String _canonicalSummary = ProfileSnapshotCache.summary;
  String? _error;
  // R-151: the plan TYPE by name for the «اشتراک من» tile (null until the usage read answers; never guessed).
  String? _planName;
  String? _phoneFlowError;
  String? _phoneFlowSuccess;
  bool _changingPhone = false;
  bool _otpSent = false;
  bool _phoneBusy = false;
  String? _pendingNewPhone;
  A2CountryDialCode _dial = A2PhoneE164.defaultDialCode;

  Gate3Localization get _l10n =>
      Gate3Localization(SediLocaleController.instance.languageCode);

  @override
  void initState() {
    super.initState();
    _load(force: false);
    _loadPlanName();
  }

  Future<void> _loadPlanName() async {
    try {
      final r = await (widget.plansService ?? PlansService()).fetchUsage(SediLocaleController.instance.languageCode);
      final name = r.data?.planName.trim() ?? '';
      if (!mounted || name.isEmpty) return;
      setState(() => _planName = name);
    } catch (_) {
      // fail-open: the tile keeps its generic line
    }
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    _otpFocus.dispose();
    _rev.dispose();
    super.dispose();
  }

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _rev.value++;
  }

  /// Reads the profile, the summary and the memory switch together and refreshes SILENTLY (no spinner; the page is
  /// already filled from the cache). [force] starts a new read; the first call joins A3's background read if it is
  /// still running. A failed read keeps what is on screen; the error text shows only when there is nothing to show.
  Future<void> _load({bool force = true}) async {
    final result = await ProfileSnapshotLoader.refresh(
      summaryParser: canonicalProfileSummaryText,
      force: force,
    );
    if (!mounted) return;
    setState(() {
      final me = result.me;
      if (me != null) {
        _me = me;
        _error = null;
        final lang = me.preferredLanguage;
        if (lang != null && lang.isNotEmpty) {
          SediLocaleController.instance.reconcileFromBackendConfirmed(lang);
        }
      } else {
        _error = _me == null ? result.meError : null;
      }
      _canonicalSummary = ProfileSnapshotCache.summary;
    });
  }

  String _mapPhoneError(String? code, String? message) {
    final l10n = _l10n;
    switch ((code ?? '').toUpperCase()) {
      case 'PHONE_INVALID':
        return l10n.phoneInvalid;
      case 'PHONE_SAME':
        return l10n.phoneSame;
      case 'PHONE_DUPLICATE':
        return l10n.phoneDuplicate;
      case 'OTP_INVALID':
        return l10n.phoneOtpInvalid;
      case 'OTP_EXPIRED':
        return l10n.phoneOtpExpired;
      case 'OTP_RATE_LIMITED':
      case 'TOO_MANY_ATTEMPTS':
        return l10n.phoneOtpRateLimited;
      default:
        if (message != null && message.trim().isNotEmpty) return message;
        return l10n.phoneChangeNetworkError;
    }
  }

  Future<void> _requestPhoneOtp() async {
    final l10n = _l10n;
    final e164 = A2PhoneE164.normalize(
      nationalInput: _phoneCtrl.text,
      dialCode: _dial,
    );
    if (!A2PhoneE164.isValid(
      nationalInput: _phoneCtrl.text,
      dialCode: _dial,
    )) {
      setState(() => _phoneFlowError = l10n.phoneInvalid);
      return;
    }
    final current = (_me?.phone ?? '').trim();
    if (current.isNotEmpty && current == e164) {
      setState(() => _phoneFlowError = l10n.phoneSame);
      return;
    }

    setState(() {
      _phoneBusy = true;
      _phoneFlowError = null;
      _phoneFlowSuccess = null;
    });
    final lang = SediLocaleController.instance.languageCode;
    final res =
        await _otp.requestPhoneChangeOtp(newPhone: e164, language: lang);
    if (!mounted) return;
    setState(() {
      _phoneBusy = false;
      if (!res.ok) {
        _phoneFlowError = _mapPhoneError(res.error?.code, res.errorMessage);
        _otpSent = false;
        _pendingNewPhone = null;
      } else {
        _otpSent = true;
        _pendingNewPhone = e164;
        _otpCtrl.clear();
      }
    });
  }

  Future<void> _verifyPhoneOtp() async {
    final pending = _pendingNewPhone;
    if (pending == null || pending.isEmpty) return;
    final code = _otpCtrl.text.trim();
    setState(() {
      _phoneBusy = true;
      _phoneFlowError = null;
      _phoneFlowSuccess = null;
    });
    final res = await _otp.verifyPhoneChangeOtp(newPhone: pending, code: code);
    if (!mounted) return;
    if (!res.ok || res.data == null) {
      setState(() {
        _phoneBusy = false;
        _phoneFlowError = _mapPhoneError(res.error?.code, res.errorMessage);
      });
      return;
    }
    final meRes = await _profile.fetchMe(recoverSessionOn401: true);
    if (!mounted) return;
    setState(() {
      _phoneBusy = false;
      if (meRes.ok && meRes.data != null) {
        _me = meRes.data;
      } else {
        _me = res.data;
      }
      final fresh = _me;
      if (fresh != null) ProfileSnapshotCache.putMe(fresh);
      _changingPhone = false;
      _otpSent = false;
      _pendingNewPhone = null;
      _phoneCtrl.clear();
      _otpCtrl.clear();
      _phoneFlowSuccess = _l10n.phoneChangeSuccess;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = _l10n;
    final textDir = l10n.isRtl ? TextDirection.rtl : TextDirection.ltr;
    final top = MediaQuery.of(context).padding.top + kToolbarHeight + 8;
    return Directionality(
      textDirection: textDir,
      child: Scaffold(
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
                l10n.profileTitle,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: SediGlass.inkDeep,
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
            // No loading state: the cache paints the page at once; the pull-down refresh has its own indicator.
            // R-151: the logout box is OUTSIDE the scroll area, always at the bottom of the page (hidden only while the keyboard is up).
            Column(
              children: [
                Expanded(
                  child: RefreshIndicator(
                    color: AppTheme.gate2ButtonOlive,
                    onRefresh: _load,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(24, top, 24, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: A3DestinationCard(
                                child: Text(
                                  _error!,
                                  style: const TextStyle(color: AppTheme.dangerRed),
                                ),
                              ),
                            ),
                          // R-150: the profile is a MOSAIC - every section is one tile (see _tiles); a new section = one new entry.
                          ProfileTileGrid(tiles: _tiles(l10n)),
                        ],
                      ),
                    ),
                  ),
                ),
                if (MediaQuery.of(context).viewInsets.bottom == 0)
                  Padding(
                    padding: EdgeInsets.fromLTRB(24, 4, 24, MediaQuery.of(context).padding.bottom + 14),
                    child: _logoutButton(l10n),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ---- R-150: the mosaic ----

  Widget _live(Widget Function() build) =>
      ValueListenableBuilder<int>(valueListenable: _rev, builder: (_, __, ___) => build());

  /// One entry per profile section. To add a section later: add ONE [ProfileTileSpec] here (and its body widget); nothing else changes.
  List<ProfileTileSpec> _tiles(Gate3Localization l10n) {
    String t(String key) => SediCopy.t(key, SediLocaleController.instance.languageCode);
    return [
      // R-151: the user's details and the memory switch live INSIDE the mosaic (inline, editable in place), in this order.
      ProfileTileSpec(
        id: 'details',
        icon: Icons.person_outline_rounded,
        title: l10n.userInformationSection,
        subtitle: _me?.name ?? '',
        inline: true,
        page: (_) => _detailsCard(_l10n),
      ),
      ProfileTileSpec(
        id: 'privacy',
        icon: Icons.shield_outlined,
        title: t('profile.tile.privacy'),
        subtitle: t('profile.tile.privacy.sub'),
        inline: true,
        // Codex P2 (PR #48): the key follows the cached consent state, so a pull-to-refresh that finally reads it re-creates the control enabled.
        page: (_) => Gate3ProfileMemoryControl(
          key: ValueKey('memory_control_${ProfileSnapshotCache.memory?.granted}'),
          title: t('profile.tile.privacy'),
        ),
      ),
      ProfileTileSpec(
        id: 'plan',
        icon: Icons.workspace_premium_outlined,
        title: t('profile.tile.plan'),
        // R-151: the plan TYPE by name once it is known
        subtitle: _planName ?? t('profile.tile.plan.sub'),
        page: (_) => const ProfilePlanCard(),
      ),
      ProfileTileSpec(
        id: 'summary',
        icon: Icons.auto_awesome_outlined,
        title: l10n.userSummarySection,
        subtitle: t('profile.tile.summary.sub'),
        page: (_) => _live(() => _buildSummaryCard(_l10n)),
      ),
      ProfileTileSpec(
        id: 'memory',
        icon: Icons.history_rounded,
        title: l10n.memoryOpen,
        subtitle: t('profile.tile.memory.sub'),
        ownPage: true,
        page: (_) => const Gate3MemoryPage(),
      ),
      ProfileTileSpec(
        id: 'places',
        icon: Icons.place_outlined,
        title: l10n.placesTitle,
        subtitle: t('profile.tile.places.sub'),
        // R-130: home / work points for «near me» searches
        page: (_) => _glassCard(
          padding: const EdgeInsets.all(12),
          child: UserPlacesCard(l10n: _l10n, showTitle: false),
        ),
      ),
    ];
  }

  /// The user-details section: the name (editable), birth date, sex, language and the phone row.
  Widget _detailsCard(Gate3Localization l10n) {
    return Semantics(
      container: true,
      label: l10n.userInformationSection,
      child: _glassCard(
        strong: true,
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // The name is editable (Javad 2026-11-09): a pencil beside it, like the phone.
            Row(
              children: [
                Expanded(
                  child: Text(
                    _me?.name ?? '—',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.profileEditNameTitle,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  icon: const Icon(Icons.edit_outlined, size: 22, color: SediGlass.ink),
                  onPressed: _editName,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                _factTile(
                  icon: Icons.cake_outlined,
                  label: l10n.profileDobLabel,
                  value: _formatDob(_me),
                  forceLtr: true,
                  onTap: _editBirth,
                ),
                const SizedBox(width: 10),
                _factTile(
                  icon: _sexIcon(_me?.sex),
                  label: l10n.profileSexLabel,
                  value: l10n.profileSexValue(_me?.sex),
                  onTap: _editSex,
                ),
                const SizedBox(width: 10),
                _factTile(
                  // A globe (Javad 2026-10-31): the language tile is a graphic, not a letter.
                  icon: Icons.language_rounded,
                  label: l10n.profileLanguageLabel,
                  value: _formatLanguage(_me?.preferredLanguage),
                  onTap: _chooseLanguage,
                ),
              ],
            ),
            const SizedBox(height: 5),
            _phoneCard(l10n),
          ],
        ),
      ),
    );
  }

  // ---- glass building blocks (pilot V1, R-034) ----

  Widget _glassCard({
    required Widget child,
    required EdgeInsets padding,
    bool strong = false,
  }) {
    final radius = BorderRadius.circular(24);
    return SediGlass.blur(
      radius: radius,
      sigma: 18,
      child: DecoratedBox(
        decoration: SediGlass.card(radius, strong: strong),
        child: Padding(padding: padding, child: child),
      ),
    );
  }

  Widget _factTile({
    IconData? icon,
    Widget? leading,
    required String label,
    required String value,
    bool forceLtr = false,
    VoidCallback? onTap,
  }) {
    final tile = Container(
      padding: const EdgeInsets.fromLTRB(4, 5, 4, 4),
      decoration: SediGlass.tile(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          leading ?? Icon(icon, size: 22, color: SediGlass.ink),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  textDirection: forceLtr ? TextDirection.ltr : null,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: SediGlass.ink,
                  ),
                ),
                if (onTap != null)
                  const Icon(Icons.expand_more_rounded,
                      size: 18, color: SediGlass.ink),
              ],
            ),
          ),
        ],
      ),
    );
    return Expanded(
      child: Semantics(
        container: true,
        button: onTap != null,
        label: '$label: $value',
        excludeSemantics: true,
        onTap: onTap,
        child: onTap == null
            ? tile
            : GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: tile,
              ),
      ),
    );
  }

  Future<void> _chooseLanguage() async {
    final current = (_me?.preferredLanguage ??
            SediLocaleController.instance.languageCode)
        .toLowerCase();
    final picked = await ProfileLanguagePicker.show(context, current: current);
    if (picked == null || !mounted) return;
    final outcome = await ProfileLanguageChange.apply(
      current: current,
      selected: picked,
      patch: (u) => _profile.patchMe(u, recoverSessionOn401: true),
      locale: SediLocaleController.instance,
    );
    if (!mounted) return;
    if (outcome == ProfileLanguageOutcome.failed) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_l10n.profileLanguageChangeFailed)),
      );
      return;
    }
    if (outcome == ProfileLanguageOutcome.changed) {
      // The summary card is text Sedi writes in the account language: fetch it again.
      await _load();
    }
  }

  /// Sends one profile change (PATCH /auth/me) and refreshes the page; a failure shows one short message.
  Future<void> _saveIdentity(MeUpdateDto update) async {
    final res = await _profile.patchMe(update, recoverSessionOn401: true);
    if (!mounted) return;
    if (!res.ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_l10n.profileEditFailed)),
      );
      return;
    }
    await _load();
  }

  Future<void> _editName() async {
    final value = await ProfileIdentityEditor.editName(
      context,
      l10n: _l10n,
      current: _me?.name,
    );
    if (value == null || !mounted || value == _me?.name) return;
    await _saveIdentity(MeUpdateDto(name: value));
  }

  Future<void> _editSex() async {
    final value = await ProfileIdentityEditor.editSex(
      context,
      l10n: _l10n,
      current: _me?.sex,
    );
    if (value == null || !mounted || value == _me?.sex) return;
    await _saveIdentity(MeUpdateDto(sex: value));
  }

  Future<void> _editBirth() async {
    final me = _me;
    final value = await ProfileIdentityEditor.editBirth(
      context,
      l10n: _l10n,
      language: me?.preferredLanguage ?? SediLocaleController.instance.languageCode,
      calendarType: me?.calendarType,
      year: me?.birthYear,
      month: me?.birthMonth,
      day: me?.birthDay,
    );
    if (value == null || !mounted) return;
    await _saveIdentity(MeUpdateDto(
      calendarType: value.calendarType,
      birthYear: value.year,
      birthMonth: value.month,
      birthDay: value.day,
      dateOfBirth: value.isoDate,
    ));
  }

  IconData _sexIcon(String? sex) {
    switch ((sex ?? '').toLowerCase()) {
      case 'male':
        return Icons.male_rounded;
      case 'female':
        return Icons.female_rounded;
      default:
        return Icons.transgender_rounded;
    }
  }

  Widget _roundGlassButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onTap,
    double size = 34,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withOpacity(0.78),
                  Colors.white.withOpacity(0.30),
                ],
              ),
              border: Border.all(color: Colors.white.withOpacity(0.9)),
            ),
            child: Icon(icon, size: 20, color: SediGlass.ink),
          ),
        ),
      ),
    );
  }

  Widget _sphereButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onTap,
    bool busy = false,
    double size = 46,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: busy ? null : onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: size,
            height: size,
            decoration: SediGlass.pistachioSphere(),
            child: busy
                ? const Padding(
                    padding: EdgeInsets.all(13),
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: SediGlass.inkDeep,
                    ),
                  )
                : Icon(icon, size: 22, color: SediGlass.inkDeep),
          ),
        ),
      ),
    );
  }

  /// The active (editing) look: a lit pistachio ring around the box.
  BoxDecoration _activeBox() {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(26),
      color: Colors.white.withOpacity(0.82),
      border: Border.all(color: const Color(0xFF8FAE3E), width: 1.5),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF8FAE3E).withOpacity(0.28),
          spreadRadius: 4,
        ),
        BoxShadow(
          color: const Color(0xFF48551F).withOpacity(0.14),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    );
  }

  Widget _logoutButton(Gate3Localization l10n) {
    final radius = BorderRadius.circular(22);
    return SediGlass.blur(
      radius: radius,
      sigma: 14,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => AuthHelper.performLogout(context: context),
          borderRadius: radius,
          child: Container(
            // DEBT-156 class: a minimum, so a large accessibility font grows the pinned box instead of overflowing it.
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: SediGlass.card(radius),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.logout_rounded,
                    size: 24, color: SediPalette.skin700),
                const SizedBox(width: 10),
                Flexible(
                    child: Text(
                  l10n.logoutApp,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: SediPalette.skin700,
                  ),
                )),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---- phone: the number, then the edit box, then the code box under it ----

  Widget _phoneCard(Gate3Localization l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!_changingPhone)
          _phoneRow(l10n, number: _me?.phone ?? '—')
        else if (!_otpSent)
          _phoneEditBox(l10n)
        else ...[
          _phoneRow(l10n, number: _pendingNewPhone ?? '—', sent: true),
          const SizedBox(height: 10),
          _codeBox(l10n),
        ],
        if (_phoneFlowError != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded,
                    size: 18, color: AppTheme.dangerRed),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _phoneFlowError!,
                    style: const TextStyle(
                      color: AppTheme.dangerRed,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (_phoneFlowSuccess != null && !_changingPhone)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                const Icon(Icons.check_circle_outline_rounded,
                    size: 18, color: SediGlass.ink),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _phoneFlowSuccess!,
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// The closed row: phone icon, the number (always left-to-right), and the pencil right beside it.
  Widget _phoneRow(
    Gate3Localization l10n, {
    required String number,
    bool sent = false,
  }) {
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 6, 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withOpacity(0.62),
            Colors.white.withOpacity(0.22),
          ],
        ),
        // R-149: the frame round the number was faded - the same bold outline as every other card.
        border: Border.all(
            color: SediGlass.outline, width: SediGlass.outlineWidth),
      ),
      child: Row(
        children: [
          const Icon(Icons.phone_outlined, size: 26, color: SediGlass.ink),
          const SizedBox(width: 10),
          Expanded(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Padding(
                // room between the number and the pencil (Javad 2026-10-29: they were touching)
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  number,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          if (sent)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Icon(Icons.check_circle_outline_rounded,
                  size: 24, color: Color(0xFF5F7B22)),
            )
          else
            _sphereButton(
              icon: Icons.edit_outlined,
              tooltip: l10n.changePhone,
              size: 38,
              onTap: () => setState(() {
                _changingPhone = true;
                _phoneFlowError = null;
                _phoneFlowSuccess = null;
                _otpSent = false;
              }),
            ),
        ],
      ),
    );
  }

  void _cancelPhoneChange() {
    setState(() {
      _changingPhone = false;
      _otpSent = false;
      _pendingNewPhone = null;
      _phoneFlowError = null;
    });
  }

  /// The number box itself becomes the field (no panel): dial code + number, with cancel and send-code icons.
  Widget _phoneEditBox(Gate3Localization l10n) {
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 7, 8, 7),
      decoration: _activeBox(),
      child: Row(
        children: [
          const Icon(Icons.phone_outlined, size: 26, color: SediGlass.ink),
          const SizedBox(width: 8),
          Expanded(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                children: [
                  DropdownButtonHideUnderline(
                    child: DropdownButton<A2CountryDialCode>(
                      value: _dial,
                      isDense: true,
                      icon: const Icon(Icons.expand_more_rounded,
                          size: 18, color: SediGlass.ink),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                      items: A2PhoneE164.dialCodes
                          .map(
                            (c) => DropdownMenuItem(
                              value: c,
                              child: Text(c.displayDial),
                            ),
                          )
                          .toList(),
                      onChanged: _phoneBusy
                          ? null
                          : (v) {
                              if (v != null) setState(() => _dial = v);
                            },
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: TextField(
                      controller: _phoneCtrl,
                      enabled: !_phoneBusy,
                      autofocus: true,
                      keyboardType: TextInputType.phone,
                      cursorColor: SediGlass.ink,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                      decoration: const InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          _roundGlassButton(
            icon: Icons.close_rounded,
            tooltip: l10n.cancel,
            onTap: _phoneBusy ? null : _cancelPhoneChange,
          ),
          const SizedBox(width: 6),
          _sphereButton(
            icon: Icons.send_rounded,
            tooltip: l10n.sendPhoneOtp,
            busy: _phoneBusy,
            onTap: _requestPhoneOtp,
          ),
        ],
      ),
    );
  }

  /// The code box opens UNDER the number and closes after a successful verify (or cancel).
  Widget _codeBox(Gate3Localization l10n) {
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 7, 8, 7),
      decoration: _activeBox(),
      child: Row(
        children: [
          const Icon(Icons.verified_user_outlined,
              size: 26, color: SediGlass.ink),
          const SizedBox(width: 8),
          Expanded(
            child: Tooltip(
              message: l10n.otpCodeLabel,
              child: _codeField(),
            ),
          ),
          _roundGlassButton(
            icon: Icons.close_rounded,
            tooltip: l10n.cancel,
            onTap: _phoneBusy ? null : _cancelPhoneChange,
          ),
          const SizedBox(width: 6),
          _sphereButton(
            icon: Icons.check_rounded,
            tooltip: l10n.verifyPhoneOtp,
            busy: _phoneBusy,
            onTap: _verifyPhoneOtp,
          ),
        ],
      ),
    );
  }

  /// One field for the 6-digit code (digits only, autofill-ready), shown as a row of dots until typed.
  Widget _codeField() {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: TextField(
        controller: _otpCtrl,
        focusNode: _otpFocus,
        enabled: !_phoneBusy,
        autofocus: true,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        autofillHints: const [AutofillHints.oneTimeCode],
        cursorColor: SediGlass.ink,
        inputFormatters: [
          // ASCII, Persian and Arabic-Indic digits all become ASCII, capped at the code length.
          TextInputFormatter.withFunction((oldValue, newValue) {
            final digits = OtpInputHelper.sanitize(newValue.text);
            return TextEditingValue(
              text: digits,
              selection: TextSelection.collapsed(offset: digits.length),
            );
          }),
        ],
        style: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: 10,
          color: AppTheme.textPrimary,
        ),
        decoration: const InputDecoration(
          isDense: true,
          border: InputBorder.none,
          hintText: '\u2022\u2022\u2022\u2022\u2022\u2022',
          hintStyle: TextStyle(
            fontSize: 22,
            letterSpacing: 10,
            color: Color(0x5948551F),
          ),
          contentPadding: EdgeInsets.symmetric(vertical: 12),
        ),
        onSubmitted: (_) => _verifyPhoneOtp(),
      ),
    );
  }

  String _formatDob(MeProfileDto? me) {
    if (me == null) return '—';
    final lang = SediLocaleController.instance.languageCode;
    if (me.dateOfBirth != null && me.dateOfBirth!.isNotEmpty) {
      return CalendarDateMath.formatIsoForProfileDisplay(
        me.dateOfBirth!,
        lang,
      );
    }
    if (me.birthYear != null && me.birthMonth != null && me.birthDay != null) {
      final iso = '${me.birthYear!.toString().padLeft(4, '0')}-'
          '${me.birthMonth!.toString().padLeft(2, '0')}-'
          '${me.birthDay!.toString().padLeft(2, '0')}';
      return CalendarDateMath.formatIsoForProfileDisplay(iso, lang);
    }
    return '—';
  }

  String _formatLanguage(String? code) {
    switch ((code ?? '').toLowerCase()) {
      case 'fa':
        return 'فارسی';
      case 'ar':
        return 'العربية';
      case 'en':
        return 'English';
      default:
        return '—';
    }
  }

  /// Sedi's overall summary of the user: the whole paragraph, justified (R-150: it has its own mosaic page, so nothing is cut or collapsed).
  Widget _buildSummaryCard(Gate3Localization l10n) {
    final text = _canonicalSummary.trim();
    final body = text.isEmpty ? l10n.userSummaryEmpty : text;
    return _glassCard(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: SediGlass.tile(),
                child: const Icon(Icons.auto_awesome_outlined,
                    size: 21, color: SediGlass.ink),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.userSummarySection,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: SediGlass.inkDeep,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            body,
            textAlign: TextAlign.justify,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              height: 1.75,
            ),
          ),
        ],
      ),
    );
  }
}

/// Canonical user-facing summary from `/auth/me/profile-summary` data.
///
/// Contract: `{rows:[{key,status}], facts:[{key,value}], summary:String}`. `rows` are capability and plan-status codes
/// (never shown as prose) and `facts` is structured data for editing UIs. The card shows ONLY `summary`: one short,
/// human paragraph written by the backend about the user's overall status (R-020). An empty result shows the localized
/// empty state.
String canonicalProfileSummaryText(Object? data) {
  if (data is! Map) return '';
  final summary = data['summary'];
  if (summary is! String) return '';
  return summary.trim();
}
