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

/// Room for a file that is being uploaded, and what it has to be.
abstract class OfflineFileReservation implements _is.TableRow<int?>, _is.ProtocolSerialization {
  OfflineFileReservation._({
    this.id,
    required this.spaceUuid,
    required this.fileId,
    required this.byteSize,
    required this.sha256,
    required this.expiresAt,
  });

  factory OfflineFileReservation({
    int? id,
    required _is.UuidValue spaceUuid,
    required _is.UuidValue fileId,
    required int byteSize,
    required String sha256,
    required DateTime expiresAt,
  }) = _OfflineFileReservationImpl;

  factory OfflineFileReservation.fromJson(Map<String, dynamic> jsonSerialization) {
    return OfflineFileReservation(
      id: jsonSerialization['id'] as int?,
      spaceUuid: _is.UuidValueJsonExtension.fromJson(jsonSerialization['spaceUuid']),
      fileId: _is.UuidValueJsonExtension.fromJson(jsonSerialization['fileId']),
      byteSize: jsonSerialization['byteSize'] as int,
      sha256: jsonSerialization['sha256'] as String,
      expiresAt: _is.DateTimeJsonExtension.fromJson(jsonSerialization['expiresAt']),
    );
  }

  static final t = OfflineFileReservationTable();

  static const db = OfflineFileReservationRepository._();

  @override
  int? id;

  _is.UuidValue spaceUuid;

  _is.UuidValue fileId;

  int byteSize;

  String sha256;

  DateTime expiresAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [OfflineFileReservation]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  OfflineFileReservation copyWith({
    int? id,
    _is.UuidValue? spaceUuid,
    _is.UuidValue? fileId,
    int? byteSize,
    String? sha256,
    DateTime? expiresAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'serverpod_offline_files.OfflineFileReservation',
      if (id != null) 'id': id,
      'spaceUuid': spaceUuid.toJson(),
      'fileId': fileId.toJson(),
      'byteSize': byteSize,
      'sha256': sha256,
      'expiresAt': expiresAt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static OfflineFileReservationInclude include() {
    return OfflineFileReservationInclude._();
  }

  static OfflineFileReservationIncludeList includeList({
    _is.WhereExpressionBuilder<OfflineFileReservationTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<OfflineFileReservationTable>? orderBy,
    _is.OrderByListBuilder<OfflineFileReservationTable>? orderByList,
    OfflineFileReservationInclude? include,
  }) {
    return OfflineFileReservationIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(OfflineFileReservation.t),
      orderByList: orderByList?.call(OfflineFileReservation.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _OfflineFileReservationImpl extends OfflineFileReservation {
  _OfflineFileReservationImpl({
    int? id,
    required _is.UuidValue spaceUuid,
    required _is.UuidValue fileId,
    required int byteSize,
    required String sha256,
    required DateTime expiresAt,
  }) : super._(
         id: id,
         spaceUuid: spaceUuid,
         fileId: fileId,
         byteSize: byteSize,
         sha256: sha256,
         expiresAt: expiresAt,
       );

  /// Returns a shallow copy of this [OfflineFileReservation]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  OfflineFileReservation copyWith({
    Object? id = _Undefined,
    _is.UuidValue? spaceUuid,
    _is.UuidValue? fileId,
    int? byteSize,
    String? sha256,
    DateTime? expiresAt,
  }) {
    return OfflineFileReservation(
      id: id is int? ? id : this.id,
      spaceUuid: spaceUuid ?? this.spaceUuid,
      fileId: fileId ?? this.fileId,
      byteSize: byteSize ?? this.byteSize,
      sha256: sha256 ?? this.sha256,
      expiresAt: expiresAt ?? this.expiresAt,
    );
  }
}

class OfflineFileReservationUpdateTable extends _is.UpdateTable<OfflineFileReservationTable> {
  OfflineFileReservationUpdateTable(super.table);

  _is.ColumnValue<_is.UuidValue, _is.UuidValue> spaceUuid(_is.UuidValue value) => _is.ColumnValue(
    table.spaceUuid,
    value,
  );

  _is.ColumnValue<_is.UuidValue, _is.UuidValue> fileId(_is.UuidValue value) => _is.ColumnValue(
    table.fileId,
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

  _is.ColumnValue<DateTime, DateTime> expiresAt(DateTime value) => _is.ColumnValue(
    table.expiresAt,
    value,
  );
}

class OfflineFileReservationTable extends _is.Table<int?> {
  OfflineFileReservationTable({super.tableRelation}) : super(tableName: 'offline_files_reservation') {
    updateTable = OfflineFileReservationUpdateTable(this);
    spaceUuid = _is.ColumnUuid(
      'spaceUuid',
      this,
    );
    fileId = _is.ColumnUuid(
      'fileId',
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
    expiresAt = _is.ColumnDateTime(
      'expiresAt',
      this,
    );
  }

  late final OfflineFileReservationUpdateTable updateTable;

  late final _is.ColumnUuid spaceUuid;

  late final _is.ColumnUuid fileId;

  late final _is.ColumnInt byteSize;

  late final _is.ColumnString sha256;

  late final _is.ColumnDateTime expiresAt;

  @override
  List<_is.Column> get columns => [
    id,
    spaceUuid,
    fileId,
    byteSize,
    sha256,
    expiresAt,
  ];
}

class OfflineFileReservationInclude extends _is.IncludeObject {
  OfflineFileReservationInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => OfflineFileReservation.t;
}

class OfflineFileReservationIncludeList extends _is.IncludeList {
  OfflineFileReservationIncludeList._({
    _is.WhereExpressionBuilder<OfflineFileReservationTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(OfflineFileReservation.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => OfflineFileReservation.t;
}

class OfflineFileReservationRepository {
  const OfflineFileReservationRepository._();

  /// Returns a list of [OfflineFileReservation]s matching the given query parameters.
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
  Future<List<OfflineFileReservation>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<OfflineFileReservationTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<OfflineFileReservationTable>? orderBy,
    _is.OrderByListBuilder<OfflineFileReservationTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<OfflineFileReservation>(
      where: where?.call(OfflineFileReservation.t),
      orderBy: orderBy?.call(OfflineFileReservation.t),
      orderByList: orderByList?.call(OfflineFileReservation.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [OfflineFileReservation]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `OfflineFileReservation.t`.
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
  _ida.Stream<List<OfflineFileReservation>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<OfflineFileReservationTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<OfflineFileReservationTable>? orderBy,
    _is.OrderByListBuilder<OfflineFileReservationTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<OfflineFileReservation>(
      where: where?.call(OfflineFileReservation.t),
      orderBy: orderBy?.call(OfflineFileReservation.t),
      orderByList: orderByList?.call(OfflineFileReservation.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [OfflineFileReservation] matching the given query parameters.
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
  Future<OfflineFileReservation?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<OfflineFileReservationTable>? where,
    int? offset,
    _is.OrderByBuilder<OfflineFileReservationTable>? orderBy,
    _is.OrderByListBuilder<OfflineFileReservationTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<OfflineFileReservation>(
      where: where?.call(OfflineFileReservation.t),
      orderBy: orderBy?.call(OfflineFileReservation.t),
      orderByList: orderByList?.call(OfflineFileReservation.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [OfflineFileReservation] by its [id] or null if no such row exists.
  Future<OfflineFileReservation?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<OfflineFileReservation>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [OfflineFileReservation]s in the list and returns the inserted rows.
  ///
  /// The returned [OfflineFileReservation]s will have their `id` fields set.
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
  Future<List<OfflineFileReservation>> insert(
    _is.DatabaseSession session,
    List<OfflineFileReservation> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<OfflineFileReservation>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [OfflineFileReservation] and returns the inserted row.
  ///
  /// The returned [OfflineFileReservation] will have its `id` field set.
  Future<OfflineFileReservation> insertRow(
    _is.DatabaseSession session,
    OfflineFileReservation row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<OfflineFileReservation>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [OfflineFileReservation]s in the list and returns the resulting rows.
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
  /// The returned [OfflineFileReservation]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<OfflineFileReservation>> upsert(
    _is.DatabaseSession session,
    List<OfflineFileReservation> rows, {
    required _is.ColumnSelections<OfflineFileReservationTable> conflictColumns,
    _is.ColumnSelections<OfflineFileReservationTable>? updateColumns,
    _is.WhereExpressionBuilder<OfflineFileReservationTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<OfflineFileReservation>(
      rows,
      conflictColumns: conflictColumns(OfflineFileReservation.t),
      updateColumns: updateColumns?.call(OfflineFileReservation.t),
      updateWhere: updateWhere?.call(OfflineFileReservation.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [OfflineFileReservation] and returns the resulting row.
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
  /// The returned [OfflineFileReservation] will have its `id` field set.
  Future<OfflineFileReservation?> upsertRow(
    _is.DatabaseSession session,
    OfflineFileReservation row, {
    required _is.ColumnSelections<OfflineFileReservationTable> conflictColumns,
    _is.ColumnSelections<OfflineFileReservationTable>? updateColumns,
    _is.WhereExpressionBuilder<OfflineFileReservationTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<OfflineFileReservation>(
      row,
      conflictColumns: conflictColumns(OfflineFileReservation.t),
      updateColumns: updateColumns?.call(OfflineFileReservation.t),
      updateWhere: updateWhere?.call(OfflineFileReservation.t),
      transaction: transaction,
    );
  }

  /// Updates all [OfflineFileReservation]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<OfflineFileReservation>> update(
    _is.DatabaseSession session,
    List<OfflineFileReservation> rows, {
    _is.ColumnSelections<OfflineFileReservationTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<OfflineFileReservation>(
      rows,
      columns: columns?.call(OfflineFileReservation.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [OfflineFileReservation]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<OfflineFileReservation> updateRow(
    _is.DatabaseSession session,
    OfflineFileReservation row, {
    _is.ColumnSelections<OfflineFileReservationTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<OfflineFileReservation>(
      row,
      columns: columns?.call(OfflineFileReservation.t),
      transaction: transaction,
    );
  }

  /// Updates a single [OfflineFileReservation] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<OfflineFileReservation?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<OfflineFileReservationUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<OfflineFileReservation>(
      id,
      columnValues: columnValues(OfflineFileReservation.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [OfflineFileReservation]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<OfflineFileReservation>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<OfflineFileReservationUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<OfflineFileReservationTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<OfflineFileReservationTable>? orderBy,
    _is.OrderByListBuilder<OfflineFileReservationTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<OfflineFileReservation>(
      columnValues: columnValues(OfflineFileReservation.t.updateTable),
      where: where(OfflineFileReservation.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(OfflineFileReservation.t),
      orderByList: orderByList?.call(OfflineFileReservation.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [OfflineFileReservation]s in the list and returns the deleted rows.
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
  Future<List<OfflineFileReservation>> delete(
    _is.DatabaseSession session,
    List<OfflineFileReservation> rows, {
    _is.OrderByBuilder<OfflineFileReservationTable>? orderBy,
    _is.OrderByListBuilder<OfflineFileReservationTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<OfflineFileReservation>(
      rows,
      orderBy: orderBy?.call(OfflineFileReservation.t),
      orderByList: orderByList?.call(OfflineFileReservation.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [OfflineFileReservation].
  Future<OfflineFileReservation> deleteRow(
    _is.DatabaseSession session,
    OfflineFileReservation row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<OfflineFileReservation>(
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
  Future<List<OfflineFileReservation>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<OfflineFileReservationTable> where,
    _is.OrderByBuilder<OfflineFileReservationTable>? orderBy,
    _is.OrderByListBuilder<OfflineFileReservationTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<OfflineFileReservation>(
      where: where(OfflineFileReservation.t),
      orderBy: orderBy?.call(OfflineFileReservation.t),
      orderByList: orderByList?.call(OfflineFileReservation.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<OfflineFileReservationTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<OfflineFileReservation>(
      where: where?.call(OfflineFileReservation.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [OfflineFileReservation] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<OfflineFileReservationTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<OfflineFileReservation>(
      where: where(OfflineFileReservation.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
