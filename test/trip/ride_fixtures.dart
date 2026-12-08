Map<String, dynamic> rideJson([Map<String, dynamic> extra = const {}]) => {
  'id': 'ride-1',
  'status': 'in_progress',
  'currency': 'NGN',
  'rideClass': {'code': 'go'},
  'pickup': {'latitude': 6.6045, 'longitude': 3.3515, 'address': 'Ikeja', 'name': null},
  'dropoff': {'latitude': 6.5095, 'longitude': 3.3711, 'address': 'Yaba', 'name': null},
  'stops': <Map<String, dynamic>>[],
  'driver': {
    'id': 'driver-1',
    'firstName': 'Chukwuemeka',
    'displayName': 'Chukwuemeka',
    'vehicle': {'make': 'Toyota', 'model': 'Corolla', 'colour': 'Silver', 'plateNumber': 'LND 123 XY'},
  },
  'fare': {'total': 4550, 'basis': 'agreed', 'currency': 'NGN'},
  'agreedFare': 4550,
  'timestamps': {'acceptedAt': '2026-12-04T02:14:29.805Z'},
  ...extra,
};
