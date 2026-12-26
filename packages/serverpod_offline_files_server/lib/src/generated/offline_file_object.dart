/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'dart:async' as _ida;
import 'package:serverpod/serverpod.dart' as _is;

/// The bytes of a file that the server has checked. This decides, not what a client says.
abstract class OfflineFileObject implements _is.TableRow<int?>, _is.ProtocolSerialization {
  OfflineFileObject._({
    this.id,
    required this.spaceUuid,
    required this.fileId,
    required this.path,
    required this.byteSize,
    required this.sha256,
    required this.verifiedAt,
    this.unreferencedSince,
    this.deletionStartedAt,
    this.deletedAt,
  });

  factory OfflineFileObject({
    int? id,
    required _is.UuidValue spaceUuid,
    required _is.UuidValue fileId,
    required String path,
    required int byteSize,
    required String sha256,
    required DateTime verifiedAt,
    DateTime? unreferencedSince,
    DateTime? deletionStartedAt,
    DateTime? deletedAt,
  }) = _OfflineFileObjectImpl;

  factory OfflineFileObject.fromJson(Map<String, dynamic> jsonSerialization) {
    return OfflineFileObject(
      id: jsonSerialization['id'] as int?,
      spaceUuid: _is.UuidValueJsonExtension.fromJson(jsonSerialization['spaceUuid']),
      fileId: _is.UuidValueJsonExtension.fromJson(jsonSerialization['fileId']),
      path: jsonSerialization['path'] as String,
      byteSize: jsonSerialization['byteSize'] as int,
      sha256: jsonSerialization['sha256'] as String,
      verifiedAt: _is.DateTimeJsonExtension.fromJson(jsonSerialization['verifiedAt']),
      unreferencedSince: jsonSerialization['unreferencedSince'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['unreferencedSince']),
      deletionStartedAt: jsonSerialization['deletionStartedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['deletionStartedAt']),
      deletedAt: jsonSerialization['deletedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['deletedAt']),
    );
  }

  static final t = OfflineFileObjectTable();

  static const db = OfflineFileObjectRepository._();

  @override
  int? id;

  _is.UuidValue spaceUuid;

  _is.UuidValue fileId;

  /// In the storage.
  String path;

  int byteSize;

  String sha256;

  DateTime verifiedAt;

  /// Since when nothing refers to the file, or null.
  DateTime? unreferencedSince;

  /// The ID was retired under the space lock. Storage cleanup may still be pending.
  DateTime? deletionStartedAt;

  /// Storage deletion succeeded and these bytes no longer count against quota.
  DateTime? deletedAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [OfflineFileObject]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  OfflineFileObject copyWith({
    int? id,
    _is.UuidValue? spaceUuid,
    _is.UuidValue? fileId,
    String? path,
    int? byteSize,
    String? sha256,
    DateTime? verifiedAt,
    DateTime? unreferencedSince = const _is.$UndefinedDateTime(),
    DateTime? deletionStartedAt = const _is.$UndefinedDateTime(),
    DateTime? deletedAt = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'serverpod_offline_files.OfflineFileObject',
      if (id != null) 'id': id,
      'spaceUuid': spaceUuid.toJson(),
      'fileId': fileId.toJson(),
      'path': path,
      'byteSize': byteSize,
      'sha256': sha256,
      'verifiedAt': verifiedAt.toJson(),
      if (unreferencedSince != null) 'unreferencedSince': unreferencedSince?.toJson(),
      if (deletionStartedAt != null) 'deletionStartedAt': deletionStartedAt?.toJson(),
      if (deletedAt != null) 'deletedAt': deletedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static OfflineFileObjectInclude include() {
    return OfflineFileObjectInclude._();
  }

  static OfflineFileObjectIncludeList includeList({
    _is.WhereExpressionBuilder<OfflineFileObjectTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<OfflineFileObjectTable>? orderBy,
    _is.OrderByListBuilder<OfflineFileObjectTable>? orderByList,
    OfflineFileObjectInclude? include,
  }) {
    return OfflineFileObjectIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(OfflineFileObject.t),
      orderByList: orderByList?.call(OfflineFileObject.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _OfflineFileObjectImpl extends OfflineFileObject {
  _OfflineFileObjectImpl({
    int? id,
    required _is.UuidValue spaceUuid,
    required _is.UuidValue fileId,
    required String path,
    required int byteSize,
    required String sha256,
    required DateTime verifiedAt,
    DateTime? unreferencedSince,
    DateTime? deletionStartedAt,
    DateTime? deletedAt,
  }) : super._(
         id: id,
         spaceUuid: spaceUuid,
         fileId: fileId,
         path: path,
         byteSize: byteSize,
         sha256: sha256,
         verifiedAt: verifiedAt,
         unreferencedSince: unreferencedSince,
         deletionStartedAt: deletionStartedAt,
         deletedAt: deletedAt,
       );

  /// Returns a shallow copy of this [OfflineFileObject]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  OfflineFileObject copyWith({
    Object? id = _Undefined,
    _is.UuidValue? spaceUuid,
    _is.UuidValue? fileId,
    String? path,
    int? byteSize,
    String? sha256,
    DateTime? verifiedAt,
    DateTime? unreferencedSince = const _is.$UndefinedDateTime(),
    DateTime? deletionStartedAt = const _is.$UndefinedDateTime(),
    DateTime? deletedAt = const _is.$UndefinedDateTime(),
  }) {
    return OfflineFileObject(
      id: id is int? ? id : this.id,
      spaceUuid: spaceUuid ?? this.spaceUuid,
      fileId: fileId ?? this.fileId,
      path: path ?? this.path,
      byteSize: byteSize ?? this.byteSize,
      sha256: sha256 ?? this.sha256,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      unreferencedSince: unreferencedSince is _is.UndefinedSentinel ? this.unreferencedSince : unreferencedSince,
      deletionStartedAt: deletionStartedAt is _is.UndefinedSentinel ? this.deletionStartedAt : deletionStartedAt,
      deletedAt: deletedAt is _is.UndefinedSentinel ? this.deletedAt : deletedAt,
    );
  }
}

class OfflineFileObjectUpdateTable extends _is.UpdateTable<OfflineFileObjectTable> {
  OfflineFileObjectUpdateTable(super.table);

  _is.ColumnValue<_is.UuidValue, _is.UuidValue> spaceUuid(_is.UuidValue value) => _is.ColumnValue(
    table.spaceUuid,
    value,
  );

  _is.ColumnValue<_is.UuidValue, _is.UuidValue> fileId(_is.UuidValue value) => _is.ColumnValue(
    table.fileId,
    value,
  );

  _is.ColumnValue<String, String> path(String value) => _is.ColumnValue(
    table.path,
    value,
  );

  _is.ColumnValue<int, int> byteSize(int value) => _is.ColumnValue(
    table.byteSize,
    value,
  );

  _is.ColumnValue<String, String> sha256(String value) => _is.ColumnValue(
    table.sha256,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> verifiedAt(DateTime value) => _is.ColumnValue(
    table.verifiedAt,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> unreferencedSince(DateTime? value) => _is.ColumnValue(
    table.unreferencedSince,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> deletionStartedAt(DateTime? value) => _is.ColumnValue(
    table.deletionStartedAt,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> deletedAt(DateTime? value) => _is.ColumnValue(
    table.deletedAt,
    value,
  );
}

class OfflineFileObjectTable extends _is.Table<int?> {
  OfflineFileObjectTable({super.tableRelation}) : super(tableName: 'offline_files_object') {
    updateTable = OfflineFileObjectUpdateTable(this);
    spaceUuid = _is.ColumnUuid(
      'spaceUuid',
      this,
    );
    fileId = _is.ColumnUuid(
      'fileId',
      this,
    );
    path = _is.ColumnString(
      'path',
      this,
    );
    byteSize = _is.ColumnInt(
      'byteSize',
      this,
    );
    sha256 = _is.ColumnString(
      'sha256',
      this,
    );
    verifiedAt = _is.ColumnDateTime(
      'verifiedAt',
      this,
    );
    unreferencedSince = _is.ColumnDateTime(
      'unreferencedSince',
      this,
    );
    deletionStartedAt = _is.ColumnDateTime(
      'deletionStartedAt',
      this,
    );
    deletedAt = _is.ColumnDateTime(
      'deletedAt',
      this,
    );
  }

  late final OfflineFileObjectUpdateTable updateTable;

  late final _is.ColumnUuid spaceUuid;

  late final _is.ColumnUuid fileId;

  /// In the storage.
  late final _is.ColumnString path;

  late final _is.ColumnInt byteSize;

  late final _is.ColumnString sha256;

  late final _is.ColumnDateTime verifiedAt;

  /// Since when nothing refers to the file, or null.
  late final _is.ColumnDateTime unreferencedSince;

  /// The ID was retired under the space lock. Storage cleanup may still be pending.
  late final _is.ColumnDateTime deletionStartedAt;

  /// Storage deletion succeeded and these bytes no longer count against quota.
  late final _is.ColumnDateTime deletedAt;

  @override
  List<_is.Column> get columns => [
    id,
    spaceUuid,
    fileId,
    path,
    byteSize,
    sha256,
    verifiedAt,
    unreferencedSince,
    deletionStartedAt,
    deletedAt,
  ];
}

class OfflineFileObjectInclude extends _is.IncludeObject {
  OfflineFileObjectInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => OfflineFileObject.t;
}

class OfflineFileObjectIncludeList extends _is.IncludeList {
  OfflineFileObjectIncludeList._({
    _is.WhereExpressionBuilder<OfflineFileObjectTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(OfflineFileObject.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => OfflineFileObject.t;
}

class OfflineFileObjectRepository {
  const OfflineFileObjectRepository._();

  /// Returns a list of [OfflineFileObject]s matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// ```dart
  /// var persons = await Persons.db.find(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// );
  /// ```
  Future<List<OfflineFileObject>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<OfflineFileObjectTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<OfflineFileObjectTable>? orderBy,
    _is.OrderByListBuilder<OfflineFileObjectTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<OfflineFileObject>(
      where: where?.call(OfflineFileObject.t),
      orderBy: orderBy?.call(OfflineFileObject.t),
      orderByList: orderByList?.call(OfflineFileObject.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [OfflineFileObject]s matching the given query parameters every time the
  /// source tables are modified.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// Use [throttle] to specify the minimum interval between queries. It can
  /// also be set to `null`, in which case the stream will only be throttled
  /// when its subscription is paused.
  ///
  /// Source tables are collected from the queried table, [where], [orderBy],
  /// [orderByList], and the [include] graph. [alsoTriggerOnTables] is added
  /// to that set. Pass [Table] instances such as `OfflineFileObject.t`.
  ///
  /// Raw [Expression] SQL is not inspected. Tables referenced only in raw
  /// SQL must be passed via [alsoTriggerOnTables].
  ///
  /// The stream always reads committed state and never joins an ambient
  /// [Transaction]. Emissions for a write fire after that write commits.
  ///
  /// Currently only supported on SQLite. Calling this method on PostgreSQL
  /// throws an [UnsupportedError].
  ///
  /// ```dart
  /// var subscription = Persons.db.watch(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// ).listen((persons) {
  ///   // Handle the latest matching rows.
  /// });
  /// ```
  _ida.Stream<List<OfflineFileObject>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<OfflineFileObjectTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<OfflineFileObjectTable>? orderBy,
    _is.OrderByListBuilder<OfflineFileObjectTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<OfflineFileObject>(
      where: where?.call(OfflineFileObject.t),
      orderBy: orderBy?.call(OfflineFileObject.t),
      orderByList: orderByList?.call(OfflineFileObject.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [OfflineFileObject] matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// [offset] defines how many items to skip, after which the next one will be picked.
  ///
  /// ```dart
  /// var youngestPerson = await Persons.db.findFirstRow(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.age,
  /// );
  /// ```
  Future<OfflineFileObject?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<OfflineFileObjectTable>? where,
    int? offset,
    _is.OrderByBuilder<OfflineFileObjectTable>? orderBy,
    _is.OrderByListBuilder<OfflineFileObjectTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<OfflineFileObject>(
      where: where?.call(OfflineFileObject.t),
      orderBy: orderBy?.call(OfflineFileObject.t),
      orderByList: orderByList?.call(OfflineFileObject.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [OfflineFileObject] by its [id] or null if no such row exists.
  Future<OfflineFileObject?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<OfflineFileObject>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [OfflineFileObject]s in the list and returns the inserted rows.
  ///
  /// The returned [OfflineFileObject]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// insert, none of the rows will be inserted.
  ///
  /// If [ignoreConflicts] is set to `true`, rows that conflict with existing
  /// rows are silently skipped, and only the successfully inserted rows are
  /// returned.
  ///
  /// If [noReturn] is set to `true`, the inserted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<OfflineFileObject>> insert(
    _is.DatabaseSession session,
    List<OfflineFileObject> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<OfflineFileObject>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [OfflineFileObject] and returns the inserted row.
  ///
  /// The returned [OfflineFileObject] will have its `id` field set.
  Future<OfflineFileObject> insertRow(
    _is.DatabaseSession session,
    OfflineFileObject row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<OfflineFileObject>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [OfflineFileObject]s in the list and returns the resulting rows.
  ///
  /// If a row conflicts on the given [conflictColumns], the existing row is
  /// updated with the new values. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies to rows matching the
  /// given expression. Conflicting rows that don't match are skipped and not
  /// returned, so the resulting list may be shorter than [rows].
  ///
  /// The returned [OfflineFileObject]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<OfflineFileObject>> upsert(
    _is.DatabaseSession session,
    List<OfflineFileObject> rows, {
    required _is.ColumnSelections<OfflineFileObjectTable> conflictColumns,
    _is.ColumnSelections<OfflineFileObjectTable>? updateColumns,
    _is.WhereExpressionBuilder<OfflineFileObjectTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<OfflineFileObject>(
      rows,
      conflictColumns: conflictColumns(OfflineFileObject.t),
      updateColumns: updateColumns?.call(OfflineFileObject.t),
      updateWhere: updateWhere?.call(OfflineFileObject.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [OfflineFileObject] and returns the resulting row.
  ///
  /// If the row conflicts on the given [conflictColumns], the existing row is
  /// updated. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies when the existing
  /// row matches the expression. Returns `null` if no row was affected — for
  /// example when [updateWhere] does not match the conflicting row.
  ///
  /// The returned [OfflineFileObject] will have its `id` field set.
  Future<OfflineFileObject?> upsertRow(
    _is.DatabaseSession session,
    OfflineFileObject row, {
    required _is.ColumnSelections<OfflineFileObjectTable> conflictColumns,
    _is.ColumnSelections<OfflineFileObjectTable>? updateColumns,
    _is.WhereExpressionBuilder<OfflineFileObjectTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<OfflineFileObject>(
      row,
      conflictColumns: conflictColumns(OfflineFileObject.t),
      updateColumns: updateColumns?.call(OfflineFileObject.t),
      updateWhere: updateWhere?.call(OfflineFileObject.t),
      transaction: transaction,
    );
  }

  /// Updates all [OfflineFileObject]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<OfflineFileObject>> update(
    _is.DatabaseSession session,
    List<OfflineFileObject> rows, {
    _is.ColumnSelections<OfflineFileObjectTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<OfflineFileObject>(
      rows,
      columns: columns?.call(OfflineFileObject.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [OfflineFileObject]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<OfflineFileObject> updateRow(
    _is.DatabaseSession session,
    OfflineFileObject row, {
    _is.ColumnSelections<OfflineFileObjectTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<OfflineFileObject>(
      row,
      columns: columns?.call(OfflineFileObject.t),
      transaction: transaction,
    );
  }

  /// Updates a single [OfflineFileObject] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<OfflineFileObject?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<OfflineFileObjectUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<OfflineFileObject>(
      id,
      columnValues: columnValues(OfflineFileObject.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [OfflineFileObject]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<OfflineFileObject>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<OfflineFileObjectUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<OfflineFileObjectTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<OfflineFileObjectTable>? orderBy,
    _is.OrderByListBuilder<OfflineFileObjectTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<OfflineFileObject>(
      columnValues: columnValues(OfflineFileObject.t.updateTable),
      where: where(OfflineFileObject.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(OfflineFileObject.t),
      orderByList: orderByList?.call(OfflineFileObject.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [OfflineFileObject]s in the list and returns the deleted rows.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// This is an atomic operation, meaning that if one of the rows fail to
  /// be deleted, none of the rows will be deleted.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<OfflineFileObject>> delete(
    _is.DatabaseSession session,
    List<OfflineFileObject> rows, {
    _is.OrderByBuilder<OfflineFileObjectTable>? orderBy,
    _is.OrderByListBuilder<OfflineFileObjectTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<OfflineFileObject>(
      rows,
      orderBy: orderBy?.call(OfflineFileObject.t),
      orderByList: orderByList?.call(OfflineFileObject.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [OfflineFileObject].
  Future<OfflineFileObject> deleteRow(
    _is.DatabaseSession session,
    OfflineFileObject row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<OfflineFileObject>(
      row,
      transaction: transaction,
    );
  }

  /// Deletes all rows matching the [where] expression.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<OfflineFileObject>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<OfflineFileObjectTable> where,
    _is.OrderByBuilder<OfflineFileObjectTable>? orderBy,
    _is.OrderByListBuilder<OfflineFileObjectTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<OfflineFileObject>(
      where: where(OfflineFileObject.t),
      orderBy: orderBy?.call(OfflineFileObject.t),
      orderByList: orderByList?.call(OfflineFileObject.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<OfflineFileObjectTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<OfflineFileObject>(
      where: where?.call(OfflineFileObject.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [OfflineFileObject] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<OfflineFileObjectTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<OfflineFileObject>(
      where: where(OfflineFileObject.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
