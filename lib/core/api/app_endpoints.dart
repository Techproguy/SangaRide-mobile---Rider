import 'package:sanga_ride/core/api/account_endpoints.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';

class AppEndpoints {
  AppEndpoints._();

  static const String _auth = '/auth';

  static const String config = '/config';
  static const String authConfig = '$_auth/config';
  static const String signUp = '$_auth/register';
  static const String checkExistence = '$_auth/check-existence';
  static const String requestOtp = '$_auth/otp/resend';
  static const String verifyOtp = '$_auth/otp/verify';
  static const String googleSignIn = '$_auth/oauth/google';
  static const String appleSignIn = '$_auth/oauth/apple';
  static const String refreshToken = '$_auth/refresh';
  static const String logout = '$_auth/logout';

  static const String me = AccountEndpoints.me;
  static const String profile = AccountEndpoints.profile;
  static const String meState = '/me/state';
  static const String health = '/health';

  static const String recentPlaces = '/places/recent';
  static const String recentPlace = '/places/recent/:id';
  static const String weather = '/weather';

  static String recentPlaceOf(String id) => fillPath(recentPlace, {'id': id});

  static const String rideOptions = '/ride-classes';
  static const String publicRideClasses = '/public/ride-classes';
  static const String pricingNotices = '/public/pricing/notices';
  static const String rideEstimate = '/rides/estimate';

  static const String rideRequests = '/rides';
  static const String _rideRequest = '/rides/:id';
  static const String _rideOffer = '/rides/:id/offers/:offerId';

  static const String rideRequest = _rideRequest;
  static const String rideRequestOffers = '$_rideRequest/offers';
  static const String rideRequestHold = '$_rideRequest/offers/selected';
  static const String rideRequestCancel = '$_rideRequest/cancel';
  static const String rideOfferIgnore = '$_rideOffer/ignore';
  static const String rideOfferHold = '$_rideOffer/accept';
  static const String rideOfferConfirm = '$_rideOffer/confirm';

  static String rideRequestOf(String id) => fillPath(rideRequest, {'id': id});

  static String rideRequestOffersOf(String id) => fillPath(rideRequestOffers, {'id': id});

  static String rideRequestHoldOf(String id) => fillPath(rideRequestHold, {'id': id});

  static String rideRequestCancelOf(String id) => fillPath(rideRequestCancel, {'id': id});

  static String rideOfferIgnoreOf(String id, String offerId) => _offerPath(rideOfferIgnore, id, offerId);

  static String rideOfferHoldOf(String id, String offerId) => _offerPath(rideOfferHold, id, offerId);

  static String rideOfferConfirmOf(String id, String offerId) => _offerPath(rideOfferConfirm, id, offerId);

  static String _offerPath(String template, String id, String offerId) =>
      fillPath(template, {'id': id, 'offerId': offerId});

  static const String activeTrip = '/rides/active';
  static const String _liveTrip = '/rides/:id';

  static const String liveTrip = _liveTrip;
  static const String liveTripConfirmDetails = '$_liveTrip/match-check';
  static const String liveTripPin = '$_liveTrip/pin';
  static const String liveTripReport = '$_liveTrip/report';
  static const String liveTripComplete = '$_liveTrip/complete';
  static const String liveTripBreakdownCheckIn = '$_liveTrip/breakdown/check-in';
  static const String liveTripCall = '$_liveTrip/contact/call';
  static const String liveTripMessages = '$_liveTrip/messages';
  static const String liveTripRouteChangeQuote = '$_liveTrip/route-change/quote';
  static const String liveTripRouteChange = '$_liveTrip/route-change';
  static const String liveTripAcks = '$_liveTrip/acks';
  static const String liveTripEndHereQuote = '$_liveTrip/round-trip/end-here/quote';
  static const String liveTripEndHereConfirm = '$_liveTrip/round-trip/end-here/confirm';
  static const String liveTripHourlyEnd = '$_liveTrip/hourly/end';
  static const String liveTripExtendQuote = '$_liveTrip/extend/quote';
  static const String liveTripExtend = '$_liveTrip/extend';
  static const String liveTripCancellation = '$_liveTrip/cancellation-preview';
  static const String liveTripCancel = '$_liveTrip/cancel';

  static String liveTripOf(String id) => fillPath(liveTrip, {'id': id});

  static String liveTripConfirmDetailsOf(String id) => fillPath(liveTripConfirmDetails, {'id': id});

  static String liveTripPinOf(String id) => fillPath(liveTripPin, {'id': id});

  static String liveTripReportOf(String id) => fillPath(liveTripReport, {'id': id});

  static String liveTripCompleteOf(String id) => fillPath(liveTripComplete, {'id': id});

  static String liveTripBreakdownCheckInOf(String id) => fillPath(liveTripBreakdownCheckIn, {'id': id});

  static String liveTripCallOf(String id) => fillPath(liveTripCall, {'id': id});

  static String liveTripMessagesOf(String id) => fillPath(liveTripMessages, {'id': id});

  static String liveTripRouteChangeQuoteOf(String id) => fillPath(liveTripRouteChangeQuote, {'id': id});

  static String liveTripRouteChangeOf(String id) => fillPath(liveTripRouteChange, {'id': id});

  static String liveTripAcksOf(String id) => fillPath(liveTripAcks, {'id': id});

  static String liveTripEndHereQuoteOf(String id) => fillPath(liveTripEndHereQuote, {'id': id});

  static String liveTripEndHereConfirmOf(String id) => fillPath(liveTripEndHereConfirm, {'id': id});

  static String liveTripHourlyEndOf(String id) => fillPath(liveTripHourlyEnd, {'id': id});

  static String liveTripExtendQuoteOf(String id) => fillPath(liveTripExtendQuote, {'id': id});

  static String liveTripExtendOf(String id) => fillPath(liveTripExtend, {'id': id});

  static String liveTripCancellationOf(String id) => fillPath(liveTripCancellation, {'id': id});

  static String liveTripCancelOf(String id) => fillPath(liveTripCancel, {'id': id});

  static const String _tripWrapUp = '/rides/:id';

  static const String tripPayment = '$_tripWrapUp/payment';
  static const String tripPaymentCancel = '$_tripWrapUp/payment/cancel';
  static const String tripReceipt = '$_tripWrapUp/receipt';
  static const String tripRating = '$_tripWrapUp/rating';
  static const String ratingTags = '/ratings/tags';
  static const String tripShare = '$_tripWrapUp/share';
  static const String receiptShare = '$_tripWrapUp/receipt/share';
  static const String receiptPdf = '$_tripWrapUp/receipt/pdf';
  static const String tipConfig = '/config/tips';
  static const String rideTip = '$_tripWrapUp/tip';

  static String tripPaymentOf(String id) => fillPath(tripPayment, {'id': id});

  static String tripPaymentCancelOf(String id) => fillPath(tripPaymentCancel, {'id': id});

  static String tripReceiptOf(String id) => fillPath(tripReceipt, {'id': id});

  static String tripRatingOf(String id) => fillPath(tripRating, {'id': id});

  static String tripShareOf(String id) => fillPath(tripShare, {'id': id});

  static String receiptShareOf(String id) => fillPath(receiptShare, {'id': id});

  static String receiptPdfOf(String id) => fillPath(receiptPdf, {'id': id});

  static String rideTipOf(String id) => fillPath(rideTip, {'id': id});
}
