/// Hand-written Hive [TypeAdapter]s for all [ReminderData]-related types.
///
/// Avoids the need for build_runner / code generation. Type IDs are
/// allocated as follows so they never conflict:
///
/// | ID | Type                |
/// |----|---------------------|
/// |  0 | ReminderDataAdapter |
/// |  1 | RepeatOptionAdapter |
/// |  2 | ReminderCategoryAdapter |
library;

import 'package:flutter/material.dart';
import 'package:hive/hive.dart';

import 'reminder_category.dart';
import 'reminder_data.dart';
import 'repeat_option.dart';

/// Hive adapter for [ReminderData].
///
/// Fields are stored by stable integer keys so that adding new optional
/// fields later does not break existing data.
class ReminderDataAdapter extends TypeAdapter<ReminderData> {
  @override
  final int typeId = 0;

  @override
  ReminderData read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ReminderData(
      id: fields[0] as String,
      title: fields[1] as String,
      description: fields[2] as String? ?? '',
      // date is stored as millisecondsSinceEpoch (int)
      date: DateTime.fromMillisecondsSinceEpoch(fields[3] as int),
      // time is stored as two bytes: hour then minute
      time: TimeOfDay(hour: fields[4] as int, minute: fields[5] as int),
      repeat: fields[6] as RepeatOption? ?? RepeatOption.never,
      category: fields[7] as ReminderCategory? ?? ReminderCategory.personal,
      voiceReminder: fields[8] as bool? ?? false,
      ringtone: fields[9] as String? ?? 'Default',
      notes: fields[10] as String? ?? '',
      voiceNotePath: fields[11] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, ReminderData obj) {
    writer.writeByte(12); // number of fields
    writer
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.title)
      ..writeByte(2)
      ..write(obj.description)
      ..writeByte(3)
      ..write(obj.date.millisecondsSinceEpoch)
      ..writeByte(4)
      ..write(obj.time.hour)
      ..writeByte(5)
      ..write(obj.time.minute)
      ..writeByte(6)
      ..write(obj.repeat)
      ..writeByte(7)
      ..write(obj.category)
      ..writeByte(8)
      ..write(obj.voiceReminder)
      ..writeByte(9)
      ..write(obj.ringtone)
      ..writeByte(10)
      ..write(obj.notes)
      ..writeByte(11)
      ..write(obj.voiceNotePath);
  }
}

/// Hive adapter for [RepeatOption].
class RepeatOptionAdapter extends TypeAdapter<RepeatOption> {
  @override
  final int typeId = 1;

  @override
  RepeatOption read(BinaryReader reader) {
    return RepeatOption.values[reader.readByte()];
  }

  @override
  void write(BinaryWriter writer, RepeatOption obj) {
    writer.writeByte(obj.index);
  }
}

/// Hive adapter for [ReminderCategory].
class ReminderCategoryAdapter extends TypeAdapter<ReminderCategory> {
  @override
  final int typeId = 2;

  @override
  ReminderCategory read(BinaryReader reader) {
    return ReminderCategory.values[reader.readByte()];
  }

  @override
  void write(BinaryWriter writer, ReminderCategory obj) {
    writer.writeByte(obj.index);
  }
}
