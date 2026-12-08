import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:sanga_ride/controller/rider/trip/extend_trip_controller.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/trip/widgets/trip_page_gate.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

class ExtendTripScreen extends StatefulWidget {
  const ExtendTripScreen({super.key, required this.tripId});

  final String tripId;

  @override
  State<ExtendTripScreen> createState() => _ExtendTripScreenState();
}

class _ExtendTripScreenState extends State<ExtendTripScreen> {
  static const String _title = 'Extend your booking';

  final _extend = Get.find<ExtendTripController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _extend.open(widget.tripId));
  }

  Future<void> _confirm() async {
    final isDone = await _extend.confirm();
    if (isDone && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return TripPageGate(
      tripId: widget.tripId,
      title: _title,
      child: Obx(
        () => SangaPageLayout(
          title: _title,
          footer: SangaButton.primary(
            label: 'Ask my driver',
            isLoading: _extend.isApplying.value,
            onPressed: _extend.canConfirm ? _confirm : null,
          ),
          children: [_body()],
        ),
      ),
    );
  }

  Widget _body() {
    if (!_extend.canExtendAtAll) {
      return const SangaNotice(
        message: 'Your booking is already as long as it can be.',
        tone: SangaTone.neutral,
        icon: Icons.info_outline_rounded,
      );
    }
    final minutes = _extend.minutes.value;
    final quote = _extend.quote.value;
    final problem = _extend.problem.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.md,
      children: [
        Row(
          children: [
            Expanded(child: Text('+${ExtendOptions.label(minutes)}', style: SangaTextStyles.cardTitle)),
            SangaCounter(
              value: minutes ~/ ExtendOptions.stepMinutes,
              min: 1,
              max: _extend.maxMinutes.value ~/ ExtendOptions.stepMinutes,
              showsValue: false,
              onChanged: (steps) => _extend.setMinutes(steps * ExtendOptions.stepMinutes),
            ),
          ],
        ),
        if (_extend.isQuoting.value)
          const SangaSkeleton.heights([68])
        else if (quote != null)
          SangaOptionCard(
            leading: const SangaIconBadge(child: Icon(Icons.more_time_rounded)),
            title: quote.summary,
            value: quote.added.format(),
            isSelected: true,
            onTap: () {},
          )
        else if (problem != null)
          SangaNotice(message: problem, tone: SangaTone.warning, icon: Icons.error_outline_rounded),
        if (problem != null && !_extend.isQuoting.value)
          SangaButton.outline(label: 'Try again', onPressed: _extend.retry),
        const SangaNotice(
          message: 'Your driver has a minute to accept. You’re only charged if they say yes.',
          tone: SangaTone.neutral,
          icon: Icons.info_outline_rounded,
        ),
      ],
    );
  }
}
