import '../Data/core/api_constants.dart';
import '../Utils/hive_service.dart';

/// External links used in the app. Terms of Use and Privacy Policy come from
/// `GET /links` (cached by `LinksService`); until they are loaded, the
/// Ringaroos website is opened instead.
class AppUrls {
  const AppUrls._();

  /// e.g. `https://ringaroos.vads.ca/` (the API address without `api/`).
  static String get _website =>
      ApiConstants.baseUrl.replaceFirst(RegExp(r'api/?$'), '');

  static String get termsOfUse => HiveService.termsOfUseUrl ?? _website;
  static String get privacyPolicy => HiveService.privacyPolicyUrl ?? _website;
}
