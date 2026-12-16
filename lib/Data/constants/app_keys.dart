/// Server environment the app talks to.
enum ServerMode { development, staging, production }

class AppEnvAndCredentials {
  AppEnvAndCredentials._();

  /// Change this to switch every API / socket call to another server.
  static const ServerMode serverMode = ServerMode.development;

  // TODO: replace with the real Ringaroos server URLs.
  static const String _developmentApiUrl = '';
  static const String _stagingApiUrl = '';
  static const String _productionApiUrl = '';

  static const String _developmentSocketUrl = '';
  static const String _stagingSocketUrl = '';
  static const String _productionSocketUrl = '';

  static String loadApiUrl() {
    switch (serverMode) {
      case ServerMode.development:
        return _developmentApiUrl;
      case ServerMode.staging:
        return _stagingApiUrl;
      case ServerMode.production:
        return _productionApiUrl;
    }
  }

  static String loadSocketUrl() {
    switch (serverMode) {
      case ServerMode.development:
        return _developmentSocketUrl;
      case ServerMode.staging:
        return _stagingSocketUrl;
      case ServerMode.production:
        return _productionSocketUrl;
    }
  }
}
