class CounterEntity {
  final int value;

  const CounterEntity({this.value = 0});

  CounterEntity increment() => CounterEntity(value: value + 1);
}
