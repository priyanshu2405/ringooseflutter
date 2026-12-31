import 'dart:io';

import '../../Utils/hive_service.dart';
import '../../generated/assets.dart';

/// Kinds of text block a tour page can contain.
enum TourBlockType {
  /// Regular left-aligned text.
  paragraph,

  /// Centered text (intros and closing notes).
  centeredParagraph,

  /// Bold left-aligned heading, e.g. "Pretend to answer:".
  heading,

  /// Bold centered heading, e.g. "That's it! Simple, isn't it?".
  centeredHeading,

  /// Text with a check mark.
  check,

  /// Bullet point at the normal text indent.
  bullet,

  /// Bullet point nested under a check item or another bullet.
  nestedBullet,
}

/// One block of text on a tour page. [lead] is optional bold text shown
/// before [text] on the same line, e.g. "Note: " or "Example: ".
class TourBlock {
  const TourBlock.paragraph(this.text, {this.lead})
    : type = TourBlockType.paragraph;
  const TourBlock.centeredParagraph(this.text, {this.lead})
    : type = TourBlockType.centeredParagraph;
  const TourBlock.heading(this.text)
    : type = TourBlockType.heading,
      lead = null;
  const TourBlock.centeredHeading(this.text)
    : type = TourBlockType.centeredHeading,
      lead = null;
  const TourBlock.check(this.text, {this.lead}) : type = TourBlockType.check;
  const TourBlock.bullet(this.text, {this.lead}) : type = TourBlockType.bullet;
  const TourBlock.nestedBullet(this.text, {this.lead})
    : type = TourBlockType.nestedBullet;

  final TourBlockType type;
  final String text;
  final String? lead;
}

/// Static content for one tour page.
class TourContent {
  const TourContent({
    required this.image,
    this.title = '',
    this.blocks = const [],
    this.isMockup = false,
  });

  final String image;
  final String title;
  final List<TourBlock> blocks;

  /// True for a full phone screenshot: the title sits above a large image.
  /// False for an illustration shown inside a white dashed circle.
  final bool isMockup;
}

/// The Home timer counts minutes on Android and seconds on iPhone (1–60).
final String _timerUnit = Platform.isIOS ? 'seconds' : 'minutes';

/// [whatsapp]: WhatsApp alerts are switched on (see
/// [HiveService.whatsappOffered]); until then the tour leaves it out.
List<TourBlock> _surpriseBlocks(bool whatsapp, bool android) => [
  TourBlock.paragraph(
    'The Ringaroos App then automatically sends the following to your '
    'Emergency Contacts, by ${whatsapp ? 'email, text or WhatsApp' : 'email or text or both'} '
    '- the ways you chose for each contact and your plan includes:',
  ),
  TourBlock.bullet('The 3 pictures or the video'),
  TourBlock.bullet('Your approximate location, with a map'),
  TourBlock.bullet('Your Custom Message'),
  TourBlock.bullet('The time and date the pictures / video were taken'),
  TourBlock.bullet(
    'A link to follow your live location (unless you turned it off)',
  ),
  TourBlock.paragraph(
    android
        ? '“Message Sent” then shows for a few seconds, and Ringaroos closes '
              'to the background, so nothing is left on your screen.'
        : '“Message Sent” then shows for a few seconds, and you’re back on '
              'the main screen.',
  ),
  TourBlock.paragraph(
    'Sharing your live location? It stops by itself after the time you '
    'picked, or tap “Stop sharing” on the main screen at any time.',
    lead: 'Note: ',
  ),
];

const TourBlock _dataNote = TourBlock.centeredParagraph(
  'Note: Always ensure you have active data or Wi-Fi service when using the '
  'App, as the Ringaroos message may be delayed or not sent at all.',
);

const List<TourBlock> _cameraBlocks = [
  TourBlock.paragraph(
    'The Ringaroos App will automatically start the outwards-facing camera '
    '(No flash, so be in a reasonably well-lit area)',
  ),
  TourBlock.heading('Focus camera'),
  TourBlock.paragraph(
    'The camera automatically snaps three pictures or records a short five '
    'seconds video with sound - whichever you picked with “Photo / Video” '
    'at the bottom of the main screen',
  ),
  TourBlock.paragraph(
    'Changed your mind? Tap “Reject Call” before the message is sent, and '
    'nothing is sent.',
    lead: 'Note: ',
  ),
];

/// The tour pages, in order. The number of page dots follows this list.
List<TourContent> get tourPages => buildTourPages(
  whatsapp: HiveService.whatsappOffered,
  android: !Platform.isIOS,
);

/// [android]: Android-only parts (Show Calls Full Screen, closing to the
/// background); iPhone users get the iPhone way instead.
List<TourContent> buildTourPages({
  required bool whatsapp,
  bool android = true,
}) => [
  const TourContent(
    image: Assets.icPngTour1,
    title: 'ABOUT RINGAROOS APP',
    blocks: [
      TourBlock.centeredParagraph(
        'Ringaroos, pronounced “Ring Ah Ruse” uses a Fake Phone Call, a Fake '
        'Alarm or a Fake Event reminder as a Ruse to help get you out of '
        'sticky situations.',
      ),
      TourBlock.heading('When you pretend to answer, it automatically'),
      TourBlock.check(
        'Turns on the phone’s outwards facing camera (you’re able to focus '
        'camera on your chosen subject or object)',
      ),
      TourBlock.check('Snaps three pics or a short video without flash.'),
      TourBlock.check(
        'Sends the pics or video to your emergency contact/s, along with your',
      ),
      TourBlock.nestedBullet('Personal pre-written emergency message.'),
      TourBlock.nestedBullet('Your approximate location with a map.'),
      TourBlock.nestedBullet('Time and date pics/video taken.'),
      TourBlock.nestedBullet('Your live location, if you choose to share it.'),
    ],
  ),
  const TourContent(
    image: Assets.icPngTour2,
    title: 'SUGGESTED SITUATIONS FOR\nUSING RINGAROOS',
    blocks: [
      TourBlock.check('A First “Date” with a stranger'),
      TourBlock.check(
        'Buying / Selling items from a stranger from an online Ad etc.',
      ),
      TourBlock.check(
        'Meeting a stranger for a Real Estate Transaction in an isolated '
        'location and/or after hours',
      ),
      TourBlock.check(
        'Meeting with someone you’ve never met before for a business '
        'transaction',
      ),
      TourBlock.check('You feel your safety could be compromised'),
      TourBlock.check('Getting out of a meeting or a tense situation'),
      TourBlock.check('Keeping tabs on your kids for ensuring their safety'),
      TourBlock.check('Any other situation you feel you may need it'),
      TourBlock.paragraph(
        'If you don’t wish to activate the camera, decline the Fake Call '
        'like you would a regular call, swipe the notification away, or '
        'just let it ring. The camera will not activate, and no message is '
        'sent to your emergency contacts',
        lead: 'Note: ',
      ),
    ],
  ),
  TourContent(
    image: Assets.icPngTour3,
    title: 'SETTING UP\nTHE RINGAROOS APP',
    blocks: [
      TourBlock.paragraph(
        'Before using the Ringaroos App for the first time, go to “Settings” '
        'and set up the following:',
      ),
      TourBlock.heading('Add Contacts:'),
      TourBlock.bullet('Add at least one contact (may add up to 3).'),
      TourBlock.bullet(
        'Choose how the Ringaroos Emergency Message reaches each contact: '
        '${whatsapp ? 'email, text, WhatsApp or a mix' : 'email, text or both'}',
      ),
      TourBlock.bullet(
        'Phone numbers must be from the same country as your own number. '
        'Your contacts don’t need to confirm anything.',
      ),
      TourBlock.bullet(
        'Free Trial: email only. Paid plan: '
        '${whatsapp ? 'text, email and WhatsApp' : 'text and email'}, up to '
        'your plan’s monthly limits, which start again on your plan’s '
        'renewal day each month',
      ),
      TourBlock.paragraph(
        'Note: We suggest that you advise your Emergency Contact/s to expect '
        'the Ringaroos Message in the event you have an emergency',
      ),
      TourBlock.heading('A. Fake Caller’s Name:'),
      TourBlock.bullet(
        'Place any name here that helps you identify it as the Ringaroos Fake '
        'Call.',
      ),
      TourBlock.nestedBullet(
        'Mom, Dad, Jane H, Harry D. etc.',
        lead: 'Example: ',
      ),
      TourBlock.heading('B. Custom Message:'),
      TourBlock.paragraph(
        'Place whatever message you wish to send to your emergency contact/s '
        '(if you leave it, “I need urgent help” is sent). This message will '
        'be sent along with the',
      ),
      TourBlock.bullet('3 pics or video taken when you answer.'),
      TourBlock.bullet('The time and date pictures/video taken.'),
      TourBlock.bullet('Your approximate location (with a map).'),
      TourBlock.heading('C. Choose Ringtone:'),
      TourBlock.bullet('Pick the ringtone for the Fake Call and Fake Alarm.'),
      TourBlock.heading('D. Live Location:'),
      TourBlock.bullet(
        'Your contacts can follow your live location from the first '
        'message. It’s on unless you turn it off - here or on the main '
        'screen before each call - and you pick for how long (15 minutes '
        'to 12 hours).',
      ),
      TourBlock.heading('E. Alarm & Event Names:'),
      TourBlock.bullet(
        'Pick what the Fake Alarm and the Fake Event reminder say, or let '
        'Ringaroos use a different one each time.',
      ),
      if (android) ...[
        TourBlock.heading('F. Show Calls Full Screen:'),
        TourBlock.bullet(
          'Turn it on so the Fake Call and Fake Alarm fill the screen, and '
          'the Fake Event reminder stays on screen, even while you’re using '
          'your phone.',
        ),
      ] else ...[
        TourBlock.heading('F. iPhone notifications:'),
        TourBlock.bullet(
          'In your iPhone’s Settings → Notifications → Ringaroos, allow '
          'notifications and sounds, and set Banner Style to “Persistent” so '
          'the Fake Event reminder stays on screen until you tap it.',
        ),
      ],
    ],
  ),
  const TourContent(
    image: Assets.icPngTour4,
    title: 'SETTINGS',
    isMockup: true,
  ),
  const TourContent(
    image: Assets.icPngTour5,
    title: 'OPTION 1:\nIMMEDIATE FAKE CALL',
    blocks: [
      TourBlock.paragraph(
        'Find yourself in a situation where you might need to remove '
        'yourself or secretly capture images or video of the situation?',
      ),
      TourBlock.check(
        'Select “Call” at the top of the main screen, then “Call Now” to '
        'start the Ringaroos Fake Call immediately.',
      ),
      TourBlock.nestedBullet(
        'Phone rings as if you’re receiving a real phone call',
      ),
      TourBlock.heading('Note:'),
      TourBlock.bullet(
        'The name you placed in the “Fake Caller’s Name” field in “Settings” '
        'will be displayed as the Caller for the incoming Fake Call',
      ),
      TourBlock.bullet(
        'Use whatever strategy you feel will not arouse suspicion when '
        'capturing images',
      ),
      TourBlock.heading('Pretend to answer (swipe up):'),
      ..._cameraBlocks,
    ],
  ),
  TourContent(
    image: Assets.icPngTour6,
    title: 'SURPRISE!',
    blocks: [
      ..._surpriseBlocks(whatsapp, android),
      TourBlock.centeredHeading('That’s it! Simple, isn’t it?'),
      _dataNote,
    ],
  ),
  const TourContent(
    image: Assets.icPngTour7,
    title: 'IMMEDIATE FAKE CALL',
    isMockup: true,
  ),
  TourContent(
    image: Assets.icPngTour8,
    title: 'OPTION 2:\nSCHEDULED FAKE CALL',
    blocks: [
      const TourBlock.paragraph(
        'Think you may find yourself in any of the situations where you may '
        'need to remove yourself and/or secretly capture images or video of '
        'the interaction?',
      ),
      TourBlock.heading(
        'Then, schedule a Fake Call for up to 60 $_timerUnit out',
      ),
      const TourBlock.paragraph(
        'Then pretend to answer the Fake Call when the phone rings after '
        'scheduled time, and the Ringaroos APP secretly snaps pics or '
        'video-records the incident',
      ),
    ],
  ),
  const TourContent(
    image: Assets.icPngTour9,
    title: 'SCHEDULED FAKE CALL',
    isMockup: true,
  ),
  const TourContent(
    image: Assets.icPngTour10,
    title: 'SET THE TIMER FOR SCHEDULED\nFAKE CALL',
    isMockup: true,
  ),
  TourContent(
    image: Assets.icPngTour11,
    title: 'HOW?',
    blocks: [
      const TourBlock.heading('Select “Set Call Timer”'),
      TourBlock.paragraph(
        'First rotate the Ringaroos Timer to the number of $_timerUnit (from '
        '1 to 60) you wish to delay the Fake Call, then select “Set Call '
        'Timer” and “Confirm”',
      ),
      const TourBlock.heading('App rings at scheduled time'),
      TourBlock.paragraph(
        'Note: Once the Fake Call is scheduled, the main screen shows when '
        'it will ring (“Call scheduled for 5:51 PM”), with a “Cancel” '
        'button if you no longer need it. '
        '${android ? 'Ringaroos then closes to the background. ' : ''}'
        'Continue using your device as needed, or lock it - the Fake Call '
        'still rings on time.',
      ),
      const TourBlock.heading(
        'When scheduled fake Call rings, pretend to answer',
      ),
      ..._cameraBlocks,
    ],
  ),
  TourContent(
    image: Assets.icPngTour12,
    title: 'SURPRISE!',
    blocks: [..._surpriseBlocks(whatsapp, android), _dataNote],
  ),
  TourContent(
    image: Assets.icPngTour8,
    title: 'OPTION 3:\nFAKE ALARM OR FAKE EVENT',
    blocks: [
      TourBlock.paragraph(
        'A phone call isn’t always the best excuse. Select “Alarm” or '
        '“Event” at the top of the main screen instead. Both work right '
        'away or with the timer, just like the Fake Call.',
      ),
      TourBlock.heading('Fake Alarm: “Alarm Now” or “Set Alarm Timer”'),
      TourBlock.bullet(
        'Your phone rings like an alarm clock, with the time and the '
        'alarm’s name on the screen (“Wake up”, or your own in Settings → '
        'Alarm & Event Names)',
      ),
      TourBlock.bullet(
        'Tap “Snooze” or “Dismiss” - either one starts the camera and sends '
        'the message, just like answering the Fake Call',
      ),
      TourBlock.heading('Fake Event: “Notify Now” or “Set Event Timer”'),
      TourBlock.bullet(
        'A normal-looking reminder pops up with a sound: “Team Meeting - '
        'Starts in 5 minutes”, or your own text. '
        '${android ? 'With “Show Calls Full Screen” on, it stays at the top of the screen until you tap or swipe it.' : 'With Banner Style set to “Persistent”, it stays at the top of the screen until you tap it.'}',
      ),
      TourBlock.bullet(
        'Tap the reminder - the camera starts and the message is sent',
      ),
      TourBlock.paragraph(
        'Swipe the alarm or reminder away, or ignore it, and nothing is '
        'sent.',
        lead: 'Note: ',
      ),
      TourBlock.paragraph(
        'On some phones the reminder doesn’t show on the lock screen until '
        'you turn on “Lock screen notifications” for Ringaroos in your '
        'phone’s settings.',
        lead: 'Tip: ',
      ),
      TourBlock.centeredHeading('That’s it! Simple, isn’t it?'),
    ],
  ),
];
