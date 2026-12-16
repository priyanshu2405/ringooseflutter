import '../../generated/assets.dart';

/// Static content for one onboarding page.
class OnboardingContent {
  const OnboardingContent({
    required this.image,
    required this.title,
    required this.description,
    this.highlights = const [],
  });

  final String image;
  final String title;
  final String description;

  /// Optional bullet points shown below the description.
  final List<String> highlights;
}

const List<OnboardingContent> onboardingPages = [
  OnboardingContent(
    image: Assets.icPngOnboarding2,
    title: 'THE PROBLEM',
    description:
        'People who travel, work offsite, or interact with clients in the '
        'field often face uncertain safety risks, yet many current tools are '
        'fragmented, slow to activate, or not designed for real-world incident '
        'response. Employers also need better ways to support employee safety '
        'and demonstrate duty of care, while public safety and emergency '
        'response systems benefit from additional channels that can help users '
        'reach assistance quickly and accurately.',
  ),
  OnboardingContent(
    image: Assets.icPngOnboarding1,
    title: 'OUR SOLUTION',
    description:
        'Ringaroos combines verified location awareness, incident reporting, '
        'and secure cloud-based coordination in one platform. Users can request '
        'assistance, share critical information, and connect to the right '
        'responders or support contacts through a single, streamlined '
        'experience — uniting personal, corporate, and emergency-support use '
        'cases to make help faster and more reliable.',
    highlights: ['Personal Safety', 'Corporate Safety'],
  ),
];
