abstract class FeedbackRepository {
  Future<bool> submitFeedback({
    required String category,
    required String message,
    int? rating,
    String? senderEmail,
  });
}
