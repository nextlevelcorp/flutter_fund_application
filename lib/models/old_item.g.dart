// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'old_item.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class OldItemAdapter extends TypeAdapter<OldItem> {
  @override
  final int typeId = 1;

  @override
  OldItem read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return OldItem(
      key: fields[0] as String,
      code: fields[1] as String,
      name: fields[2] as String,
      purchaseAmount: fields[3] as double,
      returnAmount: fields[4] as double,
      percentageReturn: fields[5] as double,
      purchaseDate: fields[6] as String,
      sellDate: fields[7] as String,
    );
  }

  @override
  void write(BinaryWriter writer, OldItem obj) {
    writer
      ..writeByte(8)
      ..writeByte(0)
      ..write(obj.key)
      ..writeByte(1)
      ..write(obj.code)
      ..writeByte(2)
      ..write(obj.name)
      ..writeByte(3)
      ..write(obj.purchaseAmount)
      ..writeByte(4)
      ..write(obj.returnAmount)
      ..writeByte(5)
      ..write(obj.percentageReturn)
      ..writeByte(6)
      ..write(obj.purchaseDate)
      ..writeByte(7)
      ..write(obj.sellDate);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OldItemAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
