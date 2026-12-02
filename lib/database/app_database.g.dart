// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $EventsTableTable extends EventsTable
    with TableInfo<$EventsTableTable, FekraEventData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EventsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
      'user_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _categoryMeta =
      const VerificationMeta('category');
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
      'category', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _subjectNameMeta =
      const VerificationMeta('subjectName');
  @override
  late final GeneratedColumn<String> subjectName = GeneratedColumn<String>(
      'subject_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _instructorOrPlaceMeta =
      const VerificationMeta('instructorOrPlace');
  @override
  late final GeneratedColumn<String> instructorOrPlace =
      GeneratedColumn<String>('instructor_or_place', aliasedName, true,
          type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _startTimeMeta =
      const VerificationMeta('startTime');
  @override
  late final GeneratedColumn<DateTime> startTime = GeneratedColumn<DateTime>(
      'start_time', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _endTimeMeta =
      const VerificationMeta('endTime');
  @override
  late final GeneratedColumn<DateTime> endTime = GeneratedColumn<DateTime>(
      'end_time', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _isRecurringMeta =
      const VerificationMeta('isRecurring');
  @override
  late final GeneratedColumn<bool> isRecurring = GeneratedColumn<bool>(
      'is_recurring', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("is_recurring" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _recurrenceRuleMeta =
      const VerificationMeta('recurrenceRule');
  @override
  late final GeneratedColumn<String> recurrenceRule = GeneratedColumn<String>(
      'recurrence_rule', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _reminderMinutesBeforeMeta =
      const VerificationMeta('reminderMinutesBefore');
  @override
  late final GeneratedColumn<int> reminderMinutesBefore = GeneratedColumn<int>(
      'reminder_minutes_before', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(30));
  static const VerificationMeta _reminderTypeMeta =
      const VerificationMeta('reminderType');
  @override
  late final GeneratedColumn<String> reminderType = GeneratedColumn<String>(
      'reminder_type', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('voice_call'));
  static const VerificationMeta _isCompletedMeta =
      const VerificationMeta('isCompleted');
  @override
  late final GeneratedColumn<bool> isCompleted = GeneratedColumn<bool>(
      'is_completed', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("is_completed" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        userId,
        title,
        category,
        subjectName,
        instructorOrPlace,
        startTime,
        endTime,
        isRecurring,
        recurrenceRule,
        reminderMinutesBefore,
        reminderType,
        isCompleted,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'events';
  @override
  VerificationContext validateIntegrity(Insertable<FekraEventData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(_userIdMeta,
          userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta));
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('category')) {
      context.handle(_categoryMeta,
          category.isAcceptableOrUnknown(data['category']!, _categoryMeta));
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('subject_name')) {
      context.handle(
          _subjectNameMeta,
          subjectName.isAcceptableOrUnknown(
              data['subject_name']!, _subjectNameMeta));
    }
    if (data.containsKey('instructor_or_place')) {
      context.handle(
          _instructorOrPlaceMeta,
          instructorOrPlace.isAcceptableOrUnknown(
              data['instructor_or_place']!, _instructorOrPlaceMeta));
    }
    if (data.containsKey('start_time')) {
      context.handle(_startTimeMeta,
          startTime.isAcceptableOrUnknown(data['start_time']!, _startTimeMeta));
    } else if (isInserting) {
      context.missing(_startTimeMeta);
    }
    if (data.containsKey('end_time')) {
      context.handle(_endTimeMeta,
          endTime.isAcceptableOrUnknown(data['end_time']!, _endTimeMeta));
    } else if (isInserting) {
      context.missing(_endTimeMeta);
    }
    if (data.containsKey('is_recurring')) {
      context.handle(
          _isRecurringMeta,
          isRecurring.isAcceptableOrUnknown(
              data['is_recurring']!, _isRecurringMeta));
    }
    if (data.containsKey('recurrence_rule')) {
      context.handle(
          _recurrenceRuleMeta,
          recurrenceRule.isAcceptableOrUnknown(
              data['recurrence_rule']!, _recurrenceRuleMeta));
    }
    if (data.containsKey('reminder_minutes_before')) {
      context.handle(
          _reminderMinutesBeforeMeta,
          reminderMinutesBefore.isAcceptableOrUnknown(
              data['reminder_minutes_before']!, _reminderMinutesBeforeMeta));
    }
    if (data.containsKey('reminder_type')) {
      context.handle(
          _reminderTypeMeta,
          reminderType.isAcceptableOrUnknown(
              data['reminder_type']!, _reminderTypeMeta));
    }
    if (data.containsKey('is_completed')) {
      context.handle(
          _isCompletedMeta,
          isCompleted.isAcceptableOrUnknown(
              data['is_completed']!, _isCompletedMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  FekraEventData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FekraEventData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      userId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}user_id']),
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      category: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}category'])!,
      subjectName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}subject_name']),
      instructorOrPlace: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}instructor_or_place']),
      startTime: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}start_time'])!,
      endTime: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}end_time'])!,
      isRecurring: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_recurring'])!,
      recurrenceRule: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}recurrence_rule']),
      reminderMinutesBefore: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}reminder_minutes_before'])!,
      reminderType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}reminder_type'])!,
      isCompleted: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_completed'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $EventsTableTable createAlias(String alias) {
    return $EventsTableTable(attachedDatabase, alias);
  }
}

class FekraEventData extends DataClass implements Insertable<FekraEventData> {
  final String id;
  final String? userId;
  final String title;
  final String category;
  final String? subjectName;
  final String? instructorOrPlace;
  final DateTime startTime;
  final DateTime endTime;
  final bool isRecurring;
  final String? recurrenceRule;
  final int reminderMinutesBefore;
  final String reminderType;
  final bool isCompleted;
  final DateTime updatedAt;
  const FekraEventData(
      {required this.id,
      this.userId,
      required this.title,
      required this.category,
      this.subjectName,
      this.instructorOrPlace,
      required this.startTime,
      required this.endTime,
      required this.isRecurring,
      this.recurrenceRule,
      required this.reminderMinutesBefore,
      required this.reminderType,
      required this.isCompleted,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || userId != null) {
      map['user_id'] = Variable<String>(userId);
    }
    map['title'] = Variable<String>(title);
    map['category'] = Variable<String>(category);
    if (!nullToAbsent || subjectName != null) {
      map['subject_name'] = Variable<String>(subjectName);
    }
    if (!nullToAbsent || instructorOrPlace != null) {
      map['instructor_or_place'] = Variable<String>(instructorOrPlace);
    }
    map['start_time'] = Variable<DateTime>(startTime);
    map['end_time'] = Variable<DateTime>(endTime);
    map['is_recurring'] = Variable<bool>(isRecurring);
    if (!nullToAbsent || recurrenceRule != null) {
      map['recurrence_rule'] = Variable<String>(recurrenceRule);
    }
    map['reminder_minutes_before'] = Variable<int>(reminderMinutesBefore);
    map['reminder_type'] = Variable<String>(reminderType);
    map['is_completed'] = Variable<bool>(isCompleted);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  EventsTableCompanion toCompanion(bool nullToAbsent) {
    return EventsTableCompanion(
      id: Value(id),
      userId:
          userId == null && nullToAbsent ? const Value.absent() : Value(userId),
      title: Value(title),
      category: Value(category),
      subjectName: subjectName == null && nullToAbsent
          ? const Value.absent()
          : Value(subjectName),
      instructorOrPlace: instructorOrPlace == null && nullToAbsent
          ? const Value.absent()
          : Value(instructorOrPlace),
      startTime: Value(startTime),
      endTime: Value(endTime),
      isRecurring: Value(isRecurring),
      recurrenceRule: recurrenceRule == null && nullToAbsent
          ? const Value.absent()
          : Value(recurrenceRule),
      reminderMinutesBefore: Value(reminderMinutesBefore),
      reminderType: Value(reminderType),
      isCompleted: Value(isCompleted),
      updatedAt: Value(updatedAt),
    );
  }

  factory FekraEventData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FekraEventData(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String?>(json['userId']),
      title: serializer.fromJson<String>(json['title']),
      category: serializer.fromJson<String>(json['category']),
      subjectName: serializer.fromJson<String?>(json['subjectName']),
      instructorOrPlace:
          serializer.fromJson<String?>(json['instructorOrPlace']),
      startTime: serializer.fromJson<DateTime>(json['startTime']),
      endTime: serializer.fromJson<DateTime>(json['endTime']),
      isRecurring: serializer.fromJson<bool>(json['isRecurring']),
      recurrenceRule: serializer.fromJson<String?>(json['recurrenceRule']),
      reminderMinutesBefore:
          serializer.fromJson<int>(json['reminderMinutesBefore']),
      reminderType: serializer.fromJson<String>(json['reminderType']),
      isCompleted: serializer.fromJson<bool>(json['isCompleted']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'userId': serializer.toJson<String?>(userId),
      'title': serializer.toJson<String>(title),
      'category': serializer.toJson<String>(category),
      'subjectName': serializer.toJson<String?>(subjectName),
      'instructorOrPlace': serializer.toJson<String?>(instructorOrPlace),
      'startTime': serializer.toJson<DateTime>(startTime),
      'endTime': serializer.toJson<DateTime>(endTime),
      'isRecurring': serializer.toJson<bool>(isRecurring),
      'recurrenceRule': serializer.toJson<String?>(recurrenceRule),
      'reminderMinutesBefore': serializer.toJson<int>(reminderMinutesBefore),
      'reminderType': serializer.toJson<String>(reminderType),
      'isCompleted': serializer.toJson<bool>(isCompleted),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  FekraEventData copyWith(
          {String? id,
          Value<String?> userId = const Value.absent(),
          String? title,
          String? category,
          Value<String?> subjectName = const Value.absent(),
          Value<String?> instructorOrPlace = const Value.absent(),
          DateTime? startTime,
          DateTime? endTime,
          bool? isRecurring,
          Value<String?> recurrenceRule = const Value.absent(),
          int? reminderMinutesBefore,
          String? reminderType,
          bool? isCompleted,
          DateTime? updatedAt}) =>
      FekraEventData(
        id: id ?? this.id,
        userId: userId.present ? userId.value : this.userId,
        title: title ?? this.title,
        category: category ?? this.category,
        subjectName: subjectName.present ? subjectName.value : this.subjectName,
        instructorOrPlace: instructorOrPlace.present
            ? instructorOrPlace.value
            : this.instructorOrPlace,
        startTime: startTime ?? this.startTime,
        endTime: endTime ?? this.endTime,
        isRecurring: isRecurring ?? this.isRecurring,
        recurrenceRule:
            recurrenceRule.present ? recurrenceRule.value : this.recurrenceRule,
        reminderMinutesBefore:
            reminderMinutesBefore ?? this.reminderMinutesBefore,
        reminderType: reminderType ?? this.reminderType,
        isCompleted: isCompleted ?? this.isCompleted,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  FekraEventData copyWithCompanion(EventsTableCompanion data) {
    return FekraEventData(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      title: data.title.present ? data.title.value : this.title,
      category: data.category.present ? data.category.value : this.category,
      subjectName:
          data.subjectName.present ? data.subjectName.value : this.subjectName,
      instructorOrPlace: data.instructorOrPlace.present
          ? data.instructorOrPlace.value
          : this.instructorOrPlace,
      startTime: data.startTime.present ? data.startTime.value : this.startTime,
      endTime: data.endTime.present ? data.endTime.value : this.endTime,
      isRecurring:
          data.isRecurring.present ? data.isRecurring.value : this.isRecurring,
      recurrenceRule: data.recurrenceRule.present
          ? data.recurrenceRule.value
          : this.recurrenceRule,
      reminderMinutesBefore: data.reminderMinutesBefore.present
          ? data.reminderMinutesBefore.value
          : this.reminderMinutesBefore,
      reminderType: data.reminderType.present
          ? data.reminderType.value
          : this.reminderType,
      isCompleted:
          data.isCompleted.present ? data.isCompleted.value : this.isCompleted,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FekraEventData(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('title: $title, ')
          ..write('category: $category, ')
          ..write('subjectName: $subjectName, ')
          ..write('instructorOrPlace: $instructorOrPlace, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('isRecurring: $isRecurring, ')
          ..write('recurrenceRule: $recurrenceRule, ')
          ..write('reminderMinutesBefore: $reminderMinutesBefore, ')
          ..write('reminderType: $reminderType, ')
          ..write('isCompleted: $isCompleted, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      userId,
      title,
      category,
      subjectName,
      instructorOrPlace,
      startTime,
      endTime,
      isRecurring,
      recurrenceRule,
      reminderMinutesBefore,
      reminderType,
      isCompleted,
      updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FekraEventData &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.title == this.title &&
          other.category == this.category &&
          other.subjectName == this.subjectName &&
          other.instructorOrPlace == this.instructorOrPlace &&
          other.startTime == this.startTime &&
          other.endTime == this.endTime &&
          other.isRecurring == this.isRecurring &&
          other.recurrenceRule == this.recurrenceRule &&
          other.reminderMinutesBefore == this.reminderMinutesBefore &&
          other.reminderType == this.reminderType &&
          other.isCompleted == this.isCompleted &&
          other.updatedAt == this.updatedAt);
}

class EventsTableCompanion extends UpdateCompanion<FekraEventData> {
  final Value<String> id;
  final Value<String?> userId;
  final Value<String> title;
  final Value<String> category;
  final Value<String?> subjectName;
  final Value<String?> instructorOrPlace;
  final Value<DateTime> startTime;
  final Value<DateTime> endTime;
  final Value<bool> isRecurring;
  final Value<String?> recurrenceRule;
  final Value<int> reminderMinutesBefore;
  final Value<String> reminderType;
  final Value<bool> isCompleted;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const EventsTableCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.title = const Value.absent(),
    this.category = const Value.absent(),
    this.subjectName = const Value.absent(),
    this.instructorOrPlace = const Value.absent(),
    this.startTime = const Value.absent(),
    this.endTime = const Value.absent(),
    this.isRecurring = const Value.absent(),
    this.recurrenceRule = const Value.absent(),
    this.reminderMinutesBefore = const Value.absent(),
    this.reminderType = const Value.absent(),
    this.isCompleted = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EventsTableCompanion.insert({
    required String id,
    this.userId = const Value.absent(),
    required String title,
    required String category,
    this.subjectName = const Value.absent(),
    this.instructorOrPlace = const Value.absent(),
    required DateTime startTime,
    required DateTime endTime,
    this.isRecurring = const Value.absent(),
    this.recurrenceRule = const Value.absent(),
    this.reminderMinutesBefore = const Value.absent(),
    this.reminderType = const Value.absent(),
    this.isCompleted = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        title = Value(title),
        category = Value(category),
        startTime = Value(startTime),
        endTime = Value(endTime);
  static Insertable<FekraEventData> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? title,
    Expression<String>? category,
    Expression<String>? subjectName,
    Expression<String>? instructorOrPlace,
    Expression<DateTime>? startTime,
    Expression<DateTime>? endTime,
    Expression<bool>? isRecurring,
    Expression<String>? recurrenceRule,
    Expression<int>? reminderMinutesBefore,
    Expression<String>? reminderType,
    Expression<bool>? isCompleted,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (title != null) 'title': title,
      if (category != null) 'category': category,
      if (subjectName != null) 'subject_name': subjectName,
      if (instructorOrPlace != null) 'instructor_or_place': instructorOrPlace,
      if (startTime != null) 'start_time': startTime,
      if (endTime != null) 'end_time': endTime,
      if (isRecurring != null) 'is_recurring': isRecurring,
      if (recurrenceRule != null) 'recurrence_rule': recurrenceRule,
      if (reminderMinutesBefore != null)
        'reminder_minutes_before': reminderMinutesBefore,
      if (reminderType != null) 'reminder_type': reminderType,
      if (isCompleted != null) 'is_completed': isCompleted,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EventsTableCompanion copyWith(
      {Value<String>? id,
      Value<String?>? userId,
      Value<String>? title,
      Value<String>? category,
      Value<String?>? subjectName,
      Value<String?>? instructorOrPlace,
      Value<DateTime>? startTime,
      Value<DateTime>? endTime,
      Value<bool>? isRecurring,
      Value<String?>? recurrenceRule,
      Value<int>? reminderMinutesBefore,
      Value<String>? reminderType,
      Value<bool>? isCompleted,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return EventsTableCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      category: category ?? this.category,
      subjectName: subjectName ?? this.subjectName,
      instructorOrPlace: instructorOrPlace ?? this.instructorOrPlace,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      isRecurring: isRecurring ?? this.isRecurring,
      recurrenceRule: recurrenceRule ?? this.recurrenceRule,
      reminderMinutesBefore:
          reminderMinutesBefore ?? this.reminderMinutesBefore,
      reminderType: reminderType ?? this.reminderType,
      isCompleted: isCompleted ?? this.isCompleted,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (subjectName.present) {
      map['subject_name'] = Variable<String>(subjectName.value);
    }
    if (instructorOrPlace.present) {
      map['instructor_or_place'] = Variable<String>(instructorOrPlace.value);
    }
    if (startTime.present) {
      map['start_time'] = Variable<DateTime>(startTime.value);
    }
    if (endTime.present) {
      map['end_time'] = Variable<DateTime>(endTime.value);
    }
    if (isRecurring.present) {
      map['is_recurring'] = Variable<bool>(isRecurring.value);
    }
    if (recurrenceRule.present) {
      map['recurrence_rule'] = Variable<String>(recurrenceRule.value);
    }
    if (reminderMinutesBefore.present) {
      map['reminder_minutes_before'] =
          Variable<int>(reminderMinutesBefore.value);
    }
    if (reminderType.present) {
      map['reminder_type'] = Variable<String>(reminderType.value);
    }
    if (isCompleted.present) {
      map['is_completed'] = Variable<bool>(isCompleted.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EventsTableCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('title: $title, ')
          ..write('category: $category, ')
          ..write('subjectName: $subjectName, ')
          ..write('instructorOrPlace: $instructorOrPlace, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('isRecurring: $isRecurring, ')
          ..write('recurrenceRule: $recurrenceRule, ')
          ..write('reminderMinutesBefore: $reminderMinutesBefore, ')
          ..write('reminderType: $reminderType, ')
          ..write('isCompleted: $isCompleted, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TransactionsTableTable extends TransactionsTable
    with TableInfo<$TransactionsTableTable, FekraTransactionData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TransactionsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
      'user_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
      'type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<double> amount = GeneratedColumn<double>(
      'amount', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _currencyMeta =
      const VerificationMeta('currency');
  @override
  late final GeneratedColumn<String> currency = GeneratedColumn<String>(
      'currency', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('EGP'));
  static const VerificationMeta _categoryMeta =
      const VerificationMeta('category');
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
      'category', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
      'note', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _transactionDateMeta =
      const VerificationMeta('transactionDate');
  @override
  late final GeneratedColumn<DateTime> transactionDate =
      GeneratedColumn<DateTime>('transaction_date', aliasedName, false,
          type: DriftSqlType.dateTime,
          requiredDuringInsert: false,
          defaultValue: currentDateAndTime);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        userId,
        type,
        amount,
        currency,
        category,
        note,
        transactionDate,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'transactions';
  @override
  VerificationContext validateIntegrity(
      Insertable<FekraTransactionData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(_userIdMeta,
          userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta));
    }
    if (data.containsKey('type')) {
      context.handle(
          _typeMeta, type.isAcceptableOrUnknown(data['type']!, _typeMeta));
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('amount')) {
      context.handle(_amountMeta,
          amount.isAcceptableOrUnknown(data['amount']!, _amountMeta));
    } else if (isInserting) {
      context.missing(_amountMeta);
    }
    if (data.containsKey('currency')) {
      context.handle(_currencyMeta,
          currency.isAcceptableOrUnknown(data['currency']!, _currencyMeta));
    }
    if (data.containsKey('category')) {
      context.handle(_categoryMeta,
          category.isAcceptableOrUnknown(data['category']!, _categoryMeta));
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
          _noteMeta, note.isAcceptableOrUnknown(data['note']!, _noteMeta));
    }
    if (data.containsKey('transaction_date')) {
      context.handle(
          _transactionDateMeta,
          transactionDate.isAcceptableOrUnknown(
              data['transaction_date']!, _transactionDateMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  FekraTransactionData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FekraTransactionData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      userId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}user_id']),
      type: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}type'])!,
      amount: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}amount'])!,
      currency: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}currency'])!,
      category: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}category'])!,
      note: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}note']),
      transactionDate: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}transaction_date'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $TransactionsTableTable createAlias(String alias) {
    return $TransactionsTableTable(attachedDatabase, alias);
  }
}

class FekraTransactionData extends DataClass
    implements Insertable<FekraTransactionData> {
  final String id;
  final String? userId;
  final String type;
  final double amount;
  final String currency;
  final String category;
  final String? note;
  final DateTime transactionDate;
  final DateTime updatedAt;
  const FekraTransactionData(
      {required this.id,
      this.userId,
      required this.type,
      required this.amount,
      required this.currency,
      required this.category,
      this.note,
      required this.transactionDate,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || userId != null) {
      map['user_id'] = Variable<String>(userId);
    }
    map['type'] = Variable<String>(type);
    map['amount'] = Variable<double>(amount);
    map['currency'] = Variable<String>(currency);
    map['category'] = Variable<String>(category);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    map['transaction_date'] = Variable<DateTime>(transactionDate);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  TransactionsTableCompanion toCompanion(bool nullToAbsent) {
    return TransactionsTableCompanion(
      id: Value(id),
      userId:
          userId == null && nullToAbsent ? const Value.absent() : Value(userId),
      type: Value(type),
      amount: Value(amount),
      currency: Value(currency),
      category: Value(category),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      transactionDate: Value(transactionDate),
      updatedAt: Value(updatedAt),
    );
  }

  factory FekraTransactionData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FekraTransactionData(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String?>(json['userId']),
      type: serializer.fromJson<String>(json['type']),
      amount: serializer.fromJson<double>(json['amount']),
      currency: serializer.fromJson<String>(json['currency']),
      category: serializer.fromJson<String>(json['category']),
      note: serializer.fromJson<String?>(json['note']),
      transactionDate: serializer.fromJson<DateTime>(json['transactionDate']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'userId': serializer.toJson<String?>(userId),
      'type': serializer.toJson<String>(type),
      'amount': serializer.toJson<double>(amount),
      'currency': serializer.toJson<String>(currency),
      'category': serializer.toJson<String>(category),
      'note': serializer.toJson<String?>(note),
      'transactionDate': serializer.toJson<DateTime>(transactionDate),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  FekraTransactionData copyWith(
          {String? id,
          Value<String?> userId = const Value.absent(),
          String? type,
          double? amount,
          String? currency,
          String? category,
          Value<String?> note = const Value.absent(),
          DateTime? transactionDate,
          DateTime? updatedAt}) =>
      FekraTransactionData(
        id: id ?? this.id,
        userId: userId.present ? userId.value : this.userId,
        type: type ?? this.type,
        amount: amount ?? this.amount,
        currency: currency ?? this.currency,
        category: category ?? this.category,
        note: note.present ? note.value : this.note,
        transactionDate: transactionDate ?? this.transactionDate,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  FekraTransactionData copyWithCompanion(TransactionsTableCompanion data) {
    return FekraTransactionData(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      type: data.type.present ? data.type.value : this.type,
      amount: data.amount.present ? data.amount.value : this.amount,
      currency: data.currency.present ? data.currency.value : this.currency,
      category: data.category.present ? data.category.value : this.category,
      note: data.note.present ? data.note.value : this.note,
      transactionDate: data.transactionDate.present
          ? data.transactionDate.value
          : this.transactionDate,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FekraTransactionData(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('type: $type, ')
          ..write('amount: $amount, ')
          ..write('currency: $currency, ')
          ..write('category: $category, ')
          ..write('note: $note, ')
          ..write('transactionDate: $transactionDate, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, userId, type, amount, currency, category,
      note, transactionDate, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FekraTransactionData &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.type == this.type &&
          other.amount == this.amount &&
          other.currency == this.currency &&
          other.category == this.category &&
          other.note == this.note &&
          other.transactionDate == this.transactionDate &&
          other.updatedAt == this.updatedAt);
}

class TransactionsTableCompanion extends UpdateCompanion<FekraTransactionData> {
  final Value<String> id;
  final Value<String?> userId;
  final Value<String> type;
  final Value<double> amount;
  final Value<String> currency;
  final Value<String> category;
  final Value<String?> note;
  final Value<DateTime> transactionDate;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const TransactionsTableCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.type = const Value.absent(),
    this.amount = const Value.absent(),
    this.currency = const Value.absent(),
    this.category = const Value.absent(),
    this.note = const Value.absent(),
    this.transactionDate = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TransactionsTableCompanion.insert({
    required String id,
    this.userId = const Value.absent(),
    required String type,
    required double amount,
    this.currency = const Value.absent(),
    required String category,
    this.note = const Value.absent(),
    this.transactionDate = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        type = Value(type),
        amount = Value(amount),
        category = Value(category);
  static Insertable<FekraTransactionData> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? type,
    Expression<double>? amount,
    Expression<String>? currency,
    Expression<String>? category,
    Expression<String>? note,
    Expression<DateTime>? transactionDate,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (type != null) 'type': type,
      if (amount != null) 'amount': amount,
      if (currency != null) 'currency': currency,
      if (category != null) 'category': category,
      if (note != null) 'note': note,
      if (transactionDate != null) 'transaction_date': transactionDate,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TransactionsTableCompanion copyWith(
      {Value<String>? id,
      Value<String?>? userId,
      Value<String>? type,
      Value<double>? amount,
      Value<String>? currency,
      Value<String>? category,
      Value<String?>? note,
      Value<DateTime>? transactionDate,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return TransactionsTableCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      category: category ?? this.category,
      note: note ?? this.note,
      transactionDate: transactionDate ?? this.transactionDate,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (amount.present) {
      map['amount'] = Variable<double>(amount.value);
    }
    if (currency.present) {
      map['currency'] = Variable<String>(currency.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (transactionDate.present) {
      map['transaction_date'] = Variable<DateTime>(transactionDate.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TransactionsTableCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('type: $type, ')
          ..write('amount: $amount, ')
          ..write('currency: $currency, ')
          ..write('category: $category, ')
          ..write('note: $note, ')
          ..write('transactionDate: $transactionDate, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PeopleTableTable extends PeopleTable
    with TableInfo<$PeopleTableTable, PersonData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PeopleTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
      'user_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _fullNameMeta =
      const VerificationMeta('fullName');
  @override
  late final GeneratedColumn<String> fullName = GeneratedColumn<String>(
      'full_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _phoneMeta = const VerificationMeta('phone');
  @override
  late final GeneratedColumn<String> phone = GeneratedColumn<String>(
      'phone', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _netBalanceMeta =
      const VerificationMeta('netBalance');
  @override
  late final GeneratedColumn<double> netBalance = GeneratedColumn<double>(
      'net_balance', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0.0));
  @override
  List<GeneratedColumn> get $columns =>
      [id, userId, fullName, phone, netBalance];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'people';
  @override
  VerificationContext validateIntegrity(Insertable<PersonData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(_userIdMeta,
          userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta));
    }
    if (data.containsKey('full_name')) {
      context.handle(_fullNameMeta,
          fullName.isAcceptableOrUnknown(data['full_name']!, _fullNameMeta));
    } else if (isInserting) {
      context.missing(_fullNameMeta);
    }
    if (data.containsKey('phone')) {
      context.handle(
          _phoneMeta, phone.isAcceptableOrUnknown(data['phone']!, _phoneMeta));
    }
    if (data.containsKey('net_balance')) {
      context.handle(
          _netBalanceMeta,
          netBalance.isAcceptableOrUnknown(
              data['net_balance']!, _netBalanceMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PersonData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PersonData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      userId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}user_id']),
      fullName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}full_name'])!,
      phone: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}phone']),
      netBalance: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}net_balance'])!,
    );
  }

  @override
  $PeopleTableTable createAlias(String alias) {
    return $PeopleTableTable(attachedDatabase, alias);
  }
}

class PersonData extends DataClass implements Insertable<PersonData> {
  final String id;
  final String? userId;
  final String fullName;
  final String? phone;
  final double netBalance;
  const PersonData(
      {required this.id,
      this.userId,
      required this.fullName,
      this.phone,
      required this.netBalance});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || userId != null) {
      map['user_id'] = Variable<String>(userId);
    }
    map['full_name'] = Variable<String>(fullName);
    if (!nullToAbsent || phone != null) {
      map['phone'] = Variable<String>(phone);
    }
    map['net_balance'] = Variable<double>(netBalance);
    return map;
  }

  PeopleTableCompanion toCompanion(bool nullToAbsent) {
    return PeopleTableCompanion(
      id: Value(id),
      userId:
          userId == null && nullToAbsent ? const Value.absent() : Value(userId),
      fullName: Value(fullName),
      phone:
          phone == null && nullToAbsent ? const Value.absent() : Value(phone),
      netBalance: Value(netBalance),
    );
  }

  factory PersonData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PersonData(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String?>(json['userId']),
      fullName: serializer.fromJson<String>(json['fullName']),
      phone: serializer.fromJson<String?>(json['phone']),
      netBalance: serializer.fromJson<double>(json['netBalance']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'userId': serializer.toJson<String?>(userId),
      'fullName': serializer.toJson<String>(fullName),
      'phone': serializer.toJson<String?>(phone),
      'netBalance': serializer.toJson<double>(netBalance),
    };
  }

  PersonData copyWith(
          {String? id,
          Value<String?> userId = const Value.absent(),
          String? fullName,
          Value<String?> phone = const Value.absent(),
          double? netBalance}) =>
      PersonData(
        id: id ?? this.id,
        userId: userId.present ? userId.value : this.userId,
        fullName: fullName ?? this.fullName,
        phone: phone.present ? phone.value : this.phone,
        netBalance: netBalance ?? this.netBalance,
      );
  PersonData copyWithCompanion(PeopleTableCompanion data) {
    return PersonData(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      fullName: data.fullName.present ? data.fullName.value : this.fullName,
      phone: data.phone.present ? data.phone.value : this.phone,
      netBalance:
          data.netBalance.present ? data.netBalance.value : this.netBalance,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PersonData(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('fullName: $fullName, ')
          ..write('phone: $phone, ')
          ..write('netBalance: $netBalance')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, userId, fullName, phone, netBalance);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PersonData &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.fullName == this.fullName &&
          other.phone == this.phone &&
          other.netBalance == this.netBalance);
}

class PeopleTableCompanion extends UpdateCompanion<PersonData> {
  final Value<String> id;
  final Value<String?> userId;
  final Value<String> fullName;
  final Value<String?> phone;
  final Value<double> netBalance;
  final Value<int> rowid;
  const PeopleTableCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.fullName = const Value.absent(),
    this.phone = const Value.absent(),
    this.netBalance = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PeopleTableCompanion.insert({
    required String id,
    this.userId = const Value.absent(),
    required String fullName,
    this.phone = const Value.absent(),
    this.netBalance = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        fullName = Value(fullName);
  static Insertable<PersonData> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? fullName,
    Expression<String>? phone,
    Expression<double>? netBalance,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (fullName != null) 'full_name': fullName,
      if (phone != null) 'phone': phone,
      if (netBalance != null) 'net_balance': netBalance,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PeopleTableCompanion copyWith(
      {Value<String>? id,
      Value<String?>? userId,
      Value<String>? fullName,
      Value<String?>? phone,
      Value<double>? netBalance,
      Value<int>? rowid}) {
    return PeopleTableCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      netBalance: netBalance ?? this.netBalance,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (fullName.present) {
      map['full_name'] = Variable<String>(fullName.value);
    }
    if (phone.present) {
      map['phone'] = Variable<String>(phone.value);
    }
    if (netBalance.present) {
      map['net_balance'] = Variable<double>(netBalance.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PeopleTableCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('fullName: $fullName, ')
          ..write('phone: $phone, ')
          ..write('netBalance: $netBalance, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DebtRecordsTableTable extends DebtRecordsTable
    with TableInfo<$DebtRecordsTableTable, DebtRecordData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DebtRecordsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
      'user_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _personIdMeta =
      const VerificationMeta('personId');
  @override
  late final GeneratedColumn<String> personId = GeneratedColumn<String>(
      'person_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES people (id)'));
  static const VerificationMeta _directionMeta =
      const VerificationMeta('direction');
  @override
  late final GeneratedColumn<String> direction = GeneratedColumn<String>(
      'direction', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<double> amount = GeneratedColumn<double>(
      'amount', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _dueDateMeta =
      const VerificationMeta('dueDate');
  @override
  late final GeneratedColumn<DateTime> dueDate = GeneratedColumn<DateTime>(
      'due_date', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
      'note', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns =>
      [id, userId, personId, direction, amount, dueDate, note, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'debt_records';
  @override
  VerificationContext validateIntegrity(Insertable<DebtRecordData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(_userIdMeta,
          userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta));
    }
    if (data.containsKey('person_id')) {
      context.handle(_personIdMeta,
          personId.isAcceptableOrUnknown(data['person_id']!, _personIdMeta));
    } else if (isInserting) {
      context.missing(_personIdMeta);
    }
    if (data.containsKey('direction')) {
      context.handle(_directionMeta,
          direction.isAcceptableOrUnknown(data['direction']!, _directionMeta));
    } else if (isInserting) {
      context.missing(_directionMeta);
    }
    if (data.containsKey('amount')) {
      context.handle(_amountMeta,
          amount.isAcceptableOrUnknown(data['amount']!, _amountMeta));
    } else if (isInserting) {
      context.missing(_amountMeta);
    }
    if (data.containsKey('due_date')) {
      context.handle(_dueDateMeta,
          dueDate.isAcceptableOrUnknown(data['due_date']!, _dueDateMeta));
    }
    if (data.containsKey('note')) {
      context.handle(
          _noteMeta, note.isAcceptableOrUnknown(data['note']!, _noteMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DebtRecordData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DebtRecordData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      userId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}user_id']),
      personId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}person_id'])!,
      direction: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}direction'])!,
      amount: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}amount'])!,
      dueDate: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}due_date']),
      note: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}note']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $DebtRecordsTableTable createAlias(String alias) {
    return $DebtRecordsTableTable(attachedDatabase, alias);
  }
}

class DebtRecordData extends DataClass implements Insertable<DebtRecordData> {
  final String id;
  final String? userId;
  final String personId;
  final String direction;
  final double amount;
  final DateTime? dueDate;
  final String? note;
  final DateTime createdAt;
  const DebtRecordData(
      {required this.id,
      this.userId,
      required this.personId,
      required this.direction,
      required this.amount,
      this.dueDate,
      this.note,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || userId != null) {
      map['user_id'] = Variable<String>(userId);
    }
    map['person_id'] = Variable<String>(personId);
    map['direction'] = Variable<String>(direction);
    map['amount'] = Variable<double>(amount);
    if (!nullToAbsent || dueDate != null) {
      map['due_date'] = Variable<DateTime>(dueDate);
    }
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  DebtRecordsTableCompanion toCompanion(bool nullToAbsent) {
    return DebtRecordsTableCompanion(
      id: Value(id),
      userId:
          userId == null && nullToAbsent ? const Value.absent() : Value(userId),
      personId: Value(personId),
      direction: Value(direction),
      amount: Value(amount),
      dueDate: dueDate == null && nullToAbsent
          ? const Value.absent()
          : Value(dueDate),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      createdAt: Value(createdAt),
    );
  }

  factory DebtRecordData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DebtRecordData(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String?>(json['userId']),
      personId: serializer.fromJson<String>(json['personId']),
      direction: serializer.fromJson<String>(json['direction']),
      amount: serializer.fromJson<double>(json['amount']),
      dueDate: serializer.fromJson<DateTime?>(json['dueDate']),
      note: serializer.fromJson<String?>(json['note']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'userId': serializer.toJson<String?>(userId),
      'personId': serializer.toJson<String>(personId),
      'direction': serializer.toJson<String>(direction),
      'amount': serializer.toJson<double>(amount),
      'dueDate': serializer.toJson<DateTime?>(dueDate),
      'note': serializer.toJson<String?>(note),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  DebtRecordData copyWith(
          {String? id,
          Value<String?> userId = const Value.absent(),
          String? personId,
          String? direction,
          double? amount,
          Value<DateTime?> dueDate = const Value.absent(),
          Value<String?> note = const Value.absent(),
          DateTime? createdAt}) =>
      DebtRecordData(
        id: id ?? this.id,
        userId: userId.present ? userId.value : this.userId,
        personId: personId ?? this.personId,
        direction: direction ?? this.direction,
        amount: amount ?? this.amount,
        dueDate: dueDate.present ? dueDate.value : this.dueDate,
        note: note.present ? note.value : this.note,
        createdAt: createdAt ?? this.createdAt,
      );
  DebtRecordData copyWithCompanion(DebtRecordsTableCompanion data) {
    return DebtRecordData(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      personId: data.personId.present ? data.personId.value : this.personId,
      direction: data.direction.present ? data.direction.value : this.direction,
      amount: data.amount.present ? data.amount.value : this.amount,
      dueDate: data.dueDate.present ? data.dueDate.value : this.dueDate,
      note: data.note.present ? data.note.value : this.note,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DebtRecordData(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('personId: $personId, ')
          ..write('direction: $direction, ')
          ..write('amount: $amount, ')
          ..write('dueDate: $dueDate, ')
          ..write('note: $note, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id, userId, personId, direction, amount, dueDate, note, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DebtRecordData &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.personId == this.personId &&
          other.direction == this.direction &&
          other.amount == this.amount &&
          other.dueDate == this.dueDate &&
          other.note == this.note &&
          other.createdAt == this.createdAt);
}

class DebtRecordsTableCompanion extends UpdateCompanion<DebtRecordData> {
  final Value<String> id;
  final Value<String?> userId;
  final Value<String> personId;
  final Value<String> direction;
  final Value<double> amount;
  final Value<DateTime?> dueDate;
  final Value<String?> note;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const DebtRecordsTableCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.personId = const Value.absent(),
    this.direction = const Value.absent(),
    this.amount = const Value.absent(),
    this.dueDate = const Value.absent(),
    this.note = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DebtRecordsTableCompanion.insert({
    required String id,
    this.userId = const Value.absent(),
    required String personId,
    required String direction,
    required double amount,
    this.dueDate = const Value.absent(),
    this.note = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        personId = Value(personId),
        direction = Value(direction),
        amount = Value(amount);
  static Insertable<DebtRecordData> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? personId,
    Expression<String>? direction,
    Expression<double>? amount,
    Expression<DateTime>? dueDate,
    Expression<String>? note,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (personId != null) 'person_id': personId,
      if (direction != null) 'direction': direction,
      if (amount != null) 'amount': amount,
      if (dueDate != null) 'due_date': dueDate,
      if (note != null) 'note': note,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DebtRecordsTableCompanion copyWith(
      {Value<String>? id,
      Value<String?>? userId,
      Value<String>? personId,
      Value<String>? direction,
      Value<double>? amount,
      Value<DateTime?>? dueDate,
      Value<String?>? note,
      Value<DateTime>? createdAt,
      Value<int>? rowid}) {
    return DebtRecordsTableCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      personId: personId ?? this.personId,
      direction: direction ?? this.direction,
      amount: amount ?? this.amount,
      dueDate: dueDate ?? this.dueDate,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (personId.present) {
      map['person_id'] = Variable<String>(personId.value);
    }
    if (direction.present) {
      map['direction'] = Variable<String>(direction.value);
    }
    if (amount.present) {
      map['amount'] = Variable<double>(amount.value);
    }
    if (dueDate.present) {
      map['due_date'] = Variable<DateTime>(dueDate.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DebtRecordsTableCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('personId: $personId, ')
          ..write('direction: $direction, ')
          ..write('amount: $amount, ')
          ..write('dueDate: $dueDate, ')
          ..write('note: $note, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $VoiceLogsTableTable extends VoiceLogsTable
    with TableInfo<$VoiceLogsTableTable, VoiceLogData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $VoiceLogsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
      'user_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _rawInputMeta =
      const VerificationMeta('rawInput');
  @override
  late final GeneratedColumn<String> rawInput = GeneratedColumn<String>(
      'raw_input', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _parsedJsonMeta =
      const VerificationMeta('parsedJson');
  @override
  late final GeneratedColumn<String> parsedJson = GeneratedColumn<String>(
      'parsed_json', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('success'));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns =>
      [id, userId, rawInput, parsedJson, status, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'voice_logs';
  @override
  VerificationContext validateIntegrity(Insertable<VoiceLogData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(_userIdMeta,
          userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta));
    }
    if (data.containsKey('raw_input')) {
      context.handle(_rawInputMeta,
          rawInput.isAcceptableOrUnknown(data['raw_input']!, _rawInputMeta));
    } else if (isInserting) {
      context.missing(_rawInputMeta);
    }
    if (data.containsKey('parsed_json')) {
      context.handle(
          _parsedJsonMeta,
          parsedJson.isAcceptableOrUnknown(
              data['parsed_json']!, _parsedJsonMeta));
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  VoiceLogData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return VoiceLogData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      userId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}user_id']),
      rawInput: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}raw_input'])!,
      parsedJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}parsed_json']),
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $VoiceLogsTableTable createAlias(String alias) {
    return $VoiceLogsTableTable(attachedDatabase, alias);
  }
}

class VoiceLogData extends DataClass implements Insertable<VoiceLogData> {
  final String id;
  final String? userId;
  final String rawInput;
  final String? parsedJson;
  final String status;
  final DateTime createdAt;
  const VoiceLogData(
      {required this.id,
      this.userId,
      required this.rawInput,
      this.parsedJson,
      required this.status,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || userId != null) {
      map['user_id'] = Variable<String>(userId);
    }
    map['raw_input'] = Variable<String>(rawInput);
    if (!nullToAbsent || parsedJson != null) {
      map['parsed_json'] = Variable<String>(parsedJson);
    }
    map['status'] = Variable<String>(status);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  VoiceLogsTableCompanion toCompanion(bool nullToAbsent) {
    return VoiceLogsTableCompanion(
      id: Value(id),
      userId:
          userId == null && nullToAbsent ? const Value.absent() : Value(userId),
      rawInput: Value(rawInput),
      parsedJson: parsedJson == null && nullToAbsent
          ? const Value.absent()
          : Value(parsedJson),
      status: Value(status),
      createdAt: Value(createdAt),
    );
  }

  factory VoiceLogData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return VoiceLogData(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String?>(json['userId']),
      rawInput: serializer.fromJson<String>(json['rawInput']),
      parsedJson: serializer.fromJson<String?>(json['parsedJson']),
      status: serializer.fromJson<String>(json['status']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'userId': serializer.toJson<String?>(userId),
      'rawInput': serializer.toJson<String>(rawInput),
      'parsedJson': serializer.toJson<String?>(parsedJson),
      'status': serializer.toJson<String>(status),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  VoiceLogData copyWith(
          {String? id,
          Value<String?> userId = const Value.absent(),
          String? rawInput,
          Value<String?> parsedJson = const Value.absent(),
          String? status,
          DateTime? createdAt}) =>
      VoiceLogData(
        id: id ?? this.id,
        userId: userId.present ? userId.value : this.userId,
        rawInput: rawInput ?? this.rawInput,
        parsedJson: parsedJson.present ? parsedJson.value : this.parsedJson,
        status: status ?? this.status,
        createdAt: createdAt ?? this.createdAt,
      );
  VoiceLogData copyWithCompanion(VoiceLogsTableCompanion data) {
    return VoiceLogData(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      rawInput: data.rawInput.present ? data.rawInput.value : this.rawInput,
      parsedJson:
          data.parsedJson.present ? data.parsedJson.value : this.parsedJson,
      status: data.status.present ? data.status.value : this.status,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('VoiceLogData(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('rawInput: $rawInput, ')
          ..write('parsedJson: $parsedJson, ')
          ..write('status: $status, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, userId, rawInput, parsedJson, status, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is VoiceLogData &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.rawInput == this.rawInput &&
          other.parsedJson == this.parsedJson &&
          other.status == this.status &&
          other.createdAt == this.createdAt);
}

class VoiceLogsTableCompanion extends UpdateCompanion<VoiceLogData> {
  final Value<String> id;
  final Value<String?> userId;
  final Value<String> rawInput;
  final Value<String?> parsedJson;
  final Value<String> status;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const VoiceLogsTableCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.rawInput = const Value.absent(),
    this.parsedJson = const Value.absent(),
    this.status = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  VoiceLogsTableCompanion.insert({
    required String id,
    this.userId = const Value.absent(),
    required String rawInput,
    this.parsedJson = const Value.absent(),
    this.status = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        rawInput = Value(rawInput);
  static Insertable<VoiceLogData> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? rawInput,
    Expression<String>? parsedJson,
    Expression<String>? status,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (rawInput != null) 'raw_input': rawInput,
      if (parsedJson != null) 'parsed_json': parsedJson,
      if (status != null) 'status': status,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  VoiceLogsTableCompanion copyWith(
      {Value<String>? id,
      Value<String?>? userId,
      Value<String>? rawInput,
      Value<String?>? parsedJson,
      Value<String>? status,
      Value<DateTime>? createdAt,
      Value<int>? rowid}) {
    return VoiceLogsTableCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      rawInput: rawInput ?? this.rawInput,
      parsedJson: parsedJson ?? this.parsedJson,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (rawInput.present) {
      map['raw_input'] = Variable<String>(rawInput.value);
    }
    if (parsedJson.present) {
      map['parsed_json'] = Variable<String>(parsedJson.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('VoiceLogsTableCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('rawInput: $rawInput, ')
          ..write('parsedJson: $parsedJson, ')
          ..write('status: $status, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SkillRoadmapsTableTable extends SkillRoadmapsTable
    with TableInfo<$SkillRoadmapsTableTable, SkillRoadmapData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SkillRoadmapsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
      'user_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _skillTitleMeta =
      const VerificationMeta('skillTitle');
  @override
  late final GeneratedColumn<String> skillTitle = GeneratedColumn<String>(
      'skill_title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _currentLevelMeta =
      const VerificationMeta('currentLevel');
  @override
  late final GeneratedColumn<String> currentLevel = GeneratedColumn<String>(
      'current_level', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('beginner'));
  static const VerificationMeta _dailyMinutesMeta =
      const VerificationMeta('dailyMinutes');
  @override
  late final GeneratedColumn<int> dailyMinutes = GeneratedColumn<int>(
      'daily_minutes', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(60));
  static const VerificationMeta _targetWeeksMeta =
      const VerificationMeta('targetWeeks');
  @override
  late final GeneratedColumn<int> targetWeeks = GeneratedColumn<int>(
      'target_weeks', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(4));
  static const VerificationMeta _preferredAnchorMeta =
      const VerificationMeta('preferredAnchor');
  @override
  late final GeneratedColumn<String> preferredAnchor = GeneratedColumn<String>(
      'preferred_anchor', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('evening'));
  static const VerificationMeta _progressPercentMeta =
      const VerificationMeta('progressPercent');
  @override
  late final GeneratedColumn<double> progressPercent = GeneratedColumn<double>(
      'progress_percent', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0.0));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        userId,
        skillTitle,
        currentLevel,
        dailyMinutes,
        targetWeeks,
        preferredAnchor,
        progressPercent,
        createdAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'skill_roadmaps';
  @override
  VerificationContext validateIntegrity(Insertable<SkillRoadmapData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(_userIdMeta,
          userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta));
    }
    if (data.containsKey('skill_title')) {
      context.handle(
          _skillTitleMeta,
          skillTitle.isAcceptableOrUnknown(
              data['skill_title']!, _skillTitleMeta));
    } else if (isInserting) {
      context.missing(_skillTitleMeta);
    }
    if (data.containsKey('current_level')) {
      context.handle(
          _currentLevelMeta,
          currentLevel.isAcceptableOrUnknown(
              data['current_level']!, _currentLevelMeta));
    }
    if (data.containsKey('daily_minutes')) {
      context.handle(
          _dailyMinutesMeta,
          dailyMinutes.isAcceptableOrUnknown(
              data['daily_minutes']!, _dailyMinutesMeta));
    }
    if (data.containsKey('target_weeks')) {
      context.handle(
          _targetWeeksMeta,
          targetWeeks.isAcceptableOrUnknown(
              data['target_weeks']!, _targetWeeksMeta));
    }
    if (data.containsKey('preferred_anchor')) {
      context.handle(
          _preferredAnchorMeta,
          preferredAnchor.isAcceptableOrUnknown(
              data['preferred_anchor']!, _preferredAnchorMeta));
    }
    if (data.containsKey('progress_percent')) {
      context.handle(
          _progressPercentMeta,
          progressPercent.isAcceptableOrUnknown(
              data['progress_percent']!, _progressPercentMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SkillRoadmapData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SkillRoadmapData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      userId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}user_id']),
      skillTitle: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}skill_title'])!,
      currentLevel: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}current_level'])!,
      dailyMinutes: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}daily_minutes'])!,
      targetWeeks: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}target_weeks'])!,
      preferredAnchor: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}preferred_anchor'])!,
      progressPercent: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}progress_percent'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $SkillRoadmapsTableTable createAlias(String alias) {
    return $SkillRoadmapsTableTable(attachedDatabase, alias);
  }
}

class SkillRoadmapData extends DataClass
    implements Insertable<SkillRoadmapData> {
  final String id;
  final String? userId;
  final String skillTitle;
  final String currentLevel;
  final int dailyMinutes;
  final int targetWeeks;
  final String preferredAnchor;
  final double progressPercent;
  final DateTime createdAt;
  const SkillRoadmapData(
      {required this.id,
      this.userId,
      required this.skillTitle,
      required this.currentLevel,
      required this.dailyMinutes,
      required this.targetWeeks,
      required this.preferredAnchor,
      required this.progressPercent,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || userId != null) {
      map['user_id'] = Variable<String>(userId);
    }
    map['skill_title'] = Variable<String>(skillTitle);
    map['current_level'] = Variable<String>(currentLevel);
    map['daily_minutes'] = Variable<int>(dailyMinutes);
    map['target_weeks'] = Variable<int>(targetWeeks);
    map['preferred_anchor'] = Variable<String>(preferredAnchor);
    map['progress_percent'] = Variable<double>(progressPercent);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  SkillRoadmapsTableCompanion toCompanion(bool nullToAbsent) {
    return SkillRoadmapsTableCompanion(
      id: Value(id),
      userId:
          userId == null && nullToAbsent ? const Value.absent() : Value(userId),
      skillTitle: Value(skillTitle),
      currentLevel: Value(currentLevel),
      dailyMinutes: Value(dailyMinutes),
      targetWeeks: Value(targetWeeks),
      preferredAnchor: Value(preferredAnchor),
      progressPercent: Value(progressPercent),
      createdAt: Value(createdAt),
    );
  }

  factory SkillRoadmapData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SkillRoadmapData(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String?>(json['userId']),
      skillTitle: serializer.fromJson<String>(json['skillTitle']),
      currentLevel: serializer.fromJson<String>(json['currentLevel']),
      dailyMinutes: serializer.fromJson<int>(json['dailyMinutes']),
      targetWeeks: serializer.fromJson<int>(json['targetWeeks']),
      preferredAnchor: serializer.fromJson<String>(json['preferredAnchor']),
      progressPercent: serializer.fromJson<double>(json['progressPercent']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'userId': serializer.toJson<String?>(userId),
      'skillTitle': serializer.toJson<String>(skillTitle),
      'currentLevel': serializer.toJson<String>(currentLevel),
      'dailyMinutes': serializer.toJson<int>(dailyMinutes),
      'targetWeeks': serializer.toJson<int>(targetWeeks),
      'preferredAnchor': serializer.toJson<String>(preferredAnchor),
      'progressPercent': serializer.toJson<double>(progressPercent),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  SkillRoadmapData copyWith(
          {String? id,
          Value<String?> userId = const Value.absent(),
          String? skillTitle,
          String? currentLevel,
          int? dailyMinutes,
          int? targetWeeks,
          String? preferredAnchor,
          double? progressPercent,
          DateTime? createdAt}) =>
      SkillRoadmapData(
        id: id ?? this.id,
        userId: userId.present ? userId.value : this.userId,
        skillTitle: skillTitle ?? this.skillTitle,
        currentLevel: currentLevel ?? this.currentLevel,
        dailyMinutes: dailyMinutes ?? this.dailyMinutes,
        targetWeeks: targetWeeks ?? this.targetWeeks,
        preferredAnchor: preferredAnchor ?? this.preferredAnchor,
        progressPercent: progressPercent ?? this.progressPercent,
        createdAt: createdAt ?? this.createdAt,
      );
  SkillRoadmapData copyWithCompanion(SkillRoadmapsTableCompanion data) {
    return SkillRoadmapData(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      skillTitle:
          data.skillTitle.present ? data.skillTitle.value : this.skillTitle,
      currentLevel: data.currentLevel.present
          ? data.currentLevel.value
          : this.currentLevel,
      dailyMinutes: data.dailyMinutes.present
          ? data.dailyMinutes.value
          : this.dailyMinutes,
      targetWeeks:
          data.targetWeeks.present ? data.targetWeeks.value : this.targetWeeks,
      preferredAnchor: data.preferredAnchor.present
          ? data.preferredAnchor.value
          : this.preferredAnchor,
      progressPercent: data.progressPercent.present
          ? data.progressPercent.value
          : this.progressPercent,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SkillRoadmapData(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('skillTitle: $skillTitle, ')
          ..write('currentLevel: $currentLevel, ')
          ..write('dailyMinutes: $dailyMinutes, ')
          ..write('targetWeeks: $targetWeeks, ')
          ..write('preferredAnchor: $preferredAnchor, ')
          ..write('progressPercent: $progressPercent, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, userId, skillTitle, currentLevel,
      dailyMinutes, targetWeeks, preferredAnchor, progressPercent, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SkillRoadmapData &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.skillTitle == this.skillTitle &&
          other.currentLevel == this.currentLevel &&
          other.dailyMinutes == this.dailyMinutes &&
          other.targetWeeks == this.targetWeeks &&
          other.preferredAnchor == this.preferredAnchor &&
          other.progressPercent == this.progressPercent &&
          other.createdAt == this.createdAt);
}

class SkillRoadmapsTableCompanion extends UpdateCompanion<SkillRoadmapData> {
  final Value<String> id;
  final Value<String?> userId;
  final Value<String> skillTitle;
  final Value<String> currentLevel;
  final Value<int> dailyMinutes;
  final Value<int> targetWeeks;
  final Value<String> preferredAnchor;
  final Value<double> progressPercent;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const SkillRoadmapsTableCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.skillTitle = const Value.absent(),
    this.currentLevel = const Value.absent(),
    this.dailyMinutes = const Value.absent(),
    this.targetWeeks = const Value.absent(),
    this.preferredAnchor = const Value.absent(),
    this.progressPercent = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SkillRoadmapsTableCompanion.insert({
    required String id,
    this.userId = const Value.absent(),
    required String skillTitle,
    this.currentLevel = const Value.absent(),
    this.dailyMinutes = const Value.absent(),
    this.targetWeeks = const Value.absent(),
    this.preferredAnchor = const Value.absent(),
    this.progressPercent = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        skillTitle = Value(skillTitle);
  static Insertable<SkillRoadmapData> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? skillTitle,
    Expression<String>? currentLevel,
    Expression<int>? dailyMinutes,
    Expression<int>? targetWeeks,
    Expression<String>? preferredAnchor,
    Expression<double>? progressPercent,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (skillTitle != null) 'skill_title': skillTitle,
      if (currentLevel != null) 'current_level': currentLevel,
      if (dailyMinutes != null) 'daily_minutes': dailyMinutes,
      if (targetWeeks != null) 'target_weeks': targetWeeks,
      if (preferredAnchor != null) 'preferred_anchor': preferredAnchor,
      if (progressPercent != null) 'progress_percent': progressPercent,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SkillRoadmapsTableCompanion copyWith(
      {Value<String>? id,
      Value<String?>? userId,
      Value<String>? skillTitle,
      Value<String>? currentLevel,
      Value<int>? dailyMinutes,
      Value<int>? targetWeeks,
      Value<String>? preferredAnchor,
      Value<double>? progressPercent,
      Value<DateTime>? createdAt,
      Value<int>? rowid}) {
    return SkillRoadmapsTableCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      skillTitle: skillTitle ?? this.skillTitle,
      currentLevel: currentLevel ?? this.currentLevel,
      dailyMinutes: dailyMinutes ?? this.dailyMinutes,
      targetWeeks: targetWeeks ?? this.targetWeeks,
      preferredAnchor: preferredAnchor ?? this.preferredAnchor,
      progressPercent: progressPercent ?? this.progressPercent,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (skillTitle.present) {
      map['skill_title'] = Variable<String>(skillTitle.value);
    }
    if (currentLevel.present) {
      map['current_level'] = Variable<String>(currentLevel.value);
    }
    if (dailyMinutes.present) {
      map['daily_minutes'] = Variable<int>(dailyMinutes.value);
    }
    if (targetWeeks.present) {
      map['target_weeks'] = Variable<int>(targetWeeks.value);
    }
    if (preferredAnchor.present) {
      map['preferred_anchor'] = Variable<String>(preferredAnchor.value);
    }
    if (progressPercent.present) {
      map['progress_percent'] = Variable<double>(progressPercent.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SkillRoadmapsTableCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('skillTitle: $skillTitle, ')
          ..write('currentLevel: $currentLevel, ')
          ..write('dailyMinutes: $dailyMinutes, ')
          ..write('targetWeeks: $targetWeeks, ')
          ..write('preferredAnchor: $preferredAnchor, ')
          ..write('progressPercent: $progressPercent, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SkillStepsTableTable extends SkillStepsTable
    with TableInfo<$SkillStepsTableTable, SkillStepData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SkillStepsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _roadmapIdMeta =
      const VerificationMeta('roadmapId');
  @override
  late final GeneratedColumn<String> roadmapId = GeneratedColumn<String>(
      'roadmap_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES skill_roadmaps (id)'));
  static const VerificationMeta _weekNumberMeta =
      const VerificationMeta('weekNumber');
  @override
  late final GeneratedColumn<int> weekNumber = GeneratedColumn<int>(
      'week_number', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _stepOrderMeta =
      const VerificationMeta('stepOrder');
  @override
  late final GeneratedColumn<int> stepOrder = GeneratedColumn<int>(
      'step_order', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _descriptionMeta =
      const VerificationMeta('description');
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
      'description', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _resourcePlatformMeta =
      const VerificationMeta('resourcePlatform');
  @override
  late final GeneratedColumn<String> resourcePlatform = GeneratedColumn<String>(
      'resource_platform', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('YouTube'));
  static const VerificationMeta _resourceSearchQueryMeta =
      const VerificationMeta('resourceSearchQuery');
  @override
  late final GeneratedColumn<String> resourceSearchQuery =
      GeneratedColumn<String>('resource_search_query', aliasedName, false,
          type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _customUrlMeta =
      const VerificationMeta('customUrl');
  @override
  late final GeneratedColumn<String> customUrl = GeneratedColumn<String>(
      'custom_url', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _isCompletedMeta =
      const VerificationMeta('isCompleted');
  @override
  late final GeneratedColumn<bool> isCompleted = GeneratedColumn<bool>(
      'is_completed', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("is_completed" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _scheduledEventIdMeta =
      const VerificationMeta('scheduledEventId');
  @override
  late final GeneratedColumn<String> scheduledEventId = GeneratedColumn<String>(
      'scheduled_event_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        roadmapId,
        weekNumber,
        stepOrder,
        title,
        description,
        resourcePlatform,
        resourceSearchQuery,
        customUrl,
        isCompleted,
        scheduledEventId
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'skill_steps';
  @override
  VerificationContext validateIntegrity(Insertable<SkillStepData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('roadmap_id')) {
      context.handle(_roadmapIdMeta,
          roadmapId.isAcceptableOrUnknown(data['roadmap_id']!, _roadmapIdMeta));
    } else if (isInserting) {
      context.missing(_roadmapIdMeta);
    }
    if (data.containsKey('week_number')) {
      context.handle(
          _weekNumberMeta,
          weekNumber.isAcceptableOrUnknown(
              data['week_number']!, _weekNumberMeta));
    } else if (isInserting) {
      context.missing(_weekNumberMeta);
    }
    if (data.containsKey('step_order')) {
      context.handle(_stepOrderMeta,
          stepOrder.isAcceptableOrUnknown(data['step_order']!, _stepOrderMeta));
    } else if (isInserting) {
      context.missing(_stepOrderMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
          _descriptionMeta,
          description.isAcceptableOrUnknown(
              data['description']!, _descriptionMeta));
    } else if (isInserting) {
      context.missing(_descriptionMeta);
    }
    if (data.containsKey('resource_platform')) {
      context.handle(
          _resourcePlatformMeta,
          resourcePlatform.isAcceptableOrUnknown(
              data['resource_platform']!, _resourcePlatformMeta));
    }
    if (data.containsKey('resource_search_query')) {
      context.handle(
          _resourceSearchQueryMeta,
          resourceSearchQuery.isAcceptableOrUnknown(
              data['resource_search_query']!, _resourceSearchQueryMeta));
    } else if (isInserting) {
      context.missing(_resourceSearchQueryMeta);
    }
    if (data.containsKey('custom_url')) {
      context.handle(_customUrlMeta,
          customUrl.isAcceptableOrUnknown(data['custom_url']!, _customUrlMeta));
    }
    if (data.containsKey('is_completed')) {
      context.handle(
          _isCompletedMeta,
          isCompleted.isAcceptableOrUnknown(
              data['is_completed']!, _isCompletedMeta));
    }
    if (data.containsKey('scheduled_event_id')) {
      context.handle(
          _scheduledEventIdMeta,
          scheduledEventId.isAcceptableOrUnknown(
              data['scheduled_event_id']!, _scheduledEventIdMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SkillStepData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SkillStepData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      roadmapId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}roadmap_id'])!,
      weekNumber: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}week_number'])!,
      stepOrder: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}step_order'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      description: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}description'])!,
      resourcePlatform: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}resource_platform'])!,
      resourceSearchQuery: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}resource_search_query'])!,
      customUrl: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}custom_url']),
      isCompleted: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_completed'])!,
      scheduledEventId: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}scheduled_event_id']),
    );
  }

  @override
  $SkillStepsTableTable createAlias(String alias) {
    return $SkillStepsTableTable(attachedDatabase, alias);
  }
}

class SkillStepData extends DataClass implements Insertable<SkillStepData> {
  final String id;
  final String roadmapId;
  final int weekNumber;
  final int stepOrder;
  final String title;
  final String description;
  final String resourcePlatform;
  final String resourceSearchQuery;
  final String? customUrl;
  final bool isCompleted;
  final String? scheduledEventId;
  const SkillStepData(
      {required this.id,
      required this.roadmapId,
      required this.weekNumber,
      required this.stepOrder,
      required this.title,
      required this.description,
      required this.resourcePlatform,
      required this.resourceSearchQuery,
      this.customUrl,
      required this.isCompleted,
      this.scheduledEventId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['roadmap_id'] = Variable<String>(roadmapId);
    map['week_number'] = Variable<int>(weekNumber);
    map['step_order'] = Variable<int>(stepOrder);
    map['title'] = Variable<String>(title);
    map['description'] = Variable<String>(description);
    map['resource_platform'] = Variable<String>(resourcePlatform);
    map['resource_search_query'] = Variable<String>(resourceSearchQuery);
    if (!nullToAbsent || customUrl != null) {
      map['custom_url'] = Variable<String>(customUrl);
    }
    map['is_completed'] = Variable<bool>(isCompleted);
    if (!nullToAbsent || scheduledEventId != null) {
      map['scheduled_event_id'] = Variable<String>(scheduledEventId);
    }
    return map;
  }

  SkillStepsTableCompanion toCompanion(bool nullToAbsent) {
    return SkillStepsTableCompanion(
      id: Value(id),
      roadmapId: Value(roadmapId),
      weekNumber: Value(weekNumber),
      stepOrder: Value(stepOrder),
      title: Value(title),
      description: Value(description),
      resourcePlatform: Value(resourcePlatform),
      resourceSearchQuery: Value(resourceSearchQuery),
      customUrl: customUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(customUrl),
      isCompleted: Value(isCompleted),
      scheduledEventId: scheduledEventId == null && nullToAbsent
          ? const Value.absent()
          : Value(scheduledEventId),
    );
  }

  factory SkillStepData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SkillStepData(
      id: serializer.fromJson<String>(json['id']),
      roadmapId: serializer.fromJson<String>(json['roadmapId']),
      weekNumber: serializer.fromJson<int>(json['weekNumber']),
      stepOrder: serializer.fromJson<int>(json['stepOrder']),
      title: serializer.fromJson<String>(json['title']),
      description: serializer.fromJson<String>(json['description']),
      resourcePlatform: serializer.fromJson<String>(json['resourcePlatform']),
      resourceSearchQuery:
          serializer.fromJson<String>(json['resourceSearchQuery']),
      customUrl: serializer.fromJson<String?>(json['customUrl']),
      isCompleted: serializer.fromJson<bool>(json['isCompleted']),
      scheduledEventId: serializer.fromJson<String?>(json['scheduledEventId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'roadmapId': serializer.toJson<String>(roadmapId),
      'weekNumber': serializer.toJson<int>(weekNumber),
      'stepOrder': serializer.toJson<int>(stepOrder),
      'title': serializer.toJson<String>(title),
      'description': serializer.toJson<String>(description),
      'resourcePlatform': serializer.toJson<String>(resourcePlatform),
      'resourceSearchQuery': serializer.toJson<String>(resourceSearchQuery),
      'customUrl': serializer.toJson<String?>(customUrl),
      'isCompleted': serializer.toJson<bool>(isCompleted),
      'scheduledEventId': serializer.toJson<String?>(scheduledEventId),
    };
  }

  SkillStepData copyWith(
          {String? id,
          String? roadmapId,
          int? weekNumber,
          int? stepOrder,
          String? title,
          String? description,
          String? resourcePlatform,
          String? resourceSearchQuery,
          Value<String?> customUrl = const Value.absent(),
          bool? isCompleted,
          Value<String?> scheduledEventId = const Value.absent()}) =>
      SkillStepData(
        id: id ?? this.id,
        roadmapId: roadmapId ?? this.roadmapId,
        weekNumber: weekNumber ?? this.weekNumber,
        stepOrder: stepOrder ?? this.stepOrder,
        title: title ?? this.title,
        description: description ?? this.description,
        resourcePlatform: resourcePlatform ?? this.resourcePlatform,
        resourceSearchQuery: resourceSearchQuery ?? this.resourceSearchQuery,
        customUrl: customUrl.present ? customUrl.value : this.customUrl,
        isCompleted: isCompleted ?? this.isCompleted,
        scheduledEventId: scheduledEventId.present
            ? scheduledEventId.value
            : this.scheduledEventId,
      );
  SkillStepData copyWithCompanion(SkillStepsTableCompanion data) {
    return SkillStepData(
      id: data.id.present ? data.id.value : this.id,
      roadmapId: data.roadmapId.present ? data.roadmapId.value : this.roadmapId,
      weekNumber:
          data.weekNumber.present ? data.weekNumber.value : this.weekNumber,
      stepOrder: data.stepOrder.present ? data.stepOrder.value : this.stepOrder,
      title: data.title.present ? data.title.value : this.title,
      description:
          data.description.present ? data.description.value : this.description,
      resourcePlatform: data.resourcePlatform.present
          ? data.resourcePlatform.value
          : this.resourcePlatform,
      resourceSearchQuery: data.resourceSearchQuery.present
          ? data.resourceSearchQuery.value
          : this.resourceSearchQuery,
      customUrl: data.customUrl.present ? data.customUrl.value : this.customUrl,
      isCompleted:
          data.isCompleted.present ? data.isCompleted.value : this.isCompleted,
      scheduledEventId: data.scheduledEventId.present
          ? data.scheduledEventId.value
          : this.scheduledEventId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SkillStepData(')
          ..write('id: $id, ')
          ..write('roadmapId: $roadmapId, ')
          ..write('weekNumber: $weekNumber, ')
          ..write('stepOrder: $stepOrder, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('resourcePlatform: $resourcePlatform, ')
          ..write('resourceSearchQuery: $resourceSearchQuery, ')
          ..write('customUrl: $customUrl, ')
          ..write('isCompleted: $isCompleted, ')
          ..write('scheduledEventId: $scheduledEventId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      roadmapId,
      weekNumber,
      stepOrder,
      title,
      description,
      resourcePlatform,
      resourceSearchQuery,
      customUrl,
      isCompleted,
      scheduledEventId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SkillStepData &&
          other.id == this.id &&
          other.roadmapId == this.roadmapId &&
          other.weekNumber == this.weekNumber &&
          other.stepOrder == this.stepOrder &&
          other.title == this.title &&
          other.description == this.description &&
          other.resourcePlatform == this.resourcePlatform &&
          other.resourceSearchQuery == this.resourceSearchQuery &&
          other.customUrl == this.customUrl &&
          other.isCompleted == this.isCompleted &&
          other.scheduledEventId == this.scheduledEventId);
}

class SkillStepsTableCompanion extends UpdateCompanion<SkillStepData> {
  final Value<String> id;
  final Value<String> roadmapId;
  final Value<int> weekNumber;
  final Value<int> stepOrder;
  final Value<String> title;
  final Value<String> description;
  final Value<String> resourcePlatform;
  final Value<String> resourceSearchQuery;
  final Value<String?> customUrl;
  final Value<bool> isCompleted;
  final Value<String?> scheduledEventId;
  final Value<int> rowid;
  const SkillStepsTableCompanion({
    this.id = const Value.absent(),
    this.roadmapId = const Value.absent(),
    this.weekNumber = const Value.absent(),
    this.stepOrder = const Value.absent(),
    this.title = const Value.absent(),
    this.description = const Value.absent(),
    this.resourcePlatform = const Value.absent(),
    this.resourceSearchQuery = const Value.absent(),
    this.customUrl = const Value.absent(),
    this.isCompleted = const Value.absent(),
    this.scheduledEventId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SkillStepsTableCompanion.insert({
    required String id,
    required String roadmapId,
    required int weekNumber,
    required int stepOrder,
    required String title,
    required String description,
    this.resourcePlatform = const Value.absent(),
    required String resourceSearchQuery,
    this.customUrl = const Value.absent(),
    this.isCompleted = const Value.absent(),
    this.scheduledEventId = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        roadmapId = Value(roadmapId),
        weekNumber = Value(weekNumber),
        stepOrder = Value(stepOrder),
        title = Value(title),
        description = Value(description),
        resourceSearchQuery = Value(resourceSearchQuery);
  static Insertable<SkillStepData> custom({
    Expression<String>? id,
    Expression<String>? roadmapId,
    Expression<int>? weekNumber,
    Expression<int>? stepOrder,
    Expression<String>? title,
    Expression<String>? description,
    Expression<String>? resourcePlatform,
    Expression<String>? resourceSearchQuery,
    Expression<String>? customUrl,
    Expression<bool>? isCompleted,
    Expression<String>? scheduledEventId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (roadmapId != null) 'roadmap_id': roadmapId,
      if (weekNumber != null) 'week_number': weekNumber,
      if (stepOrder != null) 'step_order': stepOrder,
      if (title != null) 'title': title,
      if (description != null) 'description': description,
      if (resourcePlatform != null) 'resource_platform': resourcePlatform,
      if (resourceSearchQuery != null)
        'resource_search_query': resourceSearchQuery,
      if (customUrl != null) 'custom_url': customUrl,
      if (isCompleted != null) 'is_completed': isCompleted,
      if (scheduledEventId != null) 'scheduled_event_id': scheduledEventId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SkillStepsTableCompanion copyWith(
      {Value<String>? id,
      Value<String>? roadmapId,
      Value<int>? weekNumber,
      Value<int>? stepOrder,
      Value<String>? title,
      Value<String>? description,
      Value<String>? resourcePlatform,
      Value<String>? resourceSearchQuery,
      Value<String?>? customUrl,
      Value<bool>? isCompleted,
      Value<String?>? scheduledEventId,
      Value<int>? rowid}) {
    return SkillStepsTableCompanion(
      id: id ?? this.id,
      roadmapId: roadmapId ?? this.roadmapId,
      weekNumber: weekNumber ?? this.weekNumber,
      stepOrder: stepOrder ?? this.stepOrder,
      title: title ?? this.title,
      description: description ?? this.description,
      resourcePlatform: resourcePlatform ?? this.resourcePlatform,
      resourceSearchQuery: resourceSearchQuery ?? this.resourceSearchQuery,
      customUrl: customUrl ?? this.customUrl,
      isCompleted: isCompleted ?? this.isCompleted,
      scheduledEventId: scheduledEventId ?? this.scheduledEventId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (roadmapId.present) {
      map['roadmap_id'] = Variable<String>(roadmapId.value);
    }
    if (weekNumber.present) {
      map['week_number'] = Variable<int>(weekNumber.value);
    }
    if (stepOrder.present) {
      map['step_order'] = Variable<int>(stepOrder.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (resourcePlatform.present) {
      map['resource_platform'] = Variable<String>(resourcePlatform.value);
    }
    if (resourceSearchQuery.present) {
      map['resource_search_query'] =
          Variable<String>(resourceSearchQuery.value);
    }
    if (customUrl.present) {
      map['custom_url'] = Variable<String>(customUrl.value);
    }
    if (isCompleted.present) {
      map['is_completed'] = Variable<bool>(isCompleted.value);
    }
    if (scheduledEventId.present) {
      map['scheduled_event_id'] = Variable<String>(scheduledEventId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SkillStepsTableCompanion(')
          ..write('id: $id, ')
          ..write('roadmapId: $roadmapId, ')
          ..write('weekNumber: $weekNumber, ')
          ..write('stepOrder: $stepOrder, ')
          ..write('title: $title, ')
          ..write('description: $description, ')
          ..write('resourcePlatform: $resourcePlatform, ')
          ..write('resourceSearchQuery: $resourceSearchQuery, ')
          ..write('customUrl: $customUrl, ')
          ..write('isCompleted: $isCompleted, ')
          ..write('scheduledEventId: $scheduledEventId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $EventsTableTable eventsTable = $EventsTableTable(this);
  late final $TransactionsTableTable transactionsTable =
      $TransactionsTableTable(this);
  late final $PeopleTableTable peopleTable = $PeopleTableTable(this);
  late final $DebtRecordsTableTable debtRecordsTable =
      $DebtRecordsTableTable(this);
  late final $VoiceLogsTableTable voiceLogsTable = $VoiceLogsTableTable(this);
  late final $SkillRoadmapsTableTable skillRoadmapsTable =
      $SkillRoadmapsTableTable(this);
  late final $SkillStepsTableTable skillStepsTable =
      $SkillStepsTableTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        eventsTable,
        transactionsTable,
        peopleTable,
        debtRecordsTable,
        voiceLogsTable,
        skillRoadmapsTable,
        skillStepsTable
      ];
}

typedef $$EventsTableTableCreateCompanionBuilder = EventsTableCompanion
    Function({
  required String id,
  Value<String?> userId,
  required String title,
  required String category,
  Value<String?> subjectName,
  Value<String?> instructorOrPlace,
  required DateTime startTime,
  required DateTime endTime,
  Value<bool> isRecurring,
  Value<String?> recurrenceRule,
  Value<int> reminderMinutesBefore,
  Value<String> reminderType,
  Value<bool> isCompleted,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$EventsTableTableUpdateCompanionBuilder = EventsTableCompanion
    Function({
  Value<String> id,
  Value<String?> userId,
  Value<String> title,
  Value<String> category,
  Value<String?> subjectName,
  Value<String?> instructorOrPlace,
  Value<DateTime> startTime,
  Value<DateTime> endTime,
  Value<bool> isRecurring,
  Value<String?> recurrenceRule,
  Value<int> reminderMinutesBefore,
  Value<String> reminderType,
  Value<bool> isCompleted,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$EventsTableTableFilterComposer
    extends Composer<_$AppDatabase, $EventsTableTable> {
  $$EventsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get category => $composableBuilder(
      column: $table.category, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get subjectName => $composableBuilder(
      column: $table.subjectName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get instructorOrPlace => $composableBuilder(
      column: $table.instructorOrPlace,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get startTime => $composableBuilder(
      column: $table.startTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get endTime => $composableBuilder(
      column: $table.endTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isRecurring => $composableBuilder(
      column: $table.isRecurring, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get recurrenceRule => $composableBuilder(
      column: $table.recurrenceRule,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get reminderMinutesBefore => $composableBuilder(
      column: $table.reminderMinutesBefore,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get reminderType => $composableBuilder(
      column: $table.reminderType, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isCompleted => $composableBuilder(
      column: $table.isCompleted, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$EventsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $EventsTableTable> {
  $$EventsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get category => $composableBuilder(
      column: $table.category, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get subjectName => $composableBuilder(
      column: $table.subjectName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get instructorOrPlace => $composableBuilder(
      column: $table.instructorOrPlace,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get startTime => $composableBuilder(
      column: $table.startTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get endTime => $composableBuilder(
      column: $table.endTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isRecurring => $composableBuilder(
      column: $table.isRecurring, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get recurrenceRule => $composableBuilder(
      column: $table.recurrenceRule,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get reminderMinutesBefore => $composableBuilder(
      column: $table.reminderMinutesBefore,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get reminderType => $composableBuilder(
      column: $table.reminderType,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isCompleted => $composableBuilder(
      column: $table.isCompleted, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$EventsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $EventsTableTable> {
  $$EventsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get subjectName => $composableBuilder(
      column: $table.subjectName, builder: (column) => column);

  GeneratedColumn<String> get instructorOrPlace => $composableBuilder(
      column: $table.instructorOrPlace, builder: (column) => column);

  GeneratedColumn<DateTime> get startTime =>
      $composableBuilder(column: $table.startTime, builder: (column) => column);

  GeneratedColumn<DateTime> get endTime =>
      $composableBuilder(column: $table.endTime, builder: (column) => column);

  GeneratedColumn<bool> get isRecurring => $composableBuilder(
      column: $table.isRecurring, builder: (column) => column);

  GeneratedColumn<String> get recurrenceRule => $composableBuilder(
      column: $table.recurrenceRule, builder: (column) => column);

  GeneratedColumn<int> get reminderMinutesBefore => $composableBuilder(
      column: $table.reminderMinutesBefore, builder: (column) => column);

  GeneratedColumn<String> get reminderType => $composableBuilder(
      column: $table.reminderType, builder: (column) => column);

  GeneratedColumn<bool> get isCompleted => $composableBuilder(
      column: $table.isCompleted, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$EventsTableTableTableManager extends RootTableManager<
    _$AppDatabase,
    $EventsTableTable,
    FekraEventData,
    $$EventsTableTableFilterComposer,
    $$EventsTableTableOrderingComposer,
    $$EventsTableTableAnnotationComposer,
    $$EventsTableTableCreateCompanionBuilder,
    $$EventsTableTableUpdateCompanionBuilder,
    (
      FekraEventData,
      BaseReferences<_$AppDatabase, $EventsTableTable, FekraEventData>
    ),
    FekraEventData,
    PrefetchHooks Function()> {
  $$EventsTableTableTableManager(_$AppDatabase db, $EventsTableTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EventsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EventsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EventsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String?> userId = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<String> category = const Value.absent(),
            Value<String?> subjectName = const Value.absent(),
            Value<String?> instructorOrPlace = const Value.absent(),
            Value<DateTime> startTime = const Value.absent(),
            Value<DateTime> endTime = const Value.absent(),
            Value<bool> isRecurring = const Value.absent(),
            Value<String?> recurrenceRule = const Value.absent(),
            Value<int> reminderMinutesBefore = const Value.absent(),
            Value<String> reminderType = const Value.absent(),
            Value<bool> isCompleted = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              EventsTableCompanion(
            id: id,
            userId: userId,
            title: title,
            category: category,
            subjectName: subjectName,
            instructorOrPlace: instructorOrPlace,
            startTime: startTime,
            endTime: endTime,
            isRecurring: isRecurring,
            recurrenceRule: recurrenceRule,
            reminderMinutesBefore: reminderMinutesBefore,
            reminderType: reminderType,
            isCompleted: isCompleted,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            Value<String?> userId = const Value.absent(),
            required String title,
            required String category,
            Value<String?> subjectName = const Value.absent(),
            Value<String?> instructorOrPlace = const Value.absent(),
            required DateTime startTime,
            required DateTime endTime,
            Value<bool> isRecurring = const Value.absent(),
            Value<String?> recurrenceRule = const Value.absent(),
            Value<int> reminderMinutesBefore = const Value.absent(),
            Value<String> reminderType = const Value.absent(),
            Value<bool> isCompleted = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              EventsTableCompanion.insert(
            id: id,
            userId: userId,
            title: title,
            category: category,
            subjectName: subjectName,
            instructorOrPlace: instructorOrPlace,
            startTime: startTime,
            endTime: endTime,
            isRecurring: isRecurring,
            recurrenceRule: recurrenceRule,
            reminderMinutesBefore: reminderMinutesBefore,
            reminderType: reminderType,
            isCompleted: isCompleted,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$EventsTableTable, FekraEventData>(table),
                    BaseReferences<_$AppDatabase, $EventsTableTable,
                        FekraEventData>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$EventsTableTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $EventsTableTable,
    FekraEventData,
    $$EventsTableTableFilterComposer,
    $$EventsTableTableOrderingComposer,
    $$EventsTableTableAnnotationComposer,
    $$EventsTableTableCreateCompanionBuilder,
    $$EventsTableTableUpdateCompanionBuilder,
    (
      FekraEventData,
      BaseReferences<_$AppDatabase, $EventsTableTable, FekraEventData>
    ),
    FekraEventData,
    PrefetchHooks Function()>;
typedef $$TransactionsTableTableCreateCompanionBuilder
    = TransactionsTableCompanion Function({
  required String id,
  Value<String?> userId,
  required String type,
  required double amount,
  Value<String> currency,
  required String category,
  Value<String?> note,
  Value<DateTime> transactionDate,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$TransactionsTableTableUpdateCompanionBuilder
    = TransactionsTableCompanion Function({
  Value<String> id,
  Value<String?> userId,
  Value<String> type,
  Value<double> amount,
  Value<String> currency,
  Value<String> category,
  Value<String?> note,
  Value<DateTime> transactionDate,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$TransactionsTableTableFilterComposer
    extends Composer<_$AppDatabase, $TransactionsTableTable> {
  $$TransactionsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get amount => $composableBuilder(
      column: $table.amount, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get currency => $composableBuilder(
      column: $table.currency, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get category => $composableBuilder(
      column: $table.category, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get transactionDate => $composableBuilder(
      column: $table.transactionDate,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$TransactionsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $TransactionsTableTable> {
  $$TransactionsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get amount => $composableBuilder(
      column: $table.amount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get currency => $composableBuilder(
      column: $table.currency, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get category => $composableBuilder(
      column: $table.category, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get transactionDate => $composableBuilder(
      column: $table.transactionDate,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$TransactionsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $TransactionsTableTable> {
  $$TransactionsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<double> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => column);

  GeneratedColumn<String> get currency =>
      $composableBuilder(column: $table.currency, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<DateTime> get transactionDate => $composableBuilder(
      column: $table.transactionDate, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$TransactionsTableTableTableManager extends RootTableManager<
    _$AppDatabase,
    $TransactionsTableTable,
    FekraTransactionData,
    $$TransactionsTableTableFilterComposer,
    $$TransactionsTableTableOrderingComposer,
    $$TransactionsTableTableAnnotationComposer,
    $$TransactionsTableTableCreateCompanionBuilder,
    $$TransactionsTableTableUpdateCompanionBuilder,
    (
      FekraTransactionData,
      BaseReferences<_$AppDatabase, $TransactionsTableTable,
          FekraTransactionData>
    ),
    FekraTransactionData,
    PrefetchHooks Function()> {
  $$TransactionsTableTableTableManager(
      _$AppDatabase db, $TransactionsTableTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TransactionsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TransactionsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TransactionsTableTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String?> userId = const Value.absent(),
            Value<String> type = const Value.absent(),
            Value<double> amount = const Value.absent(),
            Value<String> currency = const Value.absent(),
            Value<String> category = const Value.absent(),
            Value<String?> note = const Value.absent(),
            Value<DateTime> transactionDate = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              TransactionsTableCompanion(
            id: id,
            userId: userId,
            type: type,
            amount: amount,
            currency: currency,
            category: category,
            note: note,
            transactionDate: transactionDate,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            Value<String?> userId = const Value.absent(),
            required String type,
            required double amount,
            Value<String> currency = const Value.absent(),
            required String category,
            Value<String?> note = const Value.absent(),
            Value<DateTime> transactionDate = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              TransactionsTableCompanion.insert(
            id: id,
            userId: userId,
            type: type,
            amount: amount,
            currency: currency,
            category: category,
            note: note,
            transactionDate: transactionDate,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$TransactionsTableTable, FekraTransactionData>(
                        table),
                    BaseReferences<_$AppDatabase, $TransactionsTableTable,
                        FekraTransactionData>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$TransactionsTableTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $TransactionsTableTable,
    FekraTransactionData,
    $$TransactionsTableTableFilterComposer,
    $$TransactionsTableTableOrderingComposer,
    $$TransactionsTableTableAnnotationComposer,
    $$TransactionsTableTableCreateCompanionBuilder,
    $$TransactionsTableTableUpdateCompanionBuilder,
    (
      FekraTransactionData,
      BaseReferences<_$AppDatabase, $TransactionsTableTable,
          FekraTransactionData>
    ),
    FekraTransactionData,
    PrefetchHooks Function()>;
typedef $$PeopleTableTableCreateCompanionBuilder = PeopleTableCompanion
    Function({
  required String id,
  Value<String?> userId,
  required String fullName,
  Value<String?> phone,
  Value<double> netBalance,
  Value<int> rowid,
});
typedef $$PeopleTableTableUpdateCompanionBuilder = PeopleTableCompanion
    Function({
  Value<String> id,
  Value<String?> userId,
  Value<String> fullName,
  Value<String?> phone,
  Value<double> netBalance,
  Value<int> rowid,
});

final class $$PeopleTableTableReferences
    extends BaseReferences<_$AppDatabase, $PeopleTableTable, PersonData> {
  $$PeopleTableTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$DebtRecordsTableTable, List<DebtRecordData>>
      _debtRecordsTableRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.debtRecordsTable,
              aliasName: 'people__id__debt_records__person_id');

  $$DebtRecordsTableTableProcessedTableManager get debtRecordsTableRefs {
    final manager = $$DebtRecordsTableTableTableManager(
            $_db, $_db.debtRecordsTable)
        .filter((f) => f.personId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache =
        $_typedResult.readTableOrNull(_debtRecordsTableRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$PeopleTableTableFilterComposer
    extends Composer<_$AppDatabase, $PeopleTableTable> {
  $$PeopleTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get fullName => $composableBuilder(
      column: $table.fullName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get phone => $composableBuilder(
      column: $table.phone, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get netBalance => $composableBuilder(
      column: $table.netBalance, builder: (column) => ColumnFilters(column));

  Expression<bool> debtRecordsTableRefs(
      Expression<bool> Function($$DebtRecordsTableTableFilterComposer f) f) {
    final $$DebtRecordsTableTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.debtRecordsTable,
        getReferencedColumn: (t) => t.personId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DebtRecordsTableTableFilterComposer(
              $db: $db,
              $table: $db.debtRecordsTable,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$PeopleTableTableOrderingComposer
    extends Composer<_$AppDatabase, $PeopleTableTable> {
  $$PeopleTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get fullName => $composableBuilder(
      column: $table.fullName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get phone => $composableBuilder(
      column: $table.phone, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get netBalance => $composableBuilder(
      column: $table.netBalance, builder: (column) => ColumnOrderings(column));
}

class $$PeopleTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $PeopleTableTable> {
  $$PeopleTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get fullName =>
      $composableBuilder(column: $table.fullName, builder: (column) => column);

  GeneratedColumn<String> get phone =>
      $composableBuilder(column: $table.phone, builder: (column) => column);

  GeneratedColumn<double> get netBalance => $composableBuilder(
      column: $table.netBalance, builder: (column) => column);

  Expression<T> debtRecordsTableRefs<T extends Object>(
      Expression<T> Function($$DebtRecordsTableTableAnnotationComposer a) f) {
    final $$DebtRecordsTableTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.debtRecordsTable,
        getReferencedColumn: (t) => t.personId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$DebtRecordsTableTableAnnotationComposer(
              $db: $db,
              $table: $db.debtRecordsTable,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$PeopleTableTableTableManager extends RootTableManager<
    _$AppDatabase,
    $PeopleTableTable,
    PersonData,
    $$PeopleTableTableFilterComposer,
    $$PeopleTableTableOrderingComposer,
    $$PeopleTableTableAnnotationComposer,
    $$PeopleTableTableCreateCompanionBuilder,
    $$PeopleTableTableUpdateCompanionBuilder,
    (PersonData, $$PeopleTableTableReferences),
    PersonData,
    PrefetchHooks Function({bool debtRecordsTableRefs})> {
  $$PeopleTableTableTableManager(_$AppDatabase db, $PeopleTableTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PeopleTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PeopleTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PeopleTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String?> userId = const Value.absent(),
            Value<String> fullName = const Value.absent(),
            Value<String?> phone = const Value.absent(),
            Value<double> netBalance = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PeopleTableCompanion(
            id: id,
            userId: userId,
            fullName: fullName,
            phone: phone,
            netBalance: netBalance,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            Value<String?> userId = const Value.absent(),
            required String fullName,
            Value<String?> phone = const Value.absent(),
            Value<double> netBalance = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PeopleTableCompanion.insert(
            id: id,
            userId: userId,
            fullName: fullName,
            phone: phone,
            netBalance: netBalance,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$PeopleTableTable, PersonData>(table),
                    $$PeopleTableTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({debtRecordsTableRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (debtRecordsTableRefs) db.debtRecordsTable
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (debtRecordsTableRefs)
                    await $_getPrefetchedDataByColumns<
                            PersonData,
                            $PeopleTableTable,
                            DebtRecordData,
                            $DebtRecordsTableTable>(
                        currentTable: table,
                        referencedTable: $$PeopleTableTableReferences
                            ._debtRecordsTableRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$PeopleTableTableReferences(db, table, p0)
                                .debtRecordsTableRefs,
                        currentColumn: 'id',
                        referencedColumn: 'person_id',
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$PeopleTableTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $PeopleTableTable,
    PersonData,
    $$PeopleTableTableFilterComposer,
    $$PeopleTableTableOrderingComposer,
    $$PeopleTableTableAnnotationComposer,
    $$PeopleTableTableCreateCompanionBuilder,
    $$PeopleTableTableUpdateCompanionBuilder,
    (PersonData, $$PeopleTableTableReferences),
    PersonData,
    PrefetchHooks Function({bool debtRecordsTableRefs})>;
typedef $$DebtRecordsTableTableCreateCompanionBuilder
    = DebtRecordsTableCompanion Function({
  required String id,
  Value<String?> userId,
  required String personId,
  required String direction,
  required double amount,
  Value<DateTime?> dueDate,
  Value<String?> note,
  Value<DateTime> createdAt,
  Value<int> rowid,
});
typedef $$DebtRecordsTableTableUpdateCompanionBuilder
    = DebtRecordsTableCompanion Function({
  Value<String> id,
  Value<String?> userId,
  Value<String> personId,
  Value<String> direction,
  Value<double> amount,
  Value<DateTime?> dueDate,
  Value<String?> note,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

final class $$DebtRecordsTableTableReferences extends BaseReferences<
    _$AppDatabase, $DebtRecordsTableTable, DebtRecordData> {
  $$DebtRecordsTableTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $PeopleTableTable _personIdTable(_$AppDatabase db) =>
      db.peopleTable.createAlias('debt_records__person_id__people__id');

  $$PeopleTableTableProcessedTableManager get personId {
    final $_column = $_itemColumn<String>('person_id')!;

    final manager = $$PeopleTableTableTableManager($_db, $_db.peopleTable)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_personIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$DebtRecordsTableTableFilterComposer
    extends Composer<_$AppDatabase, $DebtRecordsTableTable> {
  $$DebtRecordsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get direction => $composableBuilder(
      column: $table.direction, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get amount => $composableBuilder(
      column: $table.amount, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get dueDate => $composableBuilder(
      column: $table.dueDate, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  $$PeopleTableTableFilterComposer get personId {
    final $$PeopleTableTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.personId,
        referencedTable: $db.peopleTable,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PeopleTableTableFilterComposer(
              $db: $db,
              $table: $db.peopleTable,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$DebtRecordsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $DebtRecordsTableTable> {
  $$DebtRecordsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get direction => $composableBuilder(
      column: $table.direction, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get amount => $composableBuilder(
      column: $table.amount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get dueDate => $composableBuilder(
      column: $table.dueDate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  $$PeopleTableTableOrderingComposer get personId {
    final $$PeopleTableTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.personId,
        referencedTable: $db.peopleTable,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PeopleTableTableOrderingComposer(
              $db: $db,
              $table: $db.peopleTable,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$DebtRecordsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $DebtRecordsTableTable> {
  $$DebtRecordsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get direction =>
      $composableBuilder(column: $table.direction, builder: (column) => column);

  GeneratedColumn<double> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => column);

  GeneratedColumn<DateTime> get dueDate =>
      $composableBuilder(column: $table.dueDate, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$PeopleTableTableAnnotationComposer get personId {
    final $$PeopleTableTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.personId,
        referencedTable: $db.peopleTable,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PeopleTableTableAnnotationComposer(
              $db: $db,
              $table: $db.peopleTable,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$DebtRecordsTableTableTableManager extends RootTableManager<
    _$AppDatabase,
    $DebtRecordsTableTable,
    DebtRecordData,
    $$DebtRecordsTableTableFilterComposer,
    $$DebtRecordsTableTableOrderingComposer,
    $$DebtRecordsTableTableAnnotationComposer,
    $$DebtRecordsTableTableCreateCompanionBuilder,
    $$DebtRecordsTableTableUpdateCompanionBuilder,
    (DebtRecordData, $$DebtRecordsTableTableReferences),
    DebtRecordData,
    PrefetchHooks Function({bool personId})> {
  $$DebtRecordsTableTableTableManager(
      _$AppDatabase db, $DebtRecordsTableTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DebtRecordsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DebtRecordsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DebtRecordsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String?> userId = const Value.absent(),
            Value<String> personId = const Value.absent(),
            Value<String> direction = const Value.absent(),
            Value<double> amount = const Value.absent(),
            Value<DateTime?> dueDate = const Value.absent(),
            Value<String?> note = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              DebtRecordsTableCompanion(
            id: id,
            userId: userId,
            personId: personId,
            direction: direction,
            amount: amount,
            dueDate: dueDate,
            note: note,
            createdAt: createdAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            Value<String?> userId = const Value.absent(),
            required String personId,
            required String direction,
            required double amount,
            Value<DateTime?> dueDate = const Value.absent(),
            Value<String?> note = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              DebtRecordsTableCompanion.insert(
            id: id,
            userId: userId,
            personId: personId,
            direction: direction,
            amount: amount,
            dueDate: dueDate,
            note: note,
            createdAt: createdAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$DebtRecordsTableTable, DebtRecordData>(table),
                    $$DebtRecordsTableTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({personId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (personId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.personId,
                    referencedTable:
                        $$DebtRecordsTableTableReferences._personIdTable(db),
                    referencedColumn:
                        $$DebtRecordsTableTableReferences._personIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$DebtRecordsTableTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $DebtRecordsTableTable,
    DebtRecordData,
    $$DebtRecordsTableTableFilterComposer,
    $$DebtRecordsTableTableOrderingComposer,
    $$DebtRecordsTableTableAnnotationComposer,
    $$DebtRecordsTableTableCreateCompanionBuilder,
    $$DebtRecordsTableTableUpdateCompanionBuilder,
    (DebtRecordData, $$DebtRecordsTableTableReferences),
    DebtRecordData,
    PrefetchHooks Function({bool personId})>;
typedef $$VoiceLogsTableTableCreateCompanionBuilder = VoiceLogsTableCompanion
    Function({
  required String id,
  Value<String?> userId,
  required String rawInput,
  Value<String?> parsedJson,
  Value<String> status,
  Value<DateTime> createdAt,
  Value<int> rowid,
});
typedef $$VoiceLogsTableTableUpdateCompanionBuilder = VoiceLogsTableCompanion
    Function({
  Value<String> id,
  Value<String?> userId,
  Value<String> rawInput,
  Value<String?> parsedJson,
  Value<String> status,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

class $$VoiceLogsTableTableFilterComposer
    extends Composer<_$AppDatabase, $VoiceLogsTableTable> {
  $$VoiceLogsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get rawInput => $composableBuilder(
      column: $table.rawInput, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get parsedJson => $composableBuilder(
      column: $table.parsedJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$VoiceLogsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $VoiceLogsTableTable> {
  $$VoiceLogsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get rawInput => $composableBuilder(
      column: $table.rawInput, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get parsedJson => $composableBuilder(
      column: $table.parsedJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$VoiceLogsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $VoiceLogsTableTable> {
  $$VoiceLogsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get rawInput =>
      $composableBuilder(column: $table.rawInput, builder: (column) => column);

  GeneratedColumn<String> get parsedJson => $composableBuilder(
      column: $table.parsedJson, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$VoiceLogsTableTableTableManager extends RootTableManager<
    _$AppDatabase,
    $VoiceLogsTableTable,
    VoiceLogData,
    $$VoiceLogsTableTableFilterComposer,
    $$VoiceLogsTableTableOrderingComposer,
    $$VoiceLogsTableTableAnnotationComposer,
    $$VoiceLogsTableTableCreateCompanionBuilder,
    $$VoiceLogsTableTableUpdateCompanionBuilder,
    (
      VoiceLogData,
      BaseReferences<_$AppDatabase, $VoiceLogsTableTable, VoiceLogData>
    ),
    VoiceLogData,
    PrefetchHooks Function()> {
  $$VoiceLogsTableTableTableManager(
      _$AppDatabase db, $VoiceLogsTableTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$VoiceLogsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$VoiceLogsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$VoiceLogsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String?> userId = const Value.absent(),
            Value<String> rawInput = const Value.absent(),
            Value<String?> parsedJson = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              VoiceLogsTableCompanion(
            id: id,
            userId: userId,
            rawInput: rawInput,
            parsedJson: parsedJson,
            status: status,
            createdAt: createdAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            Value<String?> userId = const Value.absent(),
            required String rawInput,
            Value<String?> parsedJson = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              VoiceLogsTableCompanion.insert(
            id: id,
            userId: userId,
            rawInput: rawInput,
            parsedJson: parsedJson,
            status: status,
            createdAt: createdAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$VoiceLogsTableTable, VoiceLogData>(table),
                    BaseReferences<_$AppDatabase, $VoiceLogsTableTable,
                        VoiceLogData>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$VoiceLogsTableTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $VoiceLogsTableTable,
    VoiceLogData,
    $$VoiceLogsTableTableFilterComposer,
    $$VoiceLogsTableTableOrderingComposer,
    $$VoiceLogsTableTableAnnotationComposer,
    $$VoiceLogsTableTableCreateCompanionBuilder,
    $$VoiceLogsTableTableUpdateCompanionBuilder,
    (
      VoiceLogData,
      BaseReferences<_$AppDatabase, $VoiceLogsTableTable, VoiceLogData>
    ),
    VoiceLogData,
    PrefetchHooks Function()>;
typedef $$SkillRoadmapsTableTableCreateCompanionBuilder
    = SkillRoadmapsTableCompanion Function({
  required String id,
  Value<String?> userId,
  required String skillTitle,
  Value<String> currentLevel,
  Value<int> dailyMinutes,
  Value<int> targetWeeks,
  Value<String> preferredAnchor,
  Value<double> progressPercent,
  Value<DateTime> createdAt,
  Value<int> rowid,
});
typedef $$SkillRoadmapsTableTableUpdateCompanionBuilder
    = SkillRoadmapsTableCompanion Function({
  Value<String> id,
  Value<String?> userId,
  Value<String> skillTitle,
  Value<String> currentLevel,
  Value<int> dailyMinutes,
  Value<int> targetWeeks,
  Value<String> preferredAnchor,
  Value<double> progressPercent,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

final class $$SkillRoadmapsTableTableReferences extends BaseReferences<
    _$AppDatabase, $SkillRoadmapsTableTable, SkillRoadmapData> {
  $$SkillRoadmapsTableTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$SkillStepsTableTable, List<SkillStepData>>
      _skillStepsTableRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.skillStepsTable,
              aliasName: 'skill_roadmaps__id__skill_steps__roadmap_id');

  $$SkillStepsTableTableProcessedTableManager get skillStepsTableRefs {
    final manager = $$SkillStepsTableTableTableManager(
            $_db, $_db.skillStepsTable)
        .filter((f) => f.roadmapId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache =
        $_typedResult.readTableOrNull(_skillStepsTableRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$SkillRoadmapsTableTableFilterComposer
    extends Composer<_$AppDatabase, $SkillRoadmapsTableTable> {
  $$SkillRoadmapsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get skillTitle => $composableBuilder(
      column: $table.skillTitle, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get currentLevel => $composableBuilder(
      column: $table.currentLevel, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get dailyMinutes => $composableBuilder(
      column: $table.dailyMinutes, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get targetWeeks => $composableBuilder(
      column: $table.targetWeeks, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get preferredAnchor => $composableBuilder(
      column: $table.preferredAnchor,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get progressPercent => $composableBuilder(
      column: $table.progressPercent,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  Expression<bool> skillStepsTableRefs(
      Expression<bool> Function($$SkillStepsTableTableFilterComposer f) f) {
    final $$SkillStepsTableTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.skillStepsTable,
        getReferencedColumn: (t) => t.roadmapId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SkillStepsTableTableFilterComposer(
              $db: $db,
              $table: $db.skillStepsTable,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$SkillRoadmapsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $SkillRoadmapsTableTable> {
  $$SkillRoadmapsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get skillTitle => $composableBuilder(
      column: $table.skillTitle, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get currentLevel => $composableBuilder(
      column: $table.currentLevel,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get dailyMinutes => $composableBuilder(
      column: $table.dailyMinutes,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get targetWeeks => $composableBuilder(
      column: $table.targetWeeks, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get preferredAnchor => $composableBuilder(
      column: $table.preferredAnchor,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get progressPercent => $composableBuilder(
      column: $table.progressPercent,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$SkillRoadmapsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $SkillRoadmapsTableTable> {
  $$SkillRoadmapsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get skillTitle => $composableBuilder(
      column: $table.skillTitle, builder: (column) => column);

  GeneratedColumn<String> get currentLevel => $composableBuilder(
      column: $table.currentLevel, builder: (column) => column);

  GeneratedColumn<int> get dailyMinutes => $composableBuilder(
      column: $table.dailyMinutes, builder: (column) => column);

  GeneratedColumn<int> get targetWeeks => $composableBuilder(
      column: $table.targetWeeks, builder: (column) => column);

  GeneratedColumn<String> get preferredAnchor => $composableBuilder(
      column: $table.preferredAnchor, builder: (column) => column);

  GeneratedColumn<double> get progressPercent => $composableBuilder(
      column: $table.progressPercent, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  Expression<T> skillStepsTableRefs<T extends Object>(
      Expression<T> Function($$SkillStepsTableTableAnnotationComposer a) f) {
    final $$SkillStepsTableTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.skillStepsTable,
        getReferencedColumn: (t) => t.roadmapId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SkillStepsTableTableAnnotationComposer(
              $db: $db,
              $table: $db.skillStepsTable,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$SkillRoadmapsTableTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SkillRoadmapsTableTable,
    SkillRoadmapData,
    $$SkillRoadmapsTableTableFilterComposer,
    $$SkillRoadmapsTableTableOrderingComposer,
    $$SkillRoadmapsTableTableAnnotationComposer,
    $$SkillRoadmapsTableTableCreateCompanionBuilder,
    $$SkillRoadmapsTableTableUpdateCompanionBuilder,
    (SkillRoadmapData, $$SkillRoadmapsTableTableReferences),
    SkillRoadmapData,
    PrefetchHooks Function({bool skillStepsTableRefs})> {
  $$SkillRoadmapsTableTableTableManager(
      _$AppDatabase db, $SkillRoadmapsTableTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SkillRoadmapsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SkillRoadmapsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SkillRoadmapsTableTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String?> userId = const Value.absent(),
            Value<String> skillTitle = const Value.absent(),
            Value<String> currentLevel = const Value.absent(),
            Value<int> dailyMinutes = const Value.absent(),
            Value<int> targetWeeks = const Value.absent(),
            Value<String> preferredAnchor = const Value.absent(),
            Value<double> progressPercent = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              SkillRoadmapsTableCompanion(
            id: id,
            userId: userId,
            skillTitle: skillTitle,
            currentLevel: currentLevel,
            dailyMinutes: dailyMinutes,
            targetWeeks: targetWeeks,
            preferredAnchor: preferredAnchor,
            progressPercent: progressPercent,
            createdAt: createdAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            Value<String?> userId = const Value.absent(),
            required String skillTitle,
            Value<String> currentLevel = const Value.absent(),
            Value<int> dailyMinutes = const Value.absent(),
            Value<int> targetWeeks = const Value.absent(),
            Value<String> preferredAnchor = const Value.absent(),
            Value<double> progressPercent = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              SkillRoadmapsTableCompanion.insert(
            id: id,
            userId: userId,
            skillTitle: skillTitle,
            currentLevel: currentLevel,
            dailyMinutes: dailyMinutes,
            targetWeeks: targetWeeks,
            preferredAnchor: preferredAnchor,
            progressPercent: progressPercent,
            createdAt: createdAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$SkillRoadmapsTableTable, SkillRoadmapData>(
                        table),
                    $$SkillRoadmapsTableTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({skillStepsTableRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (skillStepsTableRefs) db.skillStepsTable
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (skillStepsTableRefs)
                    await $_getPrefetchedDataByColumns<
                            SkillRoadmapData,
                            $SkillRoadmapsTableTable,
                            SkillStepData,
                            $SkillStepsTableTable>(
                        currentTable: table,
                        referencedTable: $$SkillRoadmapsTableTableReferences
                            ._skillStepsTableRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$SkillRoadmapsTableTableReferences(db, table, p0)
                                .skillStepsTableRefs,
                        currentColumn: 'id',
                        referencedColumn: 'roadmap_id',
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$SkillRoadmapsTableTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SkillRoadmapsTableTable,
    SkillRoadmapData,
    $$SkillRoadmapsTableTableFilterComposer,
    $$SkillRoadmapsTableTableOrderingComposer,
    $$SkillRoadmapsTableTableAnnotationComposer,
    $$SkillRoadmapsTableTableCreateCompanionBuilder,
    $$SkillRoadmapsTableTableUpdateCompanionBuilder,
    (SkillRoadmapData, $$SkillRoadmapsTableTableReferences),
    SkillRoadmapData,
    PrefetchHooks Function({bool skillStepsTableRefs})>;
typedef $$SkillStepsTableTableCreateCompanionBuilder = SkillStepsTableCompanion
    Function({
  required String id,
  required String roadmapId,
  required int weekNumber,
  required int stepOrder,
  required String title,
  required String description,
  Value<String> resourcePlatform,
  required String resourceSearchQuery,
  Value<String?> customUrl,
  Value<bool> isCompleted,
  Value<String?> scheduledEventId,
  Value<int> rowid,
});
typedef $$SkillStepsTableTableUpdateCompanionBuilder = SkillStepsTableCompanion
    Function({
  Value<String> id,
  Value<String> roadmapId,
  Value<int> weekNumber,
  Value<int> stepOrder,
  Value<String> title,
  Value<String> description,
  Value<String> resourcePlatform,
  Value<String> resourceSearchQuery,
  Value<String?> customUrl,
  Value<bool> isCompleted,
  Value<String?> scheduledEventId,
  Value<int> rowid,
});

final class $$SkillStepsTableTableReferences extends BaseReferences<
    _$AppDatabase, $SkillStepsTableTable, SkillStepData> {
  $$SkillStepsTableTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $SkillRoadmapsTableTable _roadmapIdTable(_$AppDatabase db) =>
      db.skillRoadmapsTable
          .createAlias('skill_steps__roadmap_id__skill_roadmaps__id');

  $$SkillRoadmapsTableTableProcessedTableManager get roadmapId {
    final $_column = $_itemColumn<String>('roadmap_id')!;

    final manager =
        $$SkillRoadmapsTableTableTableManager($_db, $_db.skillRoadmapsTable)
            .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_roadmapIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$SkillStepsTableTableFilterComposer
    extends Composer<_$AppDatabase, $SkillStepsTableTable> {
  $$SkillStepsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get weekNumber => $composableBuilder(
      column: $table.weekNumber, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get stepOrder => $composableBuilder(
      column: $table.stepOrder, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get resourcePlatform => $composableBuilder(
      column: $table.resourcePlatform,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get resourceSearchQuery => $composableBuilder(
      column: $table.resourceSearchQuery,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get customUrl => $composableBuilder(
      column: $table.customUrl, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isCompleted => $composableBuilder(
      column: $table.isCompleted, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get scheduledEventId => $composableBuilder(
      column: $table.scheduledEventId,
      builder: (column) => ColumnFilters(column));

  $$SkillRoadmapsTableTableFilterComposer get roadmapId {
    final $$SkillRoadmapsTableTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.roadmapId,
        referencedTable: $db.skillRoadmapsTable,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SkillRoadmapsTableTableFilterComposer(
              $db: $db,
              $table: $db.skillRoadmapsTable,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$SkillStepsTableTableOrderingComposer
    extends Composer<_$AppDatabase, $SkillStepsTableTable> {
  $$SkillStepsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get weekNumber => $composableBuilder(
      column: $table.weekNumber, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get stepOrder => $composableBuilder(
      column: $table.stepOrder, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get resourcePlatform => $composableBuilder(
      column: $table.resourcePlatform,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get resourceSearchQuery => $composableBuilder(
      column: $table.resourceSearchQuery,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get customUrl => $composableBuilder(
      column: $table.customUrl, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isCompleted => $composableBuilder(
      column: $table.isCompleted, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get scheduledEventId => $composableBuilder(
      column: $table.scheduledEventId,
      builder: (column) => ColumnOrderings(column));

  $$SkillRoadmapsTableTableOrderingComposer get roadmapId {
    final $$SkillRoadmapsTableTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.roadmapId,
        referencedTable: $db.skillRoadmapsTable,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$SkillRoadmapsTableTableOrderingComposer(
              $db: $db,
              $table: $db.skillRoadmapsTable,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$SkillStepsTableTableAnnotationComposer
    extends Composer<_$AppDatabase, $SkillStepsTableTable> {
  $$SkillStepsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get weekNumber => $composableBuilder(
      column: $table.weekNumber, builder: (column) => column);

  GeneratedColumn<int> get stepOrder =>
      $composableBuilder(column: $table.stepOrder, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => column);

  GeneratedColumn<String> get resourcePlatform => $composableBuilder(
      column: $table.resourcePlatform, builder: (column) => column);

  GeneratedColumn<String> get resourceSearchQuery => $composableBuilder(
      column: $table.resourceSearchQuery, builder: (column) => column);

  GeneratedColumn<String> get customUrl =>
      $composableBuilder(column: $table.customUrl, builder: (column) => column);

  GeneratedColumn<bool> get isCompleted => $composableBuilder(
      column: $table.isCompleted, builder: (column) => column);

  GeneratedColumn<String> get scheduledEventId => $composableBuilder(
      column: $table.scheduledEventId, builder: (column) => column);

  $$SkillRoadmapsTableTableAnnotationComposer get roadmapId {
    final $$SkillRoadmapsTableTableAnnotationComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.roadmapId,
            referencedTable: $db.skillRoadmapsTable,
            getReferencedColumn: (t) => t.id,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$SkillRoadmapsTableTableAnnotationComposer(
                  $db: $db,
                  $table: $db.skillRoadmapsTable,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return composer;
  }
}

class $$SkillStepsTableTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SkillStepsTableTable,
    SkillStepData,
    $$SkillStepsTableTableFilterComposer,
    $$SkillStepsTableTableOrderingComposer,
    $$SkillStepsTableTableAnnotationComposer,
    $$SkillStepsTableTableCreateCompanionBuilder,
    $$SkillStepsTableTableUpdateCompanionBuilder,
    (SkillStepData, $$SkillStepsTableTableReferences),
    SkillStepData,
    PrefetchHooks Function({bool roadmapId})> {
  $$SkillStepsTableTableTableManager(
      _$AppDatabase db, $SkillStepsTableTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SkillStepsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SkillStepsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SkillStepsTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> roadmapId = const Value.absent(),
            Value<int> weekNumber = const Value.absent(),
            Value<int> stepOrder = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<String> description = const Value.absent(),
            Value<String> resourcePlatform = const Value.absent(),
            Value<String> resourceSearchQuery = const Value.absent(),
            Value<String?> customUrl = const Value.absent(),
            Value<bool> isCompleted = const Value.absent(),
            Value<String?> scheduledEventId = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              SkillStepsTableCompanion(
            id: id,
            roadmapId: roadmapId,
            weekNumber: weekNumber,
            stepOrder: stepOrder,
            title: title,
            description: description,
            resourcePlatform: resourcePlatform,
            resourceSearchQuery: resourceSearchQuery,
            customUrl: customUrl,
            isCompleted: isCompleted,
            scheduledEventId: scheduledEventId,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String roadmapId,
            required int weekNumber,
            required int stepOrder,
            required String title,
            required String description,
            Value<String> resourcePlatform = const Value.absent(),
            required String resourceSearchQuery,
            Value<String?> customUrl = const Value.absent(),
            Value<bool> isCompleted = const Value.absent(),
            Value<String?> scheduledEventId = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              SkillStepsTableCompanion.insert(
            id: id,
            roadmapId: roadmapId,
            weekNumber: weekNumber,
            stepOrder: stepOrder,
            title: title,
            description: description,
            resourcePlatform: resourcePlatform,
            resourceSearchQuery: resourceSearchQuery,
            customUrl: customUrl,
            isCompleted: isCompleted,
            scheduledEventId: scheduledEventId,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$SkillStepsTableTable, SkillStepData>(table),
                    $$SkillStepsTableTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({roadmapId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (roadmapId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.roadmapId,
                    referencedTable:
                        $$SkillStepsTableTableReferences._roadmapIdTable(db),
                    referencedColumn:
                        $$SkillStepsTableTableReferences._roadmapIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$SkillStepsTableTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SkillStepsTableTable,
    SkillStepData,
    $$SkillStepsTableTableFilterComposer,
    $$SkillStepsTableTableOrderingComposer,
    $$SkillStepsTableTableAnnotationComposer,
    $$SkillStepsTableTableCreateCompanionBuilder,
    $$SkillStepsTableTableUpdateCompanionBuilder,
    (SkillStepData, $$SkillStepsTableTableReferences),
    SkillStepData,
    PrefetchHooks Function({bool roadmapId})>;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$EventsTableTableTableManager get eventsTable =>
      $$EventsTableTableTableManager(_db, _db.eventsTable);
  $$TransactionsTableTableTableManager get transactionsTable =>
      $$TransactionsTableTableTableManager(_db, _db.transactionsTable);
  $$PeopleTableTableTableManager get peopleTable =>
      $$PeopleTableTableTableManager(_db, _db.peopleTable);
  $$DebtRecordsTableTableTableManager get debtRecordsTable =>
      $$DebtRecordsTableTableTableManager(_db, _db.debtRecordsTable);
  $$VoiceLogsTableTableTableManager get voiceLogsTable =>
      $$VoiceLogsTableTableTableManager(_db, _db.voiceLogsTable);
  $$SkillRoadmapsTableTableTableManager get skillRoadmapsTable =>
      $$SkillRoadmapsTableTableTableManager(_db, _db.skillRoadmapsTable);
  $$SkillStepsTableTableTableManager get skillStepsTable =>
      $$SkillStepsTableTableTableManager(_db, _db.skillStepsTable);
}
