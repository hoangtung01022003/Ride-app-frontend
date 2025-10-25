import 'dart:async';

class AppInitializer {
  static const Duration _defaultTimeout = Duration(seconds: 5);

  /// Thực hiện operation với timeout để tránh blocking app
  static Future<T?> executeWithTimeout<T>(
    Future<T> operation, {
    Duration? timeout,
    T? fallbackValue,
    String? operationName,
  }) async {
    try {
      final result = await operation.timeout(
        timeout ?? _defaultTimeout,
        onTimeout: () {
          print('⏰ Operation timeout: ${operationName ?? 'Unknown operation'}');
          if (fallbackValue != null) {
            return fallbackValue;
          }
          throw TimeoutException(
            'Operation timeout',
            timeout ?? _defaultTimeout,
          );
        },
      );
      return result;
    } catch (e) {
      print('❌ Operation failed: ${operationName ?? 'Unknown'} - $e');
      return fallbackValue;
    }
  }

  /// Thực hiện multiple operations song song với timeout
  static Future<List<T?>> executeMultipleWithTimeout<T>(
    List<Future<T>> operations, {
    Duration? timeout,
    List<T?>? fallbackValues,
    List<String>? operationNames,
  }) async {
    final results = <T?>[];

    for (int i = 0; i < operations.length; i++) {
      final operation = operations[i];
      final fallback = fallbackValues?.elementAtOrNull(i);
      final name = operationNames?.elementAtOrNull(i) ?? 'Operation $i';

      final result = await executeWithTimeout<T>(
        operation,
        timeout: timeout,
        fallbackValue: fallback,
        operationName: name,
      );

      results.add(result);
    }

    return results;
  }

  /// Helper để delay với check mounted state
  static Future<void> safeDelay(
    Duration duration, {
    bool Function()? shouldContinue,
  }) async {
    if (shouldContinue != null && !shouldContinue()) {
      return;
    }

    await Future.delayed(duration);

    if (shouldContinue != null && !shouldContinue()) {
      return;
    }
  }
}
