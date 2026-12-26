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
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'package:serverpod_database/serverpod_database.dart' as _isd;

/// A file, without its bytes. It never changes: another content is another file.
abstract class OfflineFile implements _isd.TableRow<_isc.UuidValue?>, _isc.ProtocolSerialization {
  OfflineFile._({
    this.id,
    this.spaceId,
    required this.contentType,
    required this.byteSize,
    required this.sha256,
    this.uploadedAt,
  });

  factory OfflineFile({
    _isc.UuidValue? id,
    int? spaceId,
    required String contentType,
    required int byteSize,
    required String sha256,
    DateTime? uploadedAt,
  }) = _OfflineFileImpl;

  factory OfflineFile.fromJson(Map<String, dynamic> jsonSerialization) {
    return OfflineFile(
      id: jsonSerialization['id'] == null ? null : _isc.UuidValueJsonExtension.fromJson(jsonSerialization['id']),
      spaceId: jsonSerialization['spaceId'] as int?,
      contentType: jsonSerialization['contentType'] as String,
      byteSize: jsonSerialization['byteSize'] as int,
      sha256: jsonSerialization['sha256'] as String,
      uploadedAt: jsonSerialization['uploadedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['uploadedAt']),
    );
  }

  static final t = OfflineFileTable();

  static const db = OfflineFileRepository._();

  @override
  _isc.UuidValue? id;

  /// The space owning this row. Maintained by the sync engine.
  int? spaceId;

  String contentType;

  int byteSize;

  /// In lower-case hexadecimal.
  String sha256;

  /// When the server confirmed the bytes, or null before. Only a hint: a client can write it too.
  DateTime? uploadedAt;

  @override
  _isd.Table<_isc.UuidValue?> get table => t;

  /// Returns a shallow copy of this [OfflineFile]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  OfflineFile copyWith({
    _isc.UuidValue? id = const _isc.$UndefinedUuidValue(),
    int? spaceId,
    String? contentType,
    int? byteSize,
    String? sha256,
    DateTime? uploadedAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'serverpod_offline_files.OfflineFile',
      if (id != null) 'id': id?.toJson(),
      if (spaceId != null) 'spaceId': spaceId,
      'contentType': contentType,
      'byteSize': byteSize,
      'sha256': sha256,
      if (uploadedAt != null) 'uploadedAt': uploadedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'serverpod_offline_files.OfflineFile',
      if (id != null) 'id': id?.toJson(),
      if (spaceId != null) 'spaceId': spaceId,
      'contentType': contentType,
      'byteSize': byteSize,
      'sha256': sha256,
      if (uploadedAt != null) 'uploadedAt': uploadedAt?.toJson(),
    };
  }

  static OfflineFileInclude include() {
    return OfflineFileInclude._();
  }

  static OfflineFileIncludeList includeList({
    _isd.WhereExpressionBuilder<OfflineFileTable>? where,
    int? limit,
    int? offset,
    _isd.OrderByBuilder<OfflineFileTable>? orderBy,
    _isd.OrderByListBuilder<OfflineFileTable>? orderByList,
    OfflineFileInclude? include,
  }) {
    return OfflineFileIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(OfflineFile.t),
      orderByList: orderByList?.call(OfflineFile.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _OfflineFileImpl extends OfflineFile {
  _OfflineFileImpl({
    _isc.UuidValue? id,
    int? spaceId,
    required String contentType,
    required int byteSize,
    required String sha256,
    DateTime? uploadedAt,
  }) : super._(
         id: id,
         spaceId: spaceId,
         contentType: contentType,
         byteSize: byteSize,
         sha256: sha256,
         uploadedAt: uploadedAt,
       );

  /// Returns a shallow copy of this [OfflineFile]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  OfflineFile copyWith({
    _isc.UuidValue? id = const _isc.$UndefinedUuidValue(),
    Object? spaceId = _Undefined,
    String? contentType,
    int? byteSize,
    String? sha256,
    DateTime? uploadedAt = const _isc.$UndefinedDateTime(),
  }) {
    return OfflineFile(
      id: id is _isc.UndefinedSentinel ? this.id : id,
      spaceId: spaceId is int? ? spaceId : this.spaceId,
      contentType: contentType ?? this.contentType,
      byteSize: byteSize ?? this.byteSize,
      sha256: sha256 ?? this.sha256,
      uploadedAt: uploadedAt is _isc.UndefinedSentinel ? this.uploadedAt : uploadedAt,
    );
  }
}

class OfflineFileUpdateTable extends _isd.UpdateTable<OfflineFileTable> {
  OfflineFileUpdateTable(super.table);

  _isd.ColumnValue<int, int> spaceId(int? value) => _isd.ColumnValue(
    table.spaceId,
    value,
  );

  _isd.ColumnValue<String, String> contentType(String value) => _isd.ColumnValue(
    table.contentType,
    value,
  );

  _isd.ColumnValue<int, int> byteSize(int value) => _isd.ColumnValue(
    table.byteSize,
    value,
  );

  _isd.ColumnValue<String, String> sha256(String value) => _isd.ColumnValue(
    table.sha256,
    value,
  );

  _isd.ColumnValue<DateTime, DateTime> uploadedAt(DateTime? value) => _isd.ColumnValue(
    table.uploadedAt,
    value,
  );
}

class OfflineFileTable extends _isd.Table<_isc.UuidValue?> {
  OfflineFileTable({super.tableRelation}) : super(tableName: 'offline_files_file') {
    updateTable = OfflineFileUpdateTable(this);
    spaceId = _isd.ColumnInt(
      'spaceId',
      this,
    );
    contentType = _isd.ColumnString(
      'contentType',
      this,
    );
    byteSize = _isd.ColumnInt(
      'byteSize',
      this,
    );
    sha256 = _isd.ColumnString(
      'sha256',
      this,
    );
    uploadedAt = _isd.ColumnDateTime(
      'uploadedAt',
      this,
    );
  }

  late final OfflineFileUpdateTable updateTable;

  /// The space owning this row. Maintained by the sync engine.
  late final _isd.ColumnInt spaceId;

  late final _isd.ColumnString contentType;

  late final _isd.ColumnInt byteSize;

  /// In lower-case hexadecimal.
  late final _isd.ColumnString sha256;

  /// When the server confirmed the bytes, or null before. Only a hint: a client can write it too.
  late final _isd.ColumnDateTime uploadedAt;

  @override
  List<_isd.Column> get columns => [
    id,
    spaceId,
    contentType,
    byteSize,
    sha256,
    uploadedAt,
  ];
}

class OfflineFileInclude extends _isd.IncludeObject {
  OfflineFileInclude._();

  @override
  Map<String, _isd.Include?> get includes => {};

  @override
  _isd.Table<_isc.UuidValue?> get table => OfflineFile.t;
}

class OfflineFileIncludeList extends _isd.IncludeList {
  OfflineFileIncludeList._({
    _isd.WhereExpressionBuilder<OfflineFileTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(OfflineFile.t);
  }

  @override
  Map<String, _isd.Include?> get includes => include?.includes ?? {};

  @override
  _isd.Table<_isc.UuidValue?> get table => OfflineFile.t;
}

class OfflineFileRepository {
  const OfflineFileRepository._();

  /// Returns a list of [OfflineFile]s matching the given query parameters.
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
  Future<List<OfflineFile>> find(
    _isd.DatabaseSession session, {
    _isd.WhereExpressionBuilder<OfflineFileTable>? where,
    int? limit,
    int? offset,
    _isd.OrderByBuilder<OfflineFileTable>? orderBy,
    _isd.OrderByListBuilder<OfflineFileTable>? orderByList,
    _isd.Transaction? transaction,
    _isd.LockMode? lockMode,
    _isd.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<OfflineFile>(
      where: where?.call(OfflineFile.t),
      orderBy: orderBy?.call(OfflineFile.t),
      orderByList: orderByList?.call(OfflineFile.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [OfflineFile]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `OfflineFile.t`.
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
  _ida.Stream<List<OfflineFile>> watch(
    _isd.DatabaseSession session, {
    _isd.WhereExpressionBuilder<OfflineFileTable>? where,
    int? limit,
    int? offset,
    _isd.OrderByBuilder<OfflineFileTable>? orderBy,
    _isd.OrderByListBuilder<OfflineFileTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_isd.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<OfflineFile>(
      where: where?.call(OfflineFile.t),
      orderBy: orderBy?.call(OfflineFile.t),
      orderByList: orderByList?.call(OfflineFile.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [OfflineFile] matching the given query parameters.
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
  Future<OfflineFile?> findFirstRow(
    _isd.DatabaseSession session, {
    _isd.WhereExpressionBuilder<OfflineFileTable>? where,
    int? offset,
    _isd.OrderByBuilder<OfflineFileTable>? orderBy,
    _isd.OrderByListBuilder<OfflineFileTable>? orderByList,
    _isd.Transaction? transaction,
    _isd.LockMode? lockMode,
    _isd.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<OfflineFile>(
      where: where?.call(OfflineFile.t),
      orderBy: orderBy?.call(OfflineFile.t),
      orderByList: orderByList?.call(OfflineFile.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [OfflineFile] by its [id] or null if no such row exists.
  Future<OfflineFile?> findById(
    _isd.DatabaseSession session,
    _isc.UuidValue id, {
    _isd.Transaction? transaction,
    _isd.LockMode? lockMode,
    _isd.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<OfflineFile>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [OfflineFile]s in the list and returns the inserted rows.
  ///
  /// The returned [OfflineFile]s will have their `id` fields set.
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
  Future<List<OfflineFile>> insert(
    _isd.DatabaseSession session,
    List<OfflineFile> rows, {
    _isd.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<OfflineFile>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [OfflineFile] and returns the inserted row.
  ///
  /// The returned [OfflineFile] will have its `id` field set.
  Future<OfflineFile> insertRow(
    _isd.DatabaseSession session,
    OfflineFile row, {
    _isd.Transaction? transaction,
  }) async {
    return session.db.insertRow<OfflineFile>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [OfflineFile]s in the list and returns the resulting rows.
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
  /// The returned [OfflineFile]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<OfflineFile>> upsert(
    _isd.DatabaseSession session,
    List<OfflineFile> rows, {
    required _isd.ColumnSelections<OfflineFileTable> conflictColumns,
    _isd.ColumnSelections<OfflineFileTable>? updateColumns,
    _isd.WhereExpressionBuilder<OfflineFileTable>? updateWhere,
    _isd.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<OfflineFile>(
      rows,
      conflictColumns: conflictColumns(OfflineFile.t),
      updateColumns: updateColumns?.call(OfflineFile.t),
      updateWhere: updateWhere?.call(OfflineFile.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [OfflineFile] and returns the resulting row.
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
  /// The returned [OfflineFile] will have its `id` field set.
  Future<OfflineFile?> upsertRow(
    _isd.DatabaseSession session,
    OfflineFile row, {
    required _isd.ColumnSelections<OfflineFileTable> conflictColumns,
    _isd.ColumnSelections<OfflineFileTable>? updateColumns,
    _isd.WhereExpressionBuilder<OfflineFileTable>? updateWhere,
    _isd.Transaction? transaction,
  }) async {
    return session.db.upsertRow<OfflineFile>(
      row,
      conflictColumns: conflictColumns(OfflineFile.t),
      updateColumns: updateColumns?.call(OfflineFile.t),
      updateWhere: updateWhere?.call(OfflineFile.t),
      transaction: transaction,
    );
  }

  /// Updates all [OfflineFile]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<OfflineFile>> update(
    _isd.DatabaseSession session,
    List<OfflineFile> rows, {
    _isd.ColumnSelections<OfflineFileTable>? columns,
    _isd.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<OfflineFile>(
      rows,
      columns: columns?.call(OfflineFile.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [OfflineFile]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<OfflineFile> updateRow(
    _isd.DatabaseSession session,
    OfflineFile row, {
    _isd.ColumnSelections<OfflineFileTable>? columns,
    _isd.Transaction? transaction,
  }) async {
    return session.db.updateRow<OfflineFile>(
      row,
      columns: columns?.call(OfflineFile.t),
      transaction: transaction,
    );
  }

  /// Updates a single [OfflineFile] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<OfflineFile?> updateById(
    _isd.DatabaseSession session,
    _isc.UuidValue id, {
    required _isd.ColumnValueListBuilder<OfflineFileUpdateTable> columnValues,
    _isd.Transaction? transaction,
  }) async {
    return session.db.updateById<OfflineFile>(
      id,
      columnValues: columnValues(OfflineFile.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [OfflineFile]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<OfflineFile>> updateWhere(
    _isd.DatabaseSession session, {
    required _isd.ColumnValueListBuilder<OfflineFileUpdateTable> columnValues,
    required _isd.WhereExpressionBuilder<OfflineFileTable> where,
    int? limit,
    int? offset,
    _isd.OrderByBuilder<OfflineFileTable>? orderBy,
    _isd.OrderByListBuilder<OfflineFileTable>? orderByList,
    _isd.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<OfflineFile>(
      columnValues: columnValues(OfflineFile.t.updateTable),
      where: where(OfflineFile.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(OfflineFile.t),
      orderByList: orderByList?.call(OfflineFile.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [OfflineFile]s in the list and returns the deleted rows.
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
  Future<List<OfflineFile>> delete(
    _isd.DatabaseSession session,
    List<OfflineFile> rows, {
    _isd.OrderByBuilder<OfflineFileTable>? orderBy,
    _isd.OrderByListBuilder<OfflineFileTable>? orderByList,
    _isd.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<OfflineFile>(
      rows,
      orderBy: orderBy?.call(OfflineFile.t),
      orderByList: orderByList?.call(OfflineFile.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [OfflineFile].
  Future<OfflineFile> deleteRow(
    _isd.DatabaseSession session,
    OfflineFile row, {
    _isd.Transaction? transaction,
  }) async {
    return session.db.deleteRow<OfflineFile>(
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
  Future<List<OfflineFile>> deleteWhere(
    _isd.DatabaseSession session, {
    required _isd.WhereExpressionBuilder<OfflineFileTable> where,
    _isd.OrderByBuilder<OfflineFileTable>? orderBy,
    _isd.OrderByListBuilder<OfflineFileTable>? orderByList,
    _isd.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<OfflineFile>(
      where: where(OfflineFile.t),
      orderBy: orderBy?.call(OfflineFile.t),
      orderByList: orderByList?.call(OfflineFile.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _isd.DatabaseSession session, {
    _isd.WhereExpressionBuilder<OfflineFileTable>? where,
    int? limit,
    _isd.Transaction? transaction,
  }) async {
    return session.db.count<OfflineFile>(
      where: where?.call(OfflineFile.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [OfflineFile] rows matching the [where] expression.
  Future<void> lockRows(
    _isd.DatabaseSession session, {
    required _isd.WhereExpressionBuilder<OfflineFileTable> where,
    required _isd.LockMode lockMode,
    required _isd.Transaction transaction,
    _isd.LockBehavior lockBehavior = _isd.LockBehavior.wait,
  }) async {
    return session.db.lockRows<OfflineFile>(
      where: where(OfflineFile.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
