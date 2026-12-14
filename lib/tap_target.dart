import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/card_surface.dart';
import 'package:prism_ui/theme_data.dart';

const kMinTouchTarget = 44.0;

/// Hands a touch in the room around a [TapTargetSlop] below it to that
/// control, past the bounds of everything between; `PrismApp` holds one.
class TapTargetHost extends SingleChildRenderObjectWidget {
  const TapTargetHost({super.key, super.child});

  @override
  RenderTapTargetHost createRenderObject(BuildContext context) =>
      RenderTapTargetHost();
}

/// Takes touches across [kMinTouchTarget] around [child] on touch themes,
/// leaving its layout; another control under the touch, or a nearer slop, wins.
class TapTargetSlop extends SingleChildRenderObjectWidget {
  const TapTargetSlop({super.key, this.enabled = true, super.child});

  final bool enabled;

  bool _enabledIn(BuildContext context) =>
      enabled && Theme.of(context).tapTargetSize == TapTargetSize.padded;

  @override
  RenderTapTargetSlop createRenderObject(BuildContext context) =>
      RenderTapTargetSlop(enabled: _enabledIn(context));

  @override
  void updateRenderObject(
    BuildContext context,
    RenderTapTargetSlop renderObject,
  ) {
    renderObject.enabled = _enabledIn(context);
  }
}

class RenderTapTargetSlop extends RenderProxyBox {
  RenderTapTargetSlop({required this.enabled});

  bool enabled;
  RenderTapTargetHost? _host;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    var node = parent;
    while (node != null && node is! RenderTapTargetHost) {
      node = node.parent;
    }
    _host = (node as RenderTapTargetHost?)?.._targets.add(this);
  }

  @override
  void detach() {
    _host?._targets.remove(this);
    _host = null;
    super.detach();
  }
}

class RenderTapTargetHost extends RenderProxyBox {
  final _targets = <RenderTapTargetSlop>{};

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (_nearestAround(position) case (final target, final rect)) {
      if (_redirects(target, position, rect.center)) {
        return super.hitTestChildren(result, position: rect.center);
      }
    }
    return super.hitTestChildren(result, position: position);
  }

  (RenderTapTargetSlop, Rect)? _nearestAround(Offset position) {
    (RenderTapTargetSlop, Rect)? nearest;
    var nearestDistance = double.infinity;
    for (final target in _targets) {
      if (!target.enabled || !target.hasSize) {
        continue;
      }
      final rect = MatrixUtils.transformRect(
        target.getTransformTo(this),
        Offset.zero & target.size,
      );
      final slop = Rect.fromCenter(
        center: rect.center,
        width: math.max(rect.width, kMinTouchTarget),
        height: math.max(rect.height, kMinTouchTarget),
      );
      if (!slop.contains(position)) {
        continue;
      }
      final dx = math.max(
        0.0,
        math.max(rect.left - position.dx, position.dx - rect.right),
      );
      final dy = math.max(
        0.0,
        math.max(rect.top - position.dy, position.dy - rect.bottom),
      );
      final distance = dx * dx + dy * dy;
      if (distance < nearestDistance) {
        nearestDistance = distance;
        nearest = (target, rect);
      }
    }
    return nearest;
  }

  /// Never over another control, nor to one a touch at its centre would not
  /// reach, so nothing under a page or a barrier is hit through its slop.
  bool _redirects(RenderTapTargetSlop target, Offset position, Offset center) {
    final ancestors = <RenderObject>{};
    for (RenderObject? node = target; node != null; node = node.parent) {
      ancestors.add(node);
    }
    final probe = BoxHitTestResult();
    super.hitTestChildren(probe, position: position);
    for (final entry in probe.path) {
      final hit = entry.target;
      if (hit is RenderObject && ancestors.contains(hit)) {
        if (identical(hit, target)) {
          return false;
        }
        continue;
      }
      if (RenderCardSurface.claimsPress(hit)) {
        return false;
      }
    }
    final reach = BoxHitTestResult();
    super.hitTestChildren(reach, position: center);
    return reach.path.any((entry) => identical(entry.target, target));
  }
}
