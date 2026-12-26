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
import 'package:serverpod/protocol.dart' as _isp;
import 'package:serverpod/serverpod.dart' as _is;
import 'package:serverpod_offline_sync_server/serverpod_offline_sync_server.dart' as _izehhkf5;
import 'offline_file.dart' as _idqx814s;
import 'offline_file_download.dart' as _irpajao1;
import 'offline_file_object.dart' as _ichejj8m;
import 'offline_file_reservation.dart' as _i2a8yyjm;
import 'offline_file_upload.dart' as _iiz1u1nd;
import 'offline_files_exception.dart' as _iz2oiy8o;
import 'offline_files_problem.dart' as _iskic4bn;
export 'offline_file.dart';
export 'offline_file_download.dart';
export 'offline_file_object.dart';
export 'offline_file_reservation.dart';
export 'offline_file_upload.dart';
export 'offline_files_exception.dart';
export 'offline_files_problem.dart';
export 'sync_tables.dart';

class Protocol extends _is.DatabaseSerializationManager implements _is.DatabaseProtocolDeserializationProvider {
  Protocol._();

  factory Protocol() => _instance;

  static final Protocol _instance = Protocol._();

  final Set<_is.SerializationManager> _hostProtocols = {};

  @override
  _is.ProtocolDeserialization get deserializationMetadata => _is.ProtocolDeserialization.cached(
    this,
    types: const [
      _is.getType<_idqx814s.OfflineFile>,
      _is.getType<_irpajao1.OfflineFileDownload>,
      _is.getType<_ichejj8m.OfflineFileObject>,
      _is.getType<_i2a8yyjm.OfflineFileReservation>,
      _is.getType<_iiz1u1nd.OfflineFileUpload>,
      _is.getType<_iz2oiy8o.OfflineFilesException>,
      _is.getType<_iskic4bn.OfflineFilesProblem>,
      _is.getType<_idqx814s.OfflineFile?>,
      _is.getType<_irpajao1.OfflineFileDownload?>,
      _is.getType<_ichejj8m.OfflineFileObject?>,
      _is.getType<_i2a8yyjm.OfflineFileReservation?>,
      _is.getType<_iiz1u1nd.OfflineFileUpload?>,
      _is.getType<_iz2oiy8o.OfflineFilesException?>,
      _is.getType<_iskic4bn.OfflineFilesProblem?>,
      _is.getType<Set<_is.UuidValue>>,
    ],
    modules: const [
      _izehhkf5.Protocol.new,
      _isp.Protocol.new,
    ],
    classNames: const [
      'OfflineFile',
      'OfflineFileDownload',
      'OfflineFileObject',
      'OfflineFileReservation',
      'OfflineFileUpload',
      'OfflineFilesException',
      'OfflineFilesProblem',
    ],
    classNamePrefix: 'serverpod_offline_files.',
  );

  static List<_isp.TableDefinition> get targetTableDefinitions => [
    ..._ownTableDefinitions,
    ..._izehhkf5.Protocol().getOwnTableDefinitions(),
  ];

  static List<_isp.TableDefinition> get _ownTableDefinitions => [
    _isp.TableDefinition(
      name: 'offline_files_file',
      dartName: 'OfflineFile',
      schema: 'public',
      module: 'serverpod_offline_files',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.uuid,
          isNullable: false,
          dartType: 'UuidValue?',
          columnDefault: 'random_v7',
        ),
        _isp.ColumnDefinition(
          name: 'spaceId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'contentType',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'byteSize',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'sha256',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'uploadedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'offline_files_file_fk_0',
          columns: ['spaceId'],
          referenceTable: 'offline_sync_spaces',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'offline_files_object',
      dartName: 'OfflineFileObject',
      schema: 'public',
      module: 'serverpod_offline_files',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'spaceUuid',
          columnType: _isp.ColumnType.uuid,
          isNullable: false,
          dartType: 'UuidValue',
        ),
        _isp.ColumnDefinition(
          name: 'fileId',
          columnType: _isp.ColumnType.uuid,
          isNullable: false,
          dartType: 'UuidValue',
        ),
        _isp.ColumnDefinition(
          name: 'path',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'byteSize',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'sha256',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'verifiedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'unreferencedSince',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'deletionStartedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'deletedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'offline_files_object_file_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'spaceUuid',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'fileId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'offline_files_reservation',
      dartName: 'OfflineFileReservation',
      schema: 'public',
      module: 'serverpod_offline_files',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'spaceUuid',
          columnType: _isp.ColumnType.uuid,
          isNullable: false,
          dartType: 'UuidValue',
        ),
        _isp.ColumnDefinition(
          name: 'fileId',
          columnType: _isp.ColumnType.uuid,
          isNullable: false,
          dartType: 'UuidValue',
        ),
        _isp.ColumnDefinition(
          name: 'byteSize',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'sha256',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'expiresAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'offline_files_reservation_file_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'spaceUuid',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'fileId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'offline_files_reservation_expiry_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'expiresAt',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
  ];

  void registerHostProtocol(
    String projectName,
    _is.SerializationManager protocol,
  ) {
    _hostProtocols.add(protocol);
  }

  static String? getClassNameFromObjectJson(dynamic data) => _is.ProtocolDeserialization.normalizeClassName(
    _is.ProtocolDeserialization.readClassName(data),
    prefix: 'serverpod_offline_files.',
  );

  @override
  T deserialize<T>(
    dynamic data, [
    Type? t,
  ]) {
    t ??= T;
    final rawDataClassName = _is.ProtocolDeserialization.readClassName(data);
    final dataClassName = _is.ProtocolDeserialization.normalizeClassName(
      rawDataClassName,
      prefix: 'serverpod_offline_files.',
    );
    if (dataClassName != null && dataClassName != getClassNameForType(t)) {
      try {
        return deserializeByClassName({
          'className': dataClassName,
          'data': data,
        });
      } on _is.DeserializationClassNameNotFoundException catch (_) {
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
    if (t == _ichejj8m.OfflineFileObject) {
      return _ichejj8m.OfflineFileObject.fromJson(data) as T;
    }
    if (t == _i2a8yyjm.OfflineFileReservation) {
      return _i2a8yyjm.OfflineFileReservation.fromJson(data) as T;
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
    if (t == _is.getType<_idqx814s.OfflineFile?>()) {
      return (data != null ? _idqx814s.OfflineFile.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_irpajao1.OfflineFileDownload?>()) {
      return (data != null ? _irpajao1.OfflineFileDownload.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ichejj8m.OfflineFileObject?>()) {
      return (data != null ? _ichejj8m.OfflineFileObject.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i2a8yyjm.OfflineFileReservation?>()) {
      return (data != null ? _i2a8yyjm.OfflineFileReservation.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iiz1u1nd.OfflineFileUpload?>()) {
      return (data != null ? _iiz1u1nd.OfflineFileUpload.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iz2oiy8o.OfflineFilesException?>()) {
      return (data != null ? _iz2oiy8o.OfflineFilesException.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iskic4bn.OfflineFilesProblem?>()) {
      return (data != null ? _iskic4bn.OfflineFilesProblem.fromJson(data) : null) as T;
    }
    if (t == Set<_is.UuidValue>) {
      return (data as List).map((e) => deserialize<_is.UuidValue>(e)).toSet() as T;
    }
    final modules = deserializationMetadata.modulesForDeserialization(
      t,
      className: rawDataClassName,
    );
    for (final module in modules) {
      try {
        return module.deserialize<T>(data, t);
      } on _is.DeserializationTypeNotFoundException catch (_) {}
    }

    return super.deserialize<T>(data, t);
  }

  static String? getClassNameForType(Type type) {
    return switch (type) {
      _idqx814s.OfflineFile => 'OfflineFile',
      _irpajao1.OfflineFileDownload => 'OfflineFileDownload',
      _ichejj8m.OfflineFileObject => 'OfflineFileObject',
      _i2a8yyjm.OfflineFileReservation => 'OfflineFileReservation',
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
      case _ichejj8m.OfflineFileObject():
        return 'OfflineFileObject';
      case _i2a8yyjm.OfflineFileReservation():
        return 'OfflineFileReservation';
      case _iiz1u1nd.OfflineFileUpload():
        return 'OfflineFileUpload';
      case _iz2oiy8o.OfflineFilesException():
        return 'OfflineFilesException';
      case _iskic4bn.OfflineFilesProblem():
        return 'OfflineFilesProblem';
    }
    className = _isp.Protocol().getClassNameForObject(data);
    if (className != null) {
      return className.contains('.') ? className : 'serverpod.$className';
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
    if (dataClassName == 'OfflineFileObject') {
      return deserialize<_ichejj8m.OfflineFileObject>(data['data']);
    }
    if (dataClassName == 'OfflineFileReservation') {
      return deserialize<_i2a8yyjm.OfflineFileReservation>(data['data']);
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
      return _izehhkf5.Protocol().deserializeByClassName({
        ...data,
        'className': dataClassName.substring(23),
      });
    }
    if (dataClassName.startsWith('serverpod.')) {
      return _isp.Protocol().deserializeByClassName({
        ...data,
        'className': dataClassName.substring(10),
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
          ? _is.SerializationManager.toEncodableForProtocol(wrapped)
          : _is.SerializationManager.toEncodable(wrapped);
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
        } on _is.DeserializationClassNameNotFoundException catch (_) {}
      }
    }
    return deserializeByClassName(value);
  }

  @override
  _is.Table? getTableForType(Type t) {
    {
      var table = _izehhkf5.Protocol().getTableForType(t);
      if (table != null) {
        return table;
      }
    }
    {
      var table = _isp.Protocol().getTableForType(t);
      if (table != null) {
        return table;
      }
    }
    switch (t) {
      case _idqx814s.OfflineFile:
        return _idqx814s.OfflineFile.t;
      case _ichejj8m.OfflineFileObject:
        return _ichejj8m.OfflineFileObject.t;
      case _i2a8yyjm.OfflineFileReservation:
        return _i2a8yyjm.OfflineFileReservation.t;
    }
    return null;
  }

  @override
  List<_isp.TableDefinition> getTargetTableDefinitions() => targetTableDefinitions;

  @override
  List<_isp.TableDefinition> getOwnTableDefinitions() => _ownTableDefinitions;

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
      return _izehhkf5.Protocol().mapRecordToJson(record);
    } catch (_) {}
    throw Exception('Unsupported record type ${record.runtimeType}');
  }
}
