import 'package:attachment_demo_server/src/files.dart';
import 'package:attachment_demo_server/src/generated/serverpod.dart';
import 'package:serverpod_offline_files_server/serverpod_offline_files_server.dart';

/// Starts the server. [configOverride] is for tests.
Future<Serverpod> run(List<String> args, {ServerpodConfig Function(ServerpodConfig config)? configOverride}) async {
  final pod = Serverpod(args, authenticationHandler: _authenticate, configOverride: configOverride);
  if (pod.runMode case ServerpodRunMode.production || ServerpodRunMode.staging) {
    throw StateError('The demo lets in everybody, so it only runs on this computer');
  }
  // All that the module needs, apart from its entry in config/generator.yaml.
  pod.configureOfflineFiles(const OfflineFilesConfig(references: fileReferences));
  await pod.start();
  // Not twice, after a restart.
  await pod.futureCalls.cancel(FilesFutureCall.identifier);
  await pod.futureCalls.callRecurring(identifier: FilesFutureCall.identifier).cron('0 3 * * *').files.maintain();
  return pod;
}

/// Believes whatever account a device says it has. A real app uses the authentication of Serverpod.
Future<AuthenticationInfo?> _authenticate(Session session, String token) async {
  final account = token.split(' ').last;
  return Uuid.isValidUUID(fromString: account) ? AuthenticationInfo(account, <Scope>{}, authId: account) : null;
}
