import 'package:sanga_ride/core/api/api.dart';
import 'package:sanga_ride/core/api/support_endpoints.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride_core/sanga_ride_core.dart';

abstract final class IssueCategoriesService {
  // TODO(board #328): remove these two entries when the server's issue categories include them
  static const List<IssueType> _assistRefusals = [
    IssueType(
      id: 'assistance_animal_refused',
      label: 'Assistance animal refused',
      hint: '',
      icon: IssueIcon.other,
      appliesTo: ['ride'],
      requiresDescription: false,
    ),
    IssueType(
      id: 'mobility_aid_refused',
      label: 'Driver refused my wheelchair/walker',
      hint: '',
      icon: IssueIcon.other,
      appliesTo: ['ride'],
      requiresDescription: false,
    ),
  ];

  static Future<List<IssueType>> load(ApiService api) async {
    final response = await api.get(SupportEndpoints.issueCategories, suppressErrorToast: true);
    final categories = JsonReader.of({'categories': (response.data as Map)['data']})
        .listOf('categories', IssueType.fromReader);
    final missing = [
      for (final stopgap in _assistRefusals)
        if (!categories.any((category) => category.id == stopgap.id)) stopgap,
    ];
    final otherIndex = categories.indexWhere((category) => category.id == IssueType.otherId);
    if (otherIndex < 0) return [...categories, ...missing];
    return [...categories.sublist(0, otherIndex), ...missing, ...categories.sublist(otherIndex)];
  }
}
