import 'package:flutter/material.dart' show TimeOfDay;
import 'package:sanga_ride/model/ride/airport_catalog.dart';
import 'package:sanga_ride/model/ride/flight.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';
import 'package:sanga_ride_ui/sanga_ride_ui.dart';

enum LuggageSize {
  small('small', 'Small'),
  medium('medium', 'Medium'),
  large('large', 'Large');

  const LuggageSize(this.code, this.label);

  final String code;
  final String label;
}

enum Assistance {
  none('none', 'None'),
  wheelchair('wheelchair', 'Wheelchair'),
  extraHelp('extra_help', 'Extra help');

  const Assistance(this.code, this.label);

  final String code;
  final String label;

  static Assistance fromCode(String? code) => codedEnum(values, (assistance) => assistance.code, code, orElse: none);
}

class ArrivalDetails {
  const ArrivalDetails({
    this.luggageCount = 1,
    this.luggageSize = LuggageSize.medium,
    this.passengers = 1,
    this.assistance = Assistance.none,
  });

  final int luggageCount;
  final LuggageSize luggageSize;
  final int passengers;
  final Assistance assistance;

  String get luggageLabel {
    if (luggageCount == 0) return 'No luggage';
    return '$luggageCount ${luggageSize.label.toLowerCase()} ${SangaPlural.noun(luggageCount, 'bag')}';
  }

  String get passengersLabel => passengersLabelOf(passengers);

  static String passengersLabelOf(int count) => SangaPlural.count(count, 'passenger');

  static String bagsLabel(int count) => count == 0 ? 'No luggage' : SangaPlural.count(count, 'bag');

  ArrivalDetails copyWith({int? luggageCount, LuggageSize? luggageSize, int? passengers, Assistance? assistance}) =>
      ArrivalDetails(
        luggageCount: luggageCount ?? this.luggageCount,
        luggageSize: luggageSize ?? this.luggageSize,
        passengers: passengers ?? this.passengers,
        assistance: assistance ?? this.assistance,
      );
}

class ManualFlight {
  const ManualFlight({
    required this.airline,
    required this.digits,
    required this.date,
    required this.scheduledArrival,
    this.terminal,
  });

  final Airline airline;
  final String digits;
  final DateTime date;
  final DateTime scheduledArrival;
  final AirportTerminal? terminal;

  String get number => FlightNumber.display(airline.code, digits);

  Map<String, dynamic> toJson() => {
    'airline': airline.code,
    'number': digits,
    'date': FlightQuery.dateParam(date),
    'scheduledArrival': scheduledArrival.toUtc().toIso8601String(),
  };
}

class AirportBooking {
  const AirportBooking({required this.airport, required this.details, this.flight, this.manualFlight})
    : assert(flight != null || manualFlight != null);

  final Airport airport;
  final Flight? flight;
  final ManualFlight? manualFlight;
  final ArrivalDetails details;

  int get passengers => details.passengers;

  String get flightNumber => flight?.number ?? manualFlight!.number;

  DateTime get arrival => flight?.estimatedArrival ?? manualFlight!.scheduledArrival;

  String? get terminalId => flight?.terminal?.id ?? manualFlight?.terminal?.id;

  String? get terminalName => flight?.terminal?.name ?? manualFlight?.terminal?.name;

  AirportTerminal? get terminal => airport.terminalById(terminalId);

  Map<String, dynamic> toJson() => {
    'airportId': airport.id,
    'terminalId': ?terminalId,
    if (flight case final flight?) 'flightId': flight.id,
    if (manualFlight case final manual?) 'manualFlight': manual.toJson(),
    'passengers': details.passengers,
    'luggage': {'count': details.luggageCount, 'size': details.luggageSize.code},
    'assistance': details.assistance.code,
  };
}

class ScheduledAirport {
  const ScheduledAirport({
    required this.flightNumber,
    required this.airline,
    required this.estimatedArrival,
    required this.passengers,
    required this.luggage,
    required this.assistance,
    required this.meetPoint,
    required this.status,
    required this.airlineCode,
    this.pickupInstructions,
    this.terminal,
    this.origin,
    this.destination,
  });

  factory ScheduledAirport.fromJson(Map<String, dynamic> raw) {
    final json = JsonReader(raw);
    final flightNumber = json.str('flightNumber');
    return ScheduledAirport(
      flightNumber: flightNumber,
      airline: json.strOr('airline', ''),
      airlineCode: json.strOr('airlineCode', flightNumber.split(' ').first),
      estimatedArrival: json.time('estimatedArrival').toLocal(),
      terminal: json.strOrNull('terminal'),
      passengers: json.intOr('passengers', 1),
      luggage: json.strOr('luggage', ''),
      assistance: Assistance.fromCode(json.strOrNull('assistance')),
      meetPoint: json.strOr('meetPoint', ''),
      pickupInstructions: pickupInstructionsOf(json),
      status: FlightStatus.fromCode(json.strOrNull('flightStatus')),
      origin: _city(json.objectOrNull('origin')),
      destination: _city(json.objectOrNull('destination')),
    );
  }

  static String? pickupInstructionsOf(JsonReader json) {
    final text = json.objectOrNull('pickupPoint')?.strOrNull('instructions')?.trim();
    return text == null || text.isEmpty ? null : text;
  }

  static FlightCity? _city(JsonReader? json) {
    if (json == null) return null;
    final city = json.strOrNull('city');
    return city == null ? null : FlightCity(city: city, iata: json.strOr('iata', ''));
  }

  final String flightNumber;
  final String airline;
  final String airlineCode;
  final FlightCity? origin;
  final FlightCity? destination;
  final DateTime estimatedArrival;
  final String? terminal;
  final int passengers;
  final String luggage;
  final Assistance assistance;
  final String meetPoint;
  final String? pickupInstructions;
  final FlightStatus status;

  String get pickupPointLabel => pickupInstructions ?? meetPoint;

  String get passengersLabel => passengersLabelOf(passengers);

  static String passengersLabelOf(int count) => SangaPlural.count(count, 'passenger');

  static String bagsLabel(int count) => count == 0 ? 'No luggage' : SangaPlural.count(count, 'bag');
}

class TripAirport {
  const TripAirport({
    required this.flightNumber,
    required this.status,
    required this.meetPoint,
    this.pickupInstructions,
    this.estimatedArrival,
  });

  factory TripAirport.fromJson(Map<String, dynamic> raw) {
    final json = JsonReader(raw);
    return TripAirport(
      flightNumber: json.str('flightNumber'),
      status: FlightStatus.fromCode(json.strOrNull('flightStatus')),
      meetPoint: json.str('meetPoint'),
      pickupInstructions: ScheduledAirport.pickupInstructionsOf(json),
      estimatedArrival: json.timeOrNull('estimatedArrival')?.toLocal(),
    );
  }

  final String flightNumber;
  final FlightStatus status;
  final String meetPoint;
  final String? pickupInstructions;
  final DateTime? estimatedArrival;

  // TODO(board #327): drop the meetPoint fallback when every ride view sends pickup instructions
  String get pickupPointLabel => pickupInstructions ?? meetPoint;
}

class AirportDraft {
  const AirportDraft({
    this.airport,
    this.airline,
    this.numberText = '',
    this.arrivalDate,
    this.details = const ArrivalDetails(),
    this.isManualEntry = false,
    this.landingTime,
    this.manualTerminal,
    this.dropoffTerminal,
  });

  final Airport? airport;
  final Airline? airline;
  final String numberText;
  final DateTime? arrivalDate;
  final ArrivalDetails details;
  final bool isManualEntry;
  final TimeOfDay? landingTime;
  final AirportTerminal? manualTerminal;
  final AirportTerminal? dropoffTerminal;

  String? get flightDigits {
    final airline = this.airline;
    return airline == null ? null : FlightNumber.digitsOf(numberText, airlineCode: airline.code);
  }

  bool get hasNumberIssue => numberText.trim().isNotEmpty && flightDigits == null;

  FlightQuery? get query {
    final airport = this.airport;
    final airline = this.airline;
    final date = arrivalDate;
    final digits = flightDigits;
    if (airport == null || airline == null || date == null || digits == null) return null;
    return FlightQuery(airlineCode: airline.code, number: digits, date: date, airportId: airport.id);
  }

  ManualFlight? get manualFlight {
    final airport = this.airport;
    final airline = this.airline;
    final date = arrivalDate;
    final digits = flightDigits;
    final time = landingTime;
    final terminal = manualTerminal;
    if (!isManualEntry || airport == null || airline == null || date == null || digits == null) return null;
    if (time == null || (terminal == null && airport.terminals.isNotEmpty)) return null;
    return ManualFlight(
      airline: airline,
      digits: digits,
      date: date,
      scheduledArrival: airport.arrivalInstant(date, time),
      terminal: terminal,
    );
  }

  AirportDraft copyWith({
    Airport? airport,
    Airline? airline,
    String? numberText,
    DateTime? arrivalDate,
    ArrivalDetails? details,
    bool? isManualEntry,
    TimeOfDay? landingTime,
    AirportTerminal? manualTerminal,
    AirportTerminal? dropoffTerminal,
  }) => AirportDraft(
    airport: airport ?? this.airport,
    airline: airline ?? this.airline,
    numberText: numberText ?? this.numberText,
    arrivalDate: arrivalDate ?? this.arrivalDate,
    details: details ?? this.details,
    isManualEntry: isManualEntry ?? this.isManualEntry,
    landingTime: landingTime ?? this.landingTime,
    manualTerminal: manualTerminal ?? this.manualTerminal,
    dropoffTerminal: dropoffTerminal ?? this.dropoffTerminal,
  );

  AirportDraft forAirport(Airport airport) => AirportDraft(
    airport: airport,
    airline: airline,
    numberText: numberText,
    arrivalDate: arrivalDate,
    details: details,
    isManualEntry: isManualEntry,
    landingTime: landingTime,
  );
}
