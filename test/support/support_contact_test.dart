import 'package:flutter_test/flutter_test.dart';
import 'package:sanga_ride/model/models.dart';
import 'package:sanga_ride/view/support/support_copy.dart';

SupportContact _contact(Map<String, dynamic> overrides) {
  final home = SupportHome.fromJson({
    'topics': const <Object>[],
    'contact': {
      'phone': '+2347000726242',
      'email': 'support@sangaride.com',
      'hours': '24/7',
      'chatAvailable': true,
      'chatWaitMinutes': 5,
      'emergencyNumber': '112',
      ...overrides,
    },
  });
  return home.contact!;
}

void main() {
  group('support contact (staging shape)', () {
    test('chat available keeps today’s live chat line with the wait time', () {
      final contact = _contact(const {});
      expect(contact.chatAvailable, isTrue);
      expect(contact.chatWaitMinutes, 5);
      expect(contact.email, 'support@sangaride.com');
      expect(SupportCopy.chatSubtitle(contact), 'Chat with our team · about 5 min wait');
      expect(SupportCopy.speakWithTeam(contact.hours), 'Speak with our team · 24/7');
      expect(SupportCopy.phoneMissing(contact), SupportCopy.phoneLineNotOpen);
    });

    test('chat unavailable points to phone and email from the same response', () {
      final contact = _contact(const {'chatAvailable': false});
      expect(contact.chatAvailable, isFalse);
      expect(SupportCopy.liveChatNotAvailable, 'Live chat isn’t available right now');
      expect(SupportCopy.reachUsInstead(contact), 'You can call us on +2347000726242 or email support@sangaride.com.');
      expect(SupportCopy.phoneMissing(contact), isNot(contains('Live chat')));
    });

    test('chat unavailable with only one channel names just that one', () {
      expect(
        SupportCopy.reachUsInstead(_contact(const {'chatAvailable': false, 'email': null})),
        'You can call us on +2347000726242.',
      );
      expect(
        SupportCopy.reachUsInstead(_contact(const {'chatAvailable': false, 'phone': null})),
        'You can email us at support@sangaride.com.',
      );
      expect(
        SupportCopy.reachUsInstead(_contact(const {'chatAvailable': false, 'phone': null, 'email': null})),
        'You can still send us a report.',
      );
    });

    test('a missing chatAvailable is treated as unavailable', () {
      final contact = _contact(const {'chatAvailable': null});
      expect(contact.chatAvailable, isFalse);
    });

    test('a null wait time shows no wait', () {
      final contact = _contact(const {'chatWaitMinutes': null});
      expect(contact.chatWaitMinutes, isNull);
      expect(contact.waitMinutesToShow, isNull);
      expect(SupportCopy.chatSubtitle(contact), 'Chat with our team');
      const chat = SupportChat(id: 'c1', status: ChatStatus.queued, agent: null, queuePosition: 3);
      expect(SupportCopy.waitLine(chat, contact), 'You’re number 3 in line.');
    });

    test('a zero wait time shows no wait', () {
      expect(_contact(const {'chatWaitMinutes': 0}).waitMinutesToShow, isNull);
    });

    test('the queue line shows the wait only when it is sent', () {
      const chat = SupportChat(id: 'c1', status: ChatStatus.queued, agent: null, queuePosition: 1);
      expect(SupportCopy.waitLine(chat, _contact(const {})), 'You’re next in line. About 5 min wait.');
      expect(SupportCopy.waitLine(chat, null), 'You’re next in line.');
    });

    test('empty hours shows no hours', () {
      expect(SupportCopy.speakWithTeam(_contact(const {'hours': null}).hours), 'Speak with our team');
    });
  });
}
