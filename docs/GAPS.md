# Sanga Ride rider · gaps and open issues

The rule: no issue, gap or omission exists without a `// TODO(board #N): ... when ...` at the spot in code and a row here. When it ships, the TODO and the row go in the same change. We can leave things out. We never ship them broken.

List every TODO: `grep -rnE "TODO\((board|gaps)" lib pubspec.yaml`

Paths are under `lib/` unless they say otherwise. Checked against code and read-only staging calls; nothing was run on a device. "Owner brings it back" means the 4 December decision: pending Techproguy items that change a mobile app are not built until the owner asks.

## Open board issues (4 December 2026)

| Issue | Gap in the app | TODO at | Waits on |
|---|---|---|---|
| #303 | No update button beside the App Check message. `/config` serves `app.storeUrls` (iOS is null for rider) | `core/api/send_codes.dart` | Ready to act for Android; iOS store link |
| #324 | **Card trip payment is not available**: the tokenizer is unbound, so the pay screen shows card as not available yet while `/config` offers it (US serves card only). No add card or card on file | `initialize.dart`, `view/trip/wrapup/pay_screen.dart` | Backend: a checkout URL in the `POST /rides/{id}/payment` reply (as wallet top up does), or a provider public key for a card SDK. The API docs list only `method` in the body |
| #637 | Rider rating shows New until the first completed trip, because `/auth/me` has no rating count | `model/user_model.dart`, `model/account/account.dart` | Backend: `ratingCount` on `/auth/me` |
| #637 | End here shows the server error with Try again while its quote has no total, a line with no amount, or "NaN" in its text | `model/trip/trip_extension.dart` | Backend: `total` and every line `amount` on the end here quote |
| #637 | `calls_unavailable` comes as a 503, which the shared client retries, so the app rewrites it to a refusal before the client reads it | `core/api/final_refusal_interceptor.dart` | `sanga_ride_core`: a per call opt out of retries, or a 4xx from the server |
| #637 | Recent places come back with the street address instead of the picked name, so the app keeps picked names on the device and shows those | `controller/rider/rider_home_controller.dart` | Backend: `GET /places/recent` returns the `name` sent on the booking |
| #632 | Card top up code length: the app guesses the field name `otpLength` and falls back to a free text field | `model/wallet/top_up.dart` | Backend: the real name of the bank code length |
| #632 | The split between the covered and remaining fare after a breakdown is not shown to the rider | `view/trip/trip_breakdown.dart` | A design reference for it |
| #632 | Breakdown fields on a ride are read from guessed places (top level and `breakdown`) | `model/trip/trip_breakdown.dart` | Backend: the real payload of a ride closed by a breakdown |
| #632 | A debt under 100 is shown as owed but charged at 100, so a transfer could be sent short | `view/wallet/settle_owed.dart` | The amount to be charged on `GET /wallet/outstanding` |
| #632 | If the app closes before the safety check is answered and reopens on the new ride, the check is not asked again | `view/trip/trip_breakdown.dart` | The unanswered check on the new ride or `GET /me/state` |
| #327 | Airport built with manual flight entry. Per-trip pickup instructions and an outside meet point are left | `model/ride/airport_booking.dart` | Every ride view sending pickup instructions; pickups are off |
| #328 | Animal rebook and wait fee waiver terms missing. Help needs, issue categories, extra minutes and languages still built in | `view/account/profile_screen.dart`, `controller/rider/ride_request_payload.dart`, `core/services/issue_categories_service.dart`, `view/ride/assist_help_screen.dart`, `view/ride/ride_preferences_screen.dart` | Owner policy text; `/config` now serves `driverLanguages` and `assistNeeds`, so check those two now |
| #343 | Phone OTP does not send `app`, and the wrong role is still blocked although one phone can hold both profiles | `controller/shared/auth_controller.dart` | Owner brings it back |
| #344 | Single `emergencyNumber` fallback still in the app | `model/safety/safety_centre.dart`, `core/services/rider_config.dart` | Server side live; check the safety centre, then remove |
| #345 | No resend codes and no sender confirm prompt | `view/delivery/live/delivery_tracking_screen.dart`, `view/safety/emergency_contacts_screen.dart` | Endpoints, and owner brings it back |
| #349 | Rider ID check does not start from a `/me` signal. SPM off for the Didit pod | `core/services/identity_check.dart`, `pubspec.yaml` | Backend signal, owner brings it back |
| #385 | Built. Server fallbacks remain; fair fare step and receipt time zone not read; stop quote can move to route change | `model/ride/ride_request.dart`, `model/ride/pricing_option.dart`, `view/ride/widgets/ride_option_fare_lines.dart`, `model/trip/wrapup/receipt.dart`, `model/delivery/delivery_catalog.dart`, `view/delivery/send/delivery_tier_screen.dart`, `view/ride/ride_pricing_screen.dart`, `view/trip/wrapup/widgets/receipt_header_card.dart`, `controller/rider/trip/add_stop_controller.dart` | Server fields; route change and tip are live now |
| #388 | Built on `fix/board-392`: route change quote and confirm for stops and destination. Left: the quote has no `summary`, `notes` or `stopsCleared`, and too many stops returns `validation_failed` | `controller/rider/trip/add_stop_controller.dart` | Server fields |
| #389 | Cancel on a repeat entry ends the whole series (the sheet says so). No skipping one date, no cancel reason | `controller/rider/scheduled_rides_controller.dart` | `POST /rides/series/{id}/skip` (not in the API docs), owner brings it back |
| #390 | Built on `fix/board-392`: round trip sends `roundTrip.waitMinutes`. Left: the 15 to 120 minute wait range, the 30 minute extension step and the 720 minute hourly cap are built in | `model/ride/booking.dart`, `model/trip/trip_extension.dart` | `roundTripWait` and `hourly.maxMinutes` in booking-rules |
| #391 | No "driver asked me to pay outside the app" cancel reason. Rating rules are under #392 | `model/trip/trip_cancellation.dart` | Server reason list, owner brings it back |
| #392 | Built on `fix/board-392`: "Couldn't lock your price", hourly panel and quoted extensions, round trip panel, End here, scheduled states. Left: no rematch, low rating reasons, Book now or change time. | `view/trip/trip_sheets.dart`, `model/trip/wrapup/rating.dart`, `model/history/history_detail.dart`, `model/ride/scheduled_ride.dart` | `POST /rides/{id}/rematch`, `/book-now`, `/reschedule/quote` (404 on staging); #391 for ratings |
| #412 | Call is not hidden on `canCall`; staging answered 503 while saying `canCall` true | `controller/rider/trip/trip_controller.dart` | Truthful server flag, owner brings it back |
| #414 | Nearby cars built, but the response field names are guessed (see TODO in `model/ride/nearby_car.dart`). ride.message opens the chat. No in-app new message banner (the rider app has no trip socket) | `model/ride/nearby_car.dart`, `model/notifications/app_notification.dart` | Owner brings it back |
| #417 | No forced update from `/config` `app.minimumVersion`. Lost items and consent are under #418 | `core/services/rider_config.dart` | Owner brings it back |
| #418 | Lost item built without photos or masked call. No marketing consent or policy re-consent | `model/history/lost_item.dart`, `view/history/lost_item_screen.dart`, `view/history/widgets/lost_item_sheet.dart`, `view/auth/about_you_step.dart`, `view/notifications/notification_settings_screen.dart`, `core/services/session_restore.dart` | Server shapes, `GET /me/policies`, owner brings it back |
| #43 | Start here page: docs guide | No mobile code | Reference, stays open |
| #352 | DNS and email: SOS, trip and recipient links do not open. The apps take links from the server | No mobile code | Owner DNS step |
| #364 | Admin: emergency numbers. The apps already read `emergencyNumbers` (see #344) | No mobile code | Admin console |
| #387 | Admin console work | No mobile code | Backend |
| #422 | US compliance pack | No mobile code | Marked later in the 4 December replan |
| #431 | Admin sign-in | No mobile code | Backend |
| #435 | Admin refund roles | No mobile code | Backend |
| no issue | Groups: no Active rides, Track live or Scheduled; no group photo or cost centre | `view/groups/widgets/group_rides_tab.dart`, `view/groups/group_create_screen.dart` | Backend endpoints |
| no issue | A trip reopened with no network shows Call driver only if an earlier call returned a masked number. Server placed calls give the phone none | `core/services/last_trip_store.dart` | A dialable masked number on the live trip |
| #520 | Field validation messages come as validator text; the app rewrites two length phrasings into plain words | `../sanga-ride-building-blocks/packages/sanga_ride_ui/lib/src/localization/plain_validation.dart` | Server sends plain validation messages |

## Closed on the board, TODO still in the app

These may be unblocked. Each needs the served value checked live, then the TODO and its stopgap removed.

| Issue | What is left |
|---|---|
| #62 | Notification category labels (`model/notifications/notification_preferences.dart`). The server sends `categoryOptions`. Delivery to devices still needs the push service account and APNs key. |
| #270 | grep `TODO(board #270)` (about 34 lines, plus shared `account_copy.dart`, `money.dart`, `region.dart`). Ready now: grace days, region table values, `fare.total` precedence, home services, ride class icon, airport caps. |
| #289 | grep `TODO(board #289)`. Ready: withdraw approval through `DELETE /approvals/{id}` (`controller/rider/ride_match_controller.dart`). VAT is off. |
| #290 | grep `TODO(board #290)`. The restriction object, funds codes and QA restriction route are live; confirm shapes and remove. |
| #348 | `model/verification/verification.dart` provider per item. The shared `didit_check.dart` fallback is ready: `/kyc/session` is live. |

## Built, not tried in the app

| Issue | What to try |
|---|---|
| #327 | Airport pickup with a flight typed by hand |
| #349 | Didit identity check on a real phone |
| #385 | Pricing options, receipts, delivery tiers against live data |
| #414 | Message instead of call, unread badge, support chat states |
| #418 | Lost item report, one send to the live API |
