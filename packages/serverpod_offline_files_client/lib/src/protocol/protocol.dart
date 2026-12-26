/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member
// ignore_for_file: dead_code, unnecessary_type_check

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'package:serverpod_database/serverpod_database.dart' as _isd;
import 'package:serverpod_offline_sync_client/serverpod_offline_sync_client.dart' as _ipulbpi2;
import 'offline_file.dart' as _idqx814s;
import 'offline_file_download.dart' as _irpajao1;
import 'offline_file_upload.dart' as _iiz1u1nd;
import 'offline_files_exception.dart' as _iz2oiy8o;
import 'offline_files_problem.dart' as _iskic4bn;
export 'offline_file.dart';
export 'offline_file_download.dart';
export 'offline_file_upload.dart';
export 'offline_files_exception.dart';
export 'offline_files_problem.dart';
export 'client.dart';
export 'sync_tables.dart';

class Protocol extends _isd.DatabaseSerializationManager implements _isd.DatabaseProtocolDeserializationProvider {
  Protocol._();

  factory Protocol() => _instance;

  static final Protocol _instance = Protocol._();

  final Set<_isc.SerializationManager> _hostProtocols = {};

  @override
  _isc.ProtocolDeserialization get deserializationMetadata => _isc.ProtocolDeserialization.cached(
    this,
    types: const [
      _isc.getType<_idqx814s.OfflineFile>,
      _isc.getType<_irpajao1.OfflineFileDownload>,
      _isc.getType<_iiz1u1nd.OfflineFileUpload>,
      _isc.getType<_iz2oiy8o.OfflineFilesException>,
      _isc.getType<_iskic4bn.OfflineFilesProblem>,
      _isc.getType<_idqx814s.OfflineFile?>,
      _isc.getType<_irpajao1.OfflineFileDownload?>,
      _isc.getType<_iiz1u1nd.OfflineFileUpload?>,
      _isc.getType<_iz2oiy8o.OfflineFilesException?>,
      _isc.getType<_iskic4bn.OfflineFilesProblem?>,
      _isc.getType<Set<_isc.UuidValue>>,
    ],
    modules: const [_ipulbpi2.Protocol.new],
    classNames: const [
      'OfflineFile',
      'OfflineFileDownload',
      'OfflineFileUpload',
      'OfflineFilesException',
      'OfflineFilesProblem',
    ],
    classNamePrefix: 'serverpod_offline_files.',
  );

  static List<_isd.TableDefinition> get targetTableDefinitions => [
    ..._ownTableDefinitions,
    ..._ipulbpi2.Protocol() is _isd.DatabaseSerializationManager
        ? (_ipulbpi2.Protocol() as _isd.DatabaseSerializationManager).getOwnTableDefinitions()
        : [],
  ];

  static List<_isd.TableDefinition> get _ownTableDefinitions => [
    _isd.TableDefinition(
      name: 'offline_files_file',
      dartName: 'OfflineFile',
      schema: 'public',
      module: 'serverpod_offline_files',
      columns: [
        _isd.ColumnDefinition(
          name: 'id',
          columnType: _isd.ColumnType.uuid,
          isNullable: false,
          dartType: 'UuidValue?',
          columnDefault: 'random_v7',
        ),
        _isd.ColumnDefinition(
          name: 'spaceId',
          columnType: _isd.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isd.ColumnDefinition(
          name: 'contentType',
          columnType: _isd.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isd.ColumnDefinition(
          name: 'byteSize',
          columnType: _isd.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isd.ColumnDefinition(
          name: 'sha256',
          columnType: _isd.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isd.ColumnDefinition(
          name: 'uploadedAt',
          columnType: _isd.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [
        _isd.ForeignKeyDefinition(
          constraintName: 'offline_files_file_fk_0',
          columns: ['spaceId'],
          referenceTable: 'offline_sync_spaces',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isd.ForeignKeyAction.noAction,
          onDelete: _isd.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [],
      managed: true,
    ),
  ];

  void registerHostProtocol(
    String projectName,
    _isc.SerializationManager protocol,
  ) {
    _hostProtocols.add(protocol);
  }

  static String? getClassNameFromObjectJson(dynamic data) => _isc.ProtocolDeserialization.normalizeClassName(
    _isc.ProtocolDeserialization.readClassName(data),
    prefix: 'serverpod_offline_files.',
  );

  @override
  T deserialize<T>(
    dynamic data, [
    Type? t,
  ]) {
    t ??= T;
    final rawDataClassName = _isc.ProtocolDeserialization.readClassName(data);
    final dataClassName = _isc.ProtocolDeserialization.normalizeClassName(
      rawDataClassName,
      prefix: 'serverpod_offline_files.',
    );
    if (dataClassName != null && dataClassName != getClassNameForType(t)) {
      try {
        return deserializeByClassName({
          'className': dataClassName,
          'data': data,
        });
      } on _isc.DeserializationClassNameNotFoundException catch (_) {
        // If the className is not recognized (e.g., older client receiving
        // data with a new subtype), fall back to deserializing without the
        // className, using the expected type T.
      }
    }

    if (t == _idqx814s.OfflineFile) {
      return _idqx814s.OfflineFile.fromJson(data) as T;
    }
    if (t == _irpajao1.OfflineFileDownload) {
      return _irpajao1.OfflineFileDownload.fromJson(data) as T;
    }
    if (t == _iiz1u1nd.OfflineFileUpload) {
      return _iiz1u1nd.OfflineFileUpload.fromJson(data) as T;
    }
    if (t == _iz2oiy8o.OfflineFilesException) {
      return _iz2oiy8o.OfflineFilesException.fromJson(data) as T;
    }
    if (t == _iskic4bn.OfflineFilesProblem) {
      return _iskic4bn.OfflineFilesProblem.fromJson(data) as T;
    }
    if (t == _isc.getType<_idqx814s.OfflineFile?>()) {
      return (data != null ? _idqx814s.OfflineFile.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_irpajao1.OfflineFileDownload?>()) {
      return (data != null ? _irpajao1.OfflineFileDownload.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_iiz1u1nd.OfflineFileUpload?>()) {
      return (data != null ? _iiz1u1nd.OfflineFileUpload.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_iz2oiy8o.OfflineFilesException?>()) {
      return (data != null ? _iz2oiy8o.OfflineFilesException.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_iskic4bn.OfflineFilesProblem?>()) {
      return (data != null ? _iskic4bn.OfflineFilesProblem.fromJson(data) : null) as T;
    }
    if (t == Set<_isc.UuidValue>) {
      return (data as List).map((e) => deserialize<_isc.UuidValue>(e)).toSet() as T;
    }
    final modules = deserializationMetadata.modulesForDeserialization(
      t,
      className: rawDataClassName,
    );
    for (final module in modules) {
      try {
        return module.deserialize<T>(data, t);
      } on _isc.DeserializationTypeNotFoundException catch (_) {}
    }

    return super.deserialize<T>(data, t);
  }

  static String? getClassNameForType(Type type) {
    return switch (type) {
      _idqx814s.OfflineFile => 'OfflineFile',
      _irpajao1.OfflineFileDownload => 'OfflineFileDownload',
      _iiz1u1nd.OfflineFileUpload => 'OfflineFileUpload',
      _iz2oiy8o.OfflineFilesException => 'OfflineFilesException',
      _iskic4bn.OfflineFilesProblem => 'OfflineFilesProblem',
      _ => null,
    };
  }

  @override
  String? getClassNameForObject(Object? data) {
    String? className = super.getClassNameForObject(data);
    if (className != null) return className;

    if (data is Map<String, dynamic> && data['__className__'] is String) {
      return (data['__className__'] as String).replaceFirst('serverpod_offline_files.', '');
    }

    switch (data) {
      case _idqx814s.OfflineFile():
        return 'OfflineFile';
      case _irpajao1.OfflineFileDownload():
        return 'OfflineFileDownload';
      case _iiz1u1nd.OfflineFileUpload():
        return 'OfflineFileUpload';
      case _iz2oiy8o.OfflineFilesException():
        return 'OfflineFilesException';
      case _iskic4bn.OfflineFilesProblem():
        return 'OfflineFilesProblem';
    }
    return null;
  }

  @override
  dynamic deserializeByClassName(Map<String, dynamic> data) {
    var dataClassName = data['className'];
    if (dataClassName is! String) {
      return super.deserializeByClassName(data);
    }
    if (dataClassName == 'OfflineFile') {
      return deserialize<_idqx814s.OfflineFile>(data['data']);
    }
    if (dataClassName == 'OfflineFileDownload') {
      return deserialize<_irpajao1.OfflineFileDownload>(data['data']);
    }
    if (dataClassName == 'OfflineFileUpload') {
      return deserialize<_iiz1u1nd.OfflineFileUpload>(data['data']);
    }
    if (dataClassName == 'OfflineFilesException') {
      return deserialize<_iz2oiy8o.OfflineFilesException>(data['data']);
    }
    if (dataClassName == 'OfflineFilesProblem') {
      return deserialize<_iskic4bn.OfflineFilesProblem>(data['data']);
    }
    if (dataClassName.startsWith('serverpod_offline_sync.')) {
      return _ipulbpi2.Protocol().deserializeByClassName({
        ...data,
        'className': dataClassName.substring(23),
      });
    }
    return super.deserializeByClassName(data);
  }

  @override
  Object? dynamicFieldToJson(
    Object? object, {
    bool forProtocol = false,
  }) {
    if ((object is List || object is Set || object is Map) || getClassNameForObject(object) != null) {
      return super.dynamicFieldToJson(object, forProtocol: forProtocol);
    }
    for (final protocol in _hostProtocols) {
      final className = protocol.getClassNameForObject(object);
      if (className == null) continue;
      final host = protocol.getModuleName();
      final wrapped = {
        'className': className.contains('.') ? className : '$host.$className',
        'data': object,
      };
      return forProtocol
          ? _isc.SerializationManager.toEncodableForProtocol(wrapped)
          : _isc.SerializationManager.toEncodable(wrapped);
    }
    return super.dynamicFieldToJson(object, forProtocol: forProtocol);
  }

  @override
  dynamic deserializeDynamicFieldValue(Object? value) {
    if (value == null) return null;
    if (value is! Map<String, dynamic> || value['className'] is! String) {
      throw FormatException(
        'Dynamic fields are encoded as a Map with className and data, but got '
        '${value.runtimeType} instead.',
      );
    }
    final className = value['className'] as String;
    for (final protocol in _hostProtocols) {
      final host = protocol.getModuleName();
      final hostPrefix = '$host.';
      if (className.startsWith(hostPrefix)) {
        final strippedClassName = className.substring(hostPrefix.length);
        if (strippedClassName.contains('.')) {
          throw FormatException(
            'Dynamic field className must not use multiple prefixes: $className',
          );
        }
        final hostData = Map<String, dynamic>.from(value);
        hostData['className'] = strippedClassName;
        return protocol.deserializeByClassName(hostData);
      }
    }
    if (className.contains('.')) {
      for (final protocol in _hostProtocols) {
        try {
          return protocol.deserializeByClassName(value);
        } on _isc.DeserializationClassNameNotFoundException catch (_) {}
      }
    }
    return deserializeByClassName(value);
  }

  @override
  _isd.Table? getTableForType(Type t) {
    {
      var protocol = _ipulbpi2.Protocol();
      var table = protocol is _isd.DatabaseSerializationManager
          ? (protocol as _isd.DatabaseSerializationManager).getTableForType(t)
          : null;
      if (table != null) {
        return table;
      }
    }
    switch (t) {
      case _idqx814s.OfflineFile:
        return _idqx814s.OfflineFile.t;
    }
    return null;
  }

  @override
  List<_isd.TableDefinition> getTargetTableDefinitions() => targetTableDefinitions;

  @override
  List<_isd.TableDefinition> getOwnTableDefinitions() => _ownTableDefinitions;

  @override
  String getModuleName() => 'serverpod_offline_files';

  /// Maps any `Record`s known to this [Protocol] to their JSON representation
  ///
  /// Throws in case the record type is not known.
  ///
  /// This method will return `null` (only) for `null` inputs.
  Map<String, dynamic>? mapRecordToJson(Record? record) {
    if (record == null) {
      return null;
    }
    try {
      return _ipulbpi2.Protocol().mapRecordToJson(record);
    } catch (_) {}
    throw Exception('Unsupported record type ${record.runtimeType}');
  }
}
