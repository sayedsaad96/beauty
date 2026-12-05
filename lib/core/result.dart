class Result<T extends Object, E extends Object> {
  const Result.success(T this.value) : error = null;
  const Result.failure(E this.error) : value = null;

  final T? value;
  final E? error;
  bool get isSuccess => error == null;
}
