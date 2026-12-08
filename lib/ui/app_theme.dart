import 'package:flutter/material.dart';

/// Family name of the bundled UI font (pubspec `flutter.fonts`).
const String kUiFont = 'HankenGrotesk';

/// Family name of the bundled display font, used only for the card title and
/// the full-card headline.
const String kDisplayFont = 'BowlbyOneSC';

/// Snackbar surface (not part of the token table).
const Color kInverseSurface = Color(0xFF1B2A47);

/// The soft halo around the worker's position dot: `brand` at 18%.
const Color kPositionHalo = Color(0x2E1E4FA1);

/// Scrim over the QR camera: black at 60% (spec section 6.4).
const Color kScanScrim = Color(0x99000000);

/// Brackets, scan line and copy over the QR camera (spec section 6.4).
const Color kScanOverlayWhite = Color(0xFFFFFFFF);

/// Photo-camera chrome (spec section 6.5; prototype 05-camera-fotos).
/// Page behind the viewfinder.
const Color kCameraChrome = Color(0xFF121211);

/// The thumbnail dock: chrome at 88%.
const Color kCameraDock = Color(0xE0121211);

/// Fade under the title bar: chrome at 85%, fading to nothing.
const Color kCameraTopFade = Color(0xD9121211);

/// Disabled "Pronto" fill: white at 12%.
const Color kCameraControlFill = Color(0x1FFAFAF8);

/// Disabled "Pronto" outline: white at 18%.
const Color kCameraControlLine = Color(0x2EFAFAF8);

/// Dashed outline of a pending-photo slot: white at 55%.
const Color kCameraSlotLine = Color(0x8CFAFAF8);

/// Secondary copy on the dock (hints, "Falta n").
const Color kCameraSoftText = Color(0xFFD8D8D2);

/// Label of a disabled "Pronto".
const Color kCameraDisabledText = Color(0xFFA3A39C);

/// Field-app colour tokens (spec section 6.1). Read with
/// `Theme.of(context).extension<FieldPalette>()!`.
@immutable
class FieldPalette extends ThemeExtension<FieldPalette> {
  const FieldPalette({
    required this.paper,
    required this.card,
    required this.white,
    required this.ink,
    required this.muted,
    required this.moss,
    required this.rule,
    required this.brick,
    required this.brand,
    required this.brandSoft,
    required this.gold,
    required this.goldDeep,
    required this.mapGround,
    required this.mapRoad,
    required this.mapBuilding,
  });

  static const FieldPalette light = FieldPalette(
    paper: Color(0xFFEEF2F8),
    card: Color(0xFFDCE5F2),
    white: Color(0xFFFBFCFE),
    ink: Color(0xFF14213D),
    muted: Color(0xFF4A5870),
    moss: Color(0xFF17744D),
    rule: Color(0xFFB9C6DA),
    brick: Color(0xFFC2402A),
    brand: Color(0xFF1E4FA1),
    brandSoft: Color(0xFFD5E2F6),
    gold: Color(0xFFF2B01E),
    goldDeep: Color(0xFF8A5A00),
    mapGround: Color(0xFFE8EBEF),
    mapRoad: Color(0xFFF7F9FC),
    mapBuilding: Color(0xFFD5DAE2),
  );

  final Color paper;
  final Color card;
  final Color white;
  final Color ink;
  final Color muted;
  final Color moss;
  final Color rule;
  final Color brick;

  /// The institutional blue: actions, the route to follow, the worker, the
  /// pending pins. The one colour that means "this is for you to act on".
  final Color brand;

  /// A tint of [brand] for selected surfaces (the open tab's pill).
  final Color brandSoft;

  /// The reward colour: the day's progress, the streak, achievements, the
  /// next building's ring. A fill only — on paper it fails text contrast, so
  /// it never carries words there; use [goldDeep] for a gold-toned outline
  /// or text on light surfaces.
  final Color gold;
  final Color goldDeep;
  final Color mapGround;
  final Color mapRoad;
  final Color mapBuilding;

  /// The halo around the worker's dot on the map (not a token of its own:
  /// `ink` at 13%).
  Color get positionHalo => kPositionHalo;

  @override
  FieldPalette copyWith({
    Color? paper,
    Color? card,
    Color? white,
    Color? ink,
    Color? muted,
    Color? moss,
    Color? rule,
    Color? brick,
    Color? brand,
    Color? brandSoft,
    Color? gold,
    Color? goldDeep,
    Color? mapGround,
    Color? mapRoad,
    Color? mapBuilding,
  }) => FieldPalette(
    paper: paper ?? this.paper,
    card: card ?? this.card,
    white: white ?? this.white,
    ink: ink ?? this.ink,
    muted: muted ?? this.muted,
    moss: moss ?? this.moss,
    rule: rule ?? this.rule,
    brick: brick ?? this.brick,
    brand: brand ?? this.brand,
    brandSoft: brandSoft ?? this.brandSoft,
    gold: gold ?? this.gold,
    goldDeep: goldDeep ?? this.goldDeep,
    mapGround: mapGround ?? this.mapGround,
    mapRoad: mapRoad ?? this.mapRoad,
    mapBuilding: mapBuilding ?? this.mapBuilding,
  );

  @override
  FieldPalette lerp(ThemeExtension<FieldPalette>? other, double t) {
    if (other is! FieldPalette) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return FieldPalette(
      paper: l(paper, other.paper),
      card: l(card, other.card),
      white: l(white, other.white),
      ink: l(ink, other.ink),
      muted: l(muted, other.muted),
      moss: l(moss, other.moss),
      rule: l(rule, other.rule),
      brick: l(brick, other.brick),
      brand: l(brand, other.brand),
      brandSoft: l(brandSoft, other.brandSoft),
      gold: l(gold, other.gold),
      goldDeep: l(goldDeep, other.goldDeep),
      mapGround: l(mapGround, other.mapGround),
      mapRoad: l(mapRoad, other.mapRoad),
      mapBuilding: l(mapBuilding, other.mapBuilding),
    );
  }
}

/// The app theme. Built once and handed back as the same object: the
/// navigation bar's state-dependent styles are closures, and a theme that is
/// new on every call is never equal to the last, which makes `MaterialApp`
/// animate a theme change on every rebuild of the root.
///
///     MaterialApp.router(theme: buildAppTheme(), ...)
ThemeData buildAppTheme() => _theme ??= _buildAppTheme();

ThemeData? _theme;

ThemeData _buildAppTheme() {
  const p = FieldPalette.light;
  final scheme = ColorScheme(
    brightness: Brightness.light,
    primary: p.brand,
    onPrimary: p.white,
    primaryContainer: p.brandSoft,
    onPrimaryContainer: p.brand,
    secondary: p.moss,
    onSecondary: p.white,
    secondaryContainer: p.brandSoft,
    onSecondaryContainer: p.brand,
    tertiary: p.gold,
    onTertiary: p.ink,
    error: p.brick,
    onError: p.white,
    surface: p.paper,
    onSurface: p.ink,
    onSurfaceVariant: p.muted,
    surfaceContainerLowest: p.white,
    surfaceContainerLow: p.paper,
    surfaceContainer: p.card,
    surfaceContainerHigh: p.card,
    surfaceContainerHighest: p.card,
    outline: p.rule,
    outlineVariant: p.rule,
    inverseSurface: kInverseSurface,
    onInverseSurface: p.white,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.paper,
    fontFamily: kUiFont,
    extensions: const [p],
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: kUiFont,
      bodyColor: p.ink,
      displayColor: p.ink,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.brand,
        foregroundColor: p.white,
        // Material's default disabled fill is onSurface at 12%, which lets the
        // map show through the start button; use an opaque pair instead.
        disabledBackgroundColor: p.rule,
        disabledForegroundColor: p.ink,
        minimumSize: const Size.fromHeight(56),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(
          fontFamily: kUiFont,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    // The open tab sits in a soft brand pill with a brand icon.
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.white,
      indicatorColor: p.brandSoft,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? p.brand : p.muted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: kUiFont,
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? p.brand : p.muted,
        ),
      ),
    ),
    // A screen pushed over another fades forward instead of the stock zoom.
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      },
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: kInverseSurface,
      actionTextColor: p.white,
      contentTextStyle: TextStyle(fontFamily: kUiFont, color: p.white),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.paper,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
  );
}
