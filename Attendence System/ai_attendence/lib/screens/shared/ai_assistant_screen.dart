import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_config.dart';
import '../../config/app_theme.dart';
import '../../providers/ai_chat_provider.dart';
import '../../providers/auth_provider.dart';
import '../../models/user_model.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/daydream_widgets.dart';

class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({super.key});

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  final _msgCtrl = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  void _onSendMsg(String text) {
    if (text.trim().isNotEmpty) {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final ai = Provider.of<AiChatProvider>(context, listen: false);
      final user = auth.currentUser;
      final isFaculty = user?.isFaculty ?? (user?.role == UserRole.faculty);
      final id = isFaculty
          ? (user?.facultyId ?? user?.id ?? 'faculty')
          : (user?.id.isNotEmpty == true
              ? user!.id
              : (user?.studentId ?? user?.rollNumber ?? 'student'));
      final role = isFaculty ? 'faculty' : 'student';

      ai.sendMessage(text, studentId: id, role: role);
      _msgCtrl.clear();

      Future.delayed(const Duration(milliseconds: 150), () {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ai = Provider.of<AiChatProvider>(context);
    final auth = Provider.of<AuthProvider>(context);
    final user = auth.currentUser;
    final isFaculty = user?.isFaculty ?? (user?.role == UserRole.faculty);
    final nameParts = (user?.name ?? '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    final firstName = nameParts.isNotEmpty ? nameParts.first : '';
    final greetingText = isFaculty
        ? (firstName.isNotEmpty
            ? "Hello $firstName! I'm ${AppConfig.agentName}, your class assistant."
            : "Hello! I'm ${AppConfig.agentName}, your class assistant.")
        : (firstName.isNotEmpty
            ? "Hi $firstName! I'm ${AppConfig.agentName}, your attendance buddy."
            : "Hi! I'm ${AppConfig.agentName}, your attendance buddy.");
    final dark = AppTheme.isDark(context);
    final canPop = Navigator.canPop(context);

    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: AppTheme.getBackground(context),
        body: Builder(
          builder: (bodyContext) {
            final bottomInset = MediaQuery.of(bodyContext).padding.bottom;
            return SafeArea(
              top: false,
              bottom: false,
              child: Column(
            children: [
              DaydreamTopBar(
                eyebrow: "${AppConfig.appName.toUpperCase()} ASSISTANT",
                title: AppConfig.agentName,
                showBack: canPop,
                actions: [
                  GlassIconButton(
                    icon: Icons.refresh_rounded,
                    tooltip: "Clear chat",
                    onTap: () => ai.clearChat(),
                  ),
                ],
              ),

              // Single-line Greeting Banner
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: CustomCard(
                  isGlass: true,
                  borderRadius: AppTheme.radiusLg,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      CategoryGradientCircle(
                        icon: Icons.auto_awesome_outlined,
                        colors: [AppTheme.primary, AppTheme.aiPurple],
                        size: 38,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          greetingText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.bodySm(context)
                              .copyWith(fontSize: 13, fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Messages List
              Expanded(
                child: ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                  itemCount: ai.messages.length,
                  itemBuilder: (ctx, idx) {
                    final msg = ai.messages[idx];
                    final isUser = msg.isUser;

                    return Align(
                      alignment:
                          isUser ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.78,
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 13),
                        decoration: BoxDecoration(
                          gradient: isUser
                              ? const LinearGradient(
                                  colors: [AppTheme.primary, Color(0xFF9AA8EE)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                )
                              : null,
                          color: isUser
                              ? null
                              : (dark
                                  ? const Color(0xFF1A2438).withOpacity(0.75)
                                  : Colors.white.withOpacity(0.68)),
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(20),
                            topRight: const Radius.circular(20),
                            bottomLeft: Radius.circular(isUser ? 20 : 6),
                            bottomRight: Radius.circular(isUser ? 6 : 20),
                          ),
                          border: isUser
                              ? null
                              : Border.all(
                                  color: AppTheme.getBorder(context),
                                ),
                          boxShadow: isUser
                              ? AppTheme.shadowPrimaryCta(dark)
                              : AppTheme.shadowCardResting(dark),
                        ),
                        child: Text(
                          msg.text,
                          style: AppTheme.bodyMd(context).copyWith(
                            fontSize: 14,
                            color: isUser
                                ? Colors.white
                                : AppTheme.getTextPrimary(context),
                            height: 1.4,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Typing Indicator
              if (ai.isTyping)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 6),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppTheme.primary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        "${AppConfig.agentName} is replying...",
                        style: AppTheme.bodySm(context).copyWith(
                            fontSize: 12, fontStyle: FontStyle.italic),
                      ),
                    ],
                  ),
                ),

              // Suggested Questions (Horizontal Scroll)
              SizedBox(
                height: 42,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  itemCount: ai.suggestedQuestions.length,
                  itemBuilder: (ctx, i) {
                    final q = ai.suggestedQuestions[i];
                    return Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: ActionChip(
                        shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(AppTheme.radiusPill)),
                        label: Text(
                          q,
                          style: AppTheme.labelMd(context)
                              .copyWith(fontSize: 11.5),
                        ),
                        backgroundColor: dark
                            ? Colors.white.withOpacity(0.08)
                            : Colors.white.withOpacity(0.65),
                        side: BorderSide(color: AppTheme.getBorder(context)),
                        onPressed: () => _onSendMsg(q),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),

              // Input Bar
              Padding(
                padding: EdgeInsets.fromLTRB(20, 4, 20, bottomInset + 10),
                child: CustomCard(
                  isGlass: true,
                  borderRadius: AppTheme.radiusXl,
                  padding: const EdgeInsets.fromLTRB(16, 4, 6, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _msgCtrl,
                          textInputAction: TextInputAction.send,
                          onSubmitted: _onSendMsg,
                          style: AppTheme.bodyMd(context),
                          decoration: InputDecoration(
                            hintText: "Message ${AppConfig.agentName} about attendance...",
                            hintStyle:
                                AppTheme.bodySm(context).copyWith(fontSize: 13),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 4, vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        decoration: BoxDecoration(
                          color: AppTheme.primary,
                          shape: BoxShape.circle,
                          boxShadow: AppTheme.shadowPrimaryCta(dark),
                        ),
                        child: IconButton(
                          icon: const Icon(Icons.send_rounded,
                              size: 19, color: Colors.white),
                          onPressed: () => _onSendMsg(_msgCtrl.text),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
          },
        ),
      ),
    );
  }
}
