import 'package:dio/dio.dart';
import 'package:sanga_ride/core/api/server_codes.dart';

// TODO(board #637): drop this interceptor when sanga_ride_core lets a call opt out of retries
class FinalRefusalInterceptor extends Interceptor {
  static const int _unavailable = 503;
  static const int _refused = 422;

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    final body = response.data;
    if (response.statusCode == _unavailable && body is Map && body['code'] == ServerCode.callsUnavailable) {
      response.statusCode = _refused;
    }
    handler.next(response);
  }
}
