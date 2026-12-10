import 'dart:math' as math;

import 'package:begzar/core/layout/app_layout.dart';
import 'package:begzar/core/theme/app_fonts.dart';
import 'package:begzar/modules/premium/presentation/premium_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

/// Which of the pass's three looks it wears.
enum PremiumPassTone {
  /// Signed in and entitled: the pass as a ticket, its stub holding the days.
  entitled,

  /// Signed in, never paid: an outline waiting to be filled.
  open,

  /// The subscription lapsed, or the account was disabled: the pass in red.
  lapsed,
}

String _passEmailDisplay(String email) {
  const max = AppLayout.premiumPassUserEmailMaxChars;
  if (email.length <= max) return email;
  return '${email.substring(0, max)}…';
}

/// One reading on the pass's stub: a caption over its value.
class PremiumPassStat {
  const PremiumPassStat({
    required this.label,
    required this.value,
    this.colour,
    this.figure = false,
  });

  final String label;
  final String value;

  /// The value's ink; the page's text when null.
  final Color? colour;

  /// Set large in the display face: the number the pass is read for.
  final bool figure;
}

/// The subscription drawn as a membership pass, at the top of the signed-in
/// account tab.
///
/// It is built like a ticket rather than lit like a poster: the plan and who
/// holds it above, and — on a live pass — a stub below a perforation, with
/// notches cut into the card's sides, holding what the pass is read for. No
/// glow, no rings, no light passing over it: the colour of the rim and the
/// word beside the plan say where the account stands.
///
/// What a pass with no live subscription says, and the way out of it, is the
/// caller's [body].
class PremiumPassCard extends StatelessWidget {
  const PremiumPassCard({
    super.key,
    required this.tone,
    required this.planLabel,
    required this.username,
    this.email,
    this.body,
    this.stub = const [],
    this.statusLabel,
    this.tierLabel,
    this.isBusy = false,
  });

  final PremiumPassTone tone;

  /// The plan, beside the crown: Premium, or Basic.
  final String planLabel;
  final String username;

  /// Shown under [username] when the server sent one and it is not the same
  /// text as the username.
  final String? email;

  /// Under the holder, for what the pass says beyond who holds it.
  final Widget? body;

  /// The readings on the stub, side by side. None, and the pass has no stub.
  final List<PremiumPassStat> stub;

  /// Where the account stands, opposite the plan.
  final String? statusLabel;

  /// A plain tag opposite the plan, for a pass with no live status.
  final String? tierLabel;

  /// Shows a spinner in the status's place while the account is re-read.
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final palette = PremiumPalette.of(context);
    // Letter-spacing pulls Persian's joined letters apart, so the tracked
    // plan label is a Latin-script treatment only.
    final tracked = Localizations.localeOf(context).languageCode != 'fa';
    final hue = switch (tone) {
      PremiumPassTone.entitled => palette.accent,
      PremiumPassTone.lapsed => palette.danger,
      PremiumPassTone.open => palette.inkMuted,
    };
    final hasStub = stub.isNotEmpty;
    final radius = AppLayout.premiumPassRadius.r;
    final notch = AppLayout.gap10.w;
    final rim = tone == PremiumPassTone.open
        ? palette.inkLineStrong
        : hue.withValues(alpha: 0.35);
    final dash = AppLayout.premiumPassDash.w;
    final gap = AppLayout.premiumPassDashGap.w;

    final top = Padding(
      padding: EdgeInsets.all(AppLayout.premiumPassPad.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(
            planLabel: planLabel,
            tracked: tracked,
            hue: hue,
            tone: tone,
            statusLabel: statusLabel,
            tierLabel: tierLabel,
            isBusy: isBusy,
          ),
          SizedBox(height: AppLayout.gap18.h),
          _Holder(username: username, email: email, hue: hue),
          ?body,
        ],
      ),
    );

    final face = _PassPiece(
      shape: _PassShape(
        part: hasStub ? _PassPart.top : _PassPart.whole,
        radius: radius,
        notch: notch,
      ),
      fill: tone == PremiumPassTone.open
          ? palette.inkSurface
          : Color.alphaBlend(
              hue.withValues(alpha: 0.10),
              palette.inkSurfaceRaised,
            ),
      rim: rim,
      dashed: tone == PremiumPassTone.open,
      dash: dash,
      gap: gap,
      child: top,
    );
    if (!hasStub) return face;

    // Two pieces, each cutting its half of the notches, so each takes the
    // height its own contents ask for: the stub grows with the reader's text
    // size rather than overflowing a fixed one.
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        face,
        _PassPiece(
          shape: _PassShape(part: _PassPart.stub, radius: radius, notch: notch),
          fill: Color.alphaBlend(
            hue.withValues(alpha: 0.05),
            palette.inkSurface,
          ),
          rim: rim,
          perforation: palette.inkLineStrong,
          dash: dash,
          gap: gap,
          child: _Stub(stats: stub),
        ),
      ],
    );
  }
}

/// The plan beside its crown, and where the account stands opposite it.
class _Header extends StatelessWidget {
  const _Header({
    required this.planLabel,
    required this.tracked,
    required this.hue,
    required this.tone,
    required this.statusLabel,
    required this.tierLabel,
    required this.isBusy,
  });

  final String planLabel;
  final bool tracked;
  final Color hue;
  final PremiumPassTone tone;
  final String? statusLabel;
  final String? tierLabel;
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final palette = PremiumPalette.of(context);
    final Widget? resting = statusLabel != null
        ? _Status(
            label: statusLabel!,
            colour: tone == PremiumPassTone.entitled ? palette.good : hue,
            icon: tone == PremiumPassTone.entitled
                ? Iconsax.verify
                : Iconsax.info_circle,
          )
        : tierLabel != null
        ? _TierTag(label: tierLabel!, tracked: tracked)
        : null;

    final Widget? trailing;
    if (isBusy) {
      // Held at the resting status's size, so nothing under it moves while
      // the account is re-read.
      trailing = Stack(
        alignment: AlignmentDirectional.centerEnd,
        children: [
          if (resting != null)
            Visibility(
              visible: false,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: resting,
            ),
          SizedBox.square(
            dimension: AppLayout.premiumPassSpinner.sp,
            child: CircularProgressIndicator(strokeWidth: 2, color: hue),
          ),
        ],
      );
    } else {
      trailing = resting;
    }

    return Row(
      children: [
        Icon(Iconsax.crown_1_copy, size: AppLayout.gap16.sp, color: hue),
        SizedBox(width: AppLayout.gap6.w),
        Expanded(
          // A plan name is a word, so the body face like the plan badge in
          // the app bar; the mono face is kept for the username below.
          child: Text(
            tracked ? planLabel.toUpperCase() : planLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppLayout.premiumPassLabel.sp,
              fontWeight: FontWeight.w700,
              letterSpacing: tracked
                  ? AppLayout.premiumPassLabelTracking
                  : null,
              color: hue,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Who holds the pass: their initial in a tile of the pass's hue, the
/// username, and the email when it says something the username does not.
class _Holder extends StatelessWidget {
  const _Holder({
    required this.username,
    required this.email,
    required this.hue,
  });

  final String username;
  final String? email;
  final Color hue;

  @override
  Widget build(BuildContext context) {
    final palette = PremiumPalette.of(context);
    final email = this.email?.trim();
    final showEmail =
        email != null && email.isNotEmpty && email != username.trim();
    final initial = username.trim().isEmpty
        ? '?'
        : username.trim().characters.first.toUpperCase();
    final tile = AppLayout.gap44.w;

    return Row(
      children: [
        Container(
          width: tile,
          height: tile,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: hue.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(AppLayout.gap12.r),
            border: Border.all(color: hue.withValues(alpha: 0.25)),
          ),
          child: Text(
            initial,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontFamily: displayFamilyOf(context),
              fontSize: AppLayout.text4xl.sp,
              fontWeight: FontWeight.w600,
              color: hue,
            ),
          ),
        ),
        SizedBox(width: AppLayout.gap12.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                username,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                // A username reads left to right in every locale.
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontFamily: monoFamilyOf(context),
                  fontSize: AppLayout.premiumPassUser.sp,
                  fontWeight: FontWeight.w600,
                  color: palette.inkText,
                ),
              ),
              if (showEmail) ...[
                SizedBox(height: AppLayout.gap3.h),
                Text(
                  _passEmailDisplay(email),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontFamily: monoFamilyOf(context),
                    fontSize: AppLayout.premiumPassCaption.sp,
                    color: palette.inkMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// The stub under the perforation: its readings side by side, a hairline
/// between each.
class _Stub extends StatelessWidget {
  const _Stub({required this.stats});

  final List<PremiumPassStat> stats;

  @override
  Widget build(BuildContext context) {
    final palette = PremiumPalette.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: AppLayout.premiumPassPad.w,
        vertical: AppLayout.gap14.h,
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, stat) in stats.indexed) ...[
              if (index > 0)
                Container(
                  width: 1,
                  margin: EdgeInsets.symmetric(horizontal: AppLayout.gap16.w),
                  color: palette.inkLine,
                ),
              Expanded(child: _StatCell(stat: stat)),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.stat});

  final PremiumPassStat stat;

  @override
  Widget build(BuildContext context) {
    final palette = PremiumPalette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          stat.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: AppLayout.textMd.sp,
            fontWeight: FontWeight.w500,
            color: palette.inkMuted,
          ),
        ),
        SizedBox(height: AppLayout.gap4.h),
        Text(
          stat.value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: stat.figure
              ? TextStyle(
                  fontFamily: displayFamilyOf(context),
                  fontSize: AppLayout.text6xl.sp,
                  fontWeight: FontWeight.w600,
                  height: 1,
                  color: stat.colour ?? palette.inkText,
                )
              : TextStyle(
                  fontFamily: monoFamilyOf(context),
                  fontSize: AppLayout.premiumPassDate.sp,
                  fontWeight: FontWeight.w500,
                  color: stat.colour ?? palette.inkText,
                ),
        ),
      ],
    );
  }
}

/// Where the account stands, as a glyph and a word in the state's colour.
class _Status extends StatelessWidget {
  const _Status({
    required this.label,
    required this.colour,
    required this.icon,
  });

  final String label;
  final Color colour;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: AppLayout.gap14.sp, color: colour),
        SizedBox(width: AppLayout.gap4.w),
        Text(
          label,
          style: TextStyle(
            fontSize: AppLayout.premiumPassChipLabel.sp,
            fontWeight: FontWeight.w600,
            color: colour,
          ),
        ),
      ],
    );
  }
}

/// Which piece of the pass a shape outlines.
enum _PassPart {
  /// A pass with no stub: one rounded card.
  whole,

  /// Above the perforation: rounded at the top, a half notch cut into each
  /// bottom corner.
  top,

  /// Below it: a half notch cut into each top corner, rounded at the bottom.
  stub,
}

/// A piece of the pass's outline: [fill] is the closed shape it is clipped
/// to, and [rim] the line drawn round it, open across the perforation so the
/// two pieces meet without a solid seam.
class _PassShape {
  const _PassShape({
    required this.part,
    required this.radius,
    required this.notch,
  });

  final _PassPart part;
  final double radius;
  final double notch;

  Path fill(Size size) => _trace(Offset.zero & size, closed: true);

  Path rim(Size size, double inset) =>
      _trace((Offset.zero & size).deflate(inset), closed: false);

  Path _trace(Rect b, {required bool closed}) {
    final r = Radius.circular(radius);
    final n = Radius.circular(notch);
    switch (part) {
      case _PassPart.whole:
        return Path()..addRRect(RRect.fromRectAndRadius(b, r));
      case _PassPart.top:
        // From the left notch round the top to the right one; the bottom
        // edge between them is the perforation.
        final path = Path()
          ..moveTo(b.left + notch, b.bottom)
          ..arcToPoint(
            Offset(b.left, b.bottom - notch),
            radius: n,
            clockwise: false,
          )
          ..lineTo(b.left, b.top + radius)
          ..arcToPoint(Offset(b.left + radius, b.top), radius: r)
          ..lineTo(b.right - radius, b.top)
          ..arcToPoint(Offset(b.right, b.top + radius), radius: r)
          ..lineTo(b.right, b.bottom - notch)
          ..arcToPoint(
            Offset(b.right - notch, b.bottom),
            radius: n,
            clockwise: false,
          );
        if (closed) path.close();
        return path;
      case _PassPart.stub:
        // From the right notch round the bottom to the left one; the top
        // edge between them is the perforation.
        final path = Path()
          ..moveTo(b.right - notch, b.top)
          ..arcToPoint(
            Offset(b.right, b.top + notch),
            radius: n,
            clockwise: false,
          )
          ..lineTo(b.right, b.bottom - radius)
          ..arcToPoint(Offset(b.right - radius, b.bottom), radius: r)
          ..lineTo(b.left + radius, b.bottom)
          ..arcToPoint(Offset(b.left, b.bottom - radius), radius: r)
          ..lineTo(b.left, b.top + notch)
          ..arcToPoint(
            Offset(b.left + notch, b.top),
            radius: n,
            clockwise: false,
          );
        if (closed) path.close();
        return path;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is _PassShape &&
      other.part == part &&
      other.radius == radius &&
      other.notch == notch;

  @override
  int get hashCode => Object.hash(part, radius, notch);
}

/// One piece of the pass: clipped to its shape, filled, rimmed, and — the
/// stub — perforated along its top.
class _PassPiece extends StatelessWidget {
  const _PassPiece({
    required this.shape,
    required this.fill,
    required this.rim,
    required this.dash,
    required this.gap,
    required this.child,
    this.dashed = false,
    this.perforation,
  });

  final _PassShape shape;
  final Color fill;
  final Color rim;
  final bool dashed;
  final double dash;
  final double gap;

  /// The dashed line along the piece's top edge, between the notches.
  final Color? perforation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipPath(
      clipper: _PassClipper(shape),
      child: CustomPaint(
        painter: _PassPainter(
          shape: shape,
          fill: fill,
          rim: rim,
          dashed: dashed,
          dash: dash,
          gap: gap,
          perforation: perforation,
        ),
        child: child,
      ),
    );
  }
}

class _PassClipper extends CustomClipper<Path> {
  const _PassClipper(this.shape);

  final _PassShape shape;

  @override
  Path getClip(Size size) => shape.fill(size);

  @override
  bool shouldReclip(_PassClipper oldClipper) => oldClipper.shape != shape;
}

class _PassPainter extends CustomPainter {
  const _PassPainter({
    required this.shape,
    required this.fill,
    required this.rim,
    required this.dashed,
    required this.dash,
    required this.gap,
    required this.perforation,
  });

  final _PassShape shape;
  final Color fill;
  final Color rim;
  final bool dashed;
  final double dash;
  final double gap;
  final Color? perforation;

  static const _stroke = 1.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = fill);

    final perforation = this.perforation;
    if (perforation != null) {
      final line = Paint()
        ..color = perforation
        ..strokeWidth = _stroke;
      final to = size.width - shape.notch - gap;
      for (var x = shape.notch + gap; x < to; x += dash + gap) {
        canvas.drawLine(Offset(x, 0), Offset(math.min(x + dash, to), 0), line);
      }
    }

    final outline = shape.rim(size, _stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..color = rim;
    if (!dashed) {
      canvas.drawPath(outline, paint);
      return;
    }
    for (final metric in outline.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_PassPainter old) =>
      old.shape != shape ||
      old.fill != fill ||
      old.rim != rim ||
      old.dashed != dashed ||
      old.dash != dash ||
      old.gap != gap ||
      old.perforation != perforation;
}

/// A plain outlined tag, for the plan a pass with no subscription is on.
class _TierTag extends StatelessWidget {
  const _TierTag({required this.label, required this.tracked});

  final String label;
  final bool tracked;

  @override
  Widget build(BuildContext context) {
    final palette = PremiumPalette.of(context);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppLayout.premiumPassTierPadH.w,
        vertical: AppLayout.premiumPassTierPadV.h,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppLayout.premiumPassTierRadius.r),
        border: Border.all(color: palette.inkLineStrong),
      ),
      child: Text(
        tracked ? label.toUpperCase() : label,
        style: TextStyle(
          fontSize: AppLayout.premiumPassTierLabel.sp,
          letterSpacing: tracked ? AppLayout.premiumPassTierTracking : null,
          color: palette.inkMuted,
        ),
      ),
    );
  }
}

/// A dashed rounded rim: the open pass's outline with nothing in it yet,
/// and the perks under the sign-in form.
class PremiumDashedRimPainter extends CustomPainter {
  const PremiumDashedRimPainter({
    required this.colour,
    required this.radius,
    required this.dash,
    required this.gap,
  });

  final Color colour;
  final double radius;
  final double dash;
  final double gap;

  static const _stroke = 1.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..color = colour;
    final rim = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(_stroke / 2),
      Radius.circular(radius),
    );

    for (final metric in (Path()..addRRect(rim)).computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + gap;
      }
    }
  }

  @override
  bool shouldRepaint(PremiumDashedRimPainter oldDelegate) =>
      oldDelegate.colour != colour ||
      oldDelegate.radius != radius ||
      oldDelegate.dash != dash ||
      oldDelegate.gap != gap;
}
