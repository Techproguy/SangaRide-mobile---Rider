import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sanga_ride/controller/rider/trip/trip_products_controller.dart';
import 'package:sanga_ride/core/format/countdown_format.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

Future<bool> showEndHereSheet(BuildContext context, String tripId) async {
  final ended = await showSangaSheet<bool>(
    isFrosted: true,
    context: context,
    builder: (_) => _EndHereSheet(tripId: tripId),
  );
  return ended ?? false;
}

class _EndHereSheet extends StatefulWidget {
  const _EndHereSheet({required this.tripId});

  final String tripId;

  @override
  State<_EndHereSheet> createState() => _EndHereSheetState();
}

class _EndHereSheetState extends State<_EndHereSheet> {
  static const String _tripChanged = 'Your trip changed, so here’s the updated price.';

  final _products = Get.find<TripProductsController>();
  EndHereQuote? _quote;
  String? _problem;
  String? _notice;
  bool _isExpired = false;
  bool _isFinal = false;
  bool _isBusy = true;

  @override
  void initState() {
    super.initState();
    unawaited(_requote());
  }

  Future<void> _requote({String? notice}) async {
    setState(() {
      _isBusy = true;
      _problem = null;
      _isExpired = false;
    });
    final outcome = await _products.quoteEndHere(widget.tripId);
    if (!mounted) return;
    setState(() {
      _isBusy = false;
      _notice = notice;
      switch (outcome) {
        case EndHereQuoted(:final quote):
          _quote = quote;
        case EndHereProblem(:final message, :final isFinal):
          _quote = null;
          _problem = message;
          _isFinal = isFinal;
        case EndHereConfirmed() || EndHereRequote():
          break;
      }
    });
  }

  Future<void> _confirm() async {
    final quote = _quote;
    if (quote == null || _isBusy) return;
    setState(() => _isBusy = true);
    final outcome = await _products.confirmEndHere(widget.tripId, quote);
    if (!mounted) return;
    switch (outcome) {
      case EndHereConfirmed():
        Navigator.of(context).pop(true);
      case EndHereRequote():
        await _requote(notice: _tripChanged);
      case EndHereProblem(:final message, :final isExpired, :final isFinal):
        setState(() {
          _isBusy = false;
          _problem = message;
          _isExpired = isExpired;
          _isFinal = isFinal;
        });
      case EndHereQuoted():
        setState(() => _isBusy = false);
    }
  }

  void _expire() {
    if (!mounted || _isBusy) return;
    setState(() {
      _isExpired = true;
      _problem = TripProductsController.expiredMessage;
    });
  }

  @override
  Widget build(BuildContext context) {
    final quote = _quote;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: SangaSpacing.md,
      children: [
        Text('End your trip here?', textAlign: TextAlign.center, style: SangaTextStyles.statusTitle),
        if (_notice case final notice?)
          SangaNotice(message: notice, tone: SangaTone.neutral, icon: Icons.info_outline_rounded),
        if (quote == null && _isBusy) const SangaSkeleton.heights([48, 120]),
        if (quote != null) ...[
          Text(quote.headline, textAlign: TextAlign.center, style: SangaTextStyles.statusMessage),
          if (quote.lines.isNotEmpty)
            SangaFareBreakdown(
              title: 'Price',
              lines: [for (final line in quote.lines) SangaFareLine(line.label, line.amount.format())],
              totalLabel: 'NEW TOTAL',
              total: quote.total.format(),
            ),
          if (!_isExpired)
            SangaCountdown.server(
              endsAt: quote.expiresAt,
              onFinished: _expire,
              builder: (context, left) => Text(
                left == Duration.zero ? 'Updating…' : 'Price held for ${formatCountdown(left)}',
                textAlign: TextAlign.center,
                style: SangaTextStyles.cardSubtitle,
              ),
            ),
        ],
        if (_problem case final problem?)
          SangaNotice(message: problem, tone: SangaTone.warning, icon: Icons.error_outline_rounded),
        if (_isExpired || (quote == null && _problem != null && !_isFinal))
          SangaButton.primary(label: _isExpired ? 'Get a new price' : 'Try again', onPressed: _requote)
        else if (quote != null && !_isFinal)
          SangaButton.danger(label: 'End trip here', isLoading: _isBusy, onPressed: _confirm),
        SangaButton.outline(
          label: 'Keep my trip',
          onPressed: _isBusy && quote != null ? null : () => Navigator.of(context).pop(false),
        ),
      ],
    );
  }
}
