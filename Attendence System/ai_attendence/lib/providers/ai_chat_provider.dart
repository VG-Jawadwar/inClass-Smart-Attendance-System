import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../config/app_config.dart';
import '../models/chat_message.dart';
import '../services/api_service.dart';

class AiChatProvider with ChangeNotifier {
  final List<ChatMessageModel> _messages = [];
  bool _isTyping = false;

  List<ChatMessageModel> get messages => _messages;
  bool get isTyping => _isTyping;

  final List<String> suggestedQuestions = [
    "What is the attendance requirement?",
    "How can I mark attendance?",
    "How do I register my face?",
    "Where can I view attendance history?",
    "What happens if location verification fails?",
  ];

  AiChatProvider() {
    _addInitialGreeting();
  }

  void _addInitialGreeting() {
    _messages.add(
      ChatMessageModel(
        id: const Uuid().v4(),
        text: "Hi! I'm ${AppConfig.agentName}, your ${AppConfig.appName} assistant. Ask me anything about attendance, active sessions, or eligibility.",
        isUser: false,
        timestamp: DateTime.now(),
      ),
    );
  }

  void clearChat() {
    _messages.clear();
    _addInitialGreeting();
    notifyListeners();
  }

  Future<void> sendMessage(String text, {required String studentId, String role = 'student'}) async {
    if (text.trim().isEmpty) return;

    final userMsg = ChatMessageModel(
      id: const Uuid().v4(),
      text: text.trim(),
      isUser: true,
      timestamp: DateTime.now(),
    );

    _messages.add(userMsg);
    _isTyping = true;
    notifyListeners();

    try {
      final userId = studentId.isNotEmpty
          ? studentId
          : (role == 'faculty' ? 'faculty' : 'student');
      final chatSessionId = 'chat_$userId';

      final webhookRes = await ApiService.sendAiChatMessage(
        query: text.trim(),
        studentId: userId,
        role: role,
        chatSessionId: chatSessionId,
      );

      String aiReply;
      if (webhookRes['reply'] != null && webhookRes['reply'].toString().trim().isNotEmpty) {
        aiReply = webhookRes['reply'].toString().trim();
      } else {
        aiReply = "${AppConfig.agentName} is currently unable to reach the assistant server. Please check your internet connection and try again.";
      }

      _messages.add(
        ChatMessageModel(
          id: const Uuid().v4(),
          text: aiReply,
          isUser: false,
          timestamp: DateTime.now(),
        ),
      );
    } catch (_) {
      _messages.add(
        ChatMessageModel(
          id: const Uuid().v4(),
          text: "Unable to connect to ${AppConfig.agentName} right now. Please check your internet connection.",
          isUser: false,
          timestamp: DateTime.now(),
        ),
      );
    } finally {
      _isTyping = false;
      notifyListeners();
    }
  }
}
