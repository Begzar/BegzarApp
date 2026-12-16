import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether this launch has reached home, past the questions asked before it.
class HomeArrivalNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void arrived() => state = true;
}

final homeArrivalProvider = NotifierProvider<HomeArrivalNotifier, bool>(
  HomeArrivalNotifier.new,
);

/// Says so once [child], home, has drawn its first frame.
class HomeArrival extends ConsumerStatefulWidget {
  const HomeArrival({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<HomeArrival> createState() => _HomeArrivalState();
}

class _HomeArrivalState extends ConsumerState<HomeArrival> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(homeArrivalProvider.notifier).arrived();
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
