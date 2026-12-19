import 'package:flutter/material.dart';
import '../config/app_theme.dart';

class StepIndicator extends StatelessWidget {
  final int currentStep;
  final int totalSteps;
  final List<String> stepTitles;

  const StepIndicator({
    super.key,
    required this.currentStep,
    this.totalSteps = 3,
    required this.stepTitles,
  });

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);
    final inactiveCircle = dark
        ? Colors.white.withOpacity(0.08)
        : Colors.white.withOpacity(0.45);
    final inactiveText = AppTheme.getTextMuted(context);

    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (int index = 0; index < totalSteps; index++) ...[
              Builder(
                builder: (context) {
                  final isCompleted = index < currentStep;
                  final isCurrent = index == currentStep;

                  Color circleColor = inactiveCircle;
                  Color textColor = inactiveText;

                  if (isCompleted) {
                    circleColor = AppTheme.presentGreen;
                    textColor = Colors.white;
                  } else if (isCurrent) {
                    circleColor = AppTheme.primary;
                    textColor = Colors.white;
                  }

                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: circleColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isCurrent || isCompleted
                            ? Colors.white.withOpacity(0.60)
                            : AppTheme.getBorder(context),
                      ),
                      boxShadow: isCurrent ? AppTheme.shadowPrimaryCta(dark) : null,
                    ),
                    child: Center(
                      child: isCompleted
                          ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                          : Text(
                              '${index + 1}',
                              style: AppTheme.labelMd(context, color: textColor)
                                  .copyWith(fontSize: 12),
                            ),
                    ),
                  );
                },
              ),
              if (index < totalSteps - 1)
                Expanded(
                  child: Container(
                    height: 2,
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      gradient: index < currentStep
                          ? const LinearGradient(
                              colors: [AppTheme.presentGreen, AppTheme.primary],
                            )
                          : LinearGradient(
                              colors: [
                                AppTheme.primary.withOpacity(0.25),
                                AppTheme.secondary.withOpacity(0.55),
                              ],
                            ),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: dark
                ? Colors.white.withOpacity(0.08)
                : Colors.white.withOpacity(0.55),
            borderRadius: BorderRadius.circular(AppTheme.radiusPill),
            border: Border.all(color: AppTheme.getBorder(context)),
          ),
          child: Text(
            "STEP ${currentStep + 1} OF $totalSteps • ${stepTitles[currentStep < stepTitles.length ? currentStep : 0].toUpperCase()}",
            style: AppTheme.labelUppercase(context, color: AppTheme.primary),
          ),
        ),
      ],
    );
  }
}
