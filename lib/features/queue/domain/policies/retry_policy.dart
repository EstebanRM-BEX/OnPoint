sealed class DeliveryFailure {
  const DeliveryFailure();
}

class ApiUnreachable extends DeliveryFailure {
  const ApiUnreachable();
}

class ApiRejected extends DeliveryFailure {
  const ApiRejected(this.statusCode);
  final int? statusCode;
}

class OperationUnknown extends DeliveryFailure {
  const OperationUnknown();
}

enum RetryDecision {
  retry,
  retryAndStop,
  fail,
  failAndStop;

  bool get fails => this == fail || this == failAndStop;
  bool get stopsRelease => this == retryAndStop || this == failAndStop;
}

class RetryPolicy {
  const RetryPolicy({this.maxAttempts = defaultMaxAttempts});
  static const int defaultMaxAttempts = 5;
  final int maxAttempts;

  RetryDecision decide(DeliveryFailure failure, {required int attempts}) {
    final exhausted = attempts >= maxAttempts;
    return switch (failure) {
      ApiUnreachable() =>
        exhausted ? RetryDecision.failAndStop : RetryDecision.retryAndStop,
      ApiRejected(:final statusCode) when isRetryable(statusCode) =>
        exhausted ? RetryDecision.fail : RetryDecision.retry,
      ApiRejected() => RetryDecision.fail,
      OperationUnknown() => RetryDecision.fail,
    };
  }

  static bool isRetryable(int? statusCode) =>
      statusCode == null ||
      statusCode == 408 ||
      statusCode == 429 ||
      statusCode >= 500;
}
