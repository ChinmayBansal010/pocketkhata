import 'package:firebase_database/firebase_database.dart';
import '../models/government_holiday.dart';

class GovernmentHolidayService {
  static const String officialSourceUrl =
      'https://gad.delhi.gov.in/sites/default/files/gad/circulars-orders/holidays_2027_gnctd_1.pdf';
  static const String officialNotificationReference =
      'F. No. 53/866/GAD/CN/2026/7021-7064';

  final DatabaseReference _rootRef = FirebaseDatabase.instance
      .ref()
      .child('sharedData')
      .child('delhiGovernmentHolidays');

  DatabaseReference get _holidaysRef => _rootRef.child('holidays');
  DatabaseReference get _historyRef => _rootRef.child('history');

  Stream<List<GovernmentHoliday>> get holidaysStream =>
      _holidaysRef.onValue.map((event) {
        final data = event.snapshot.value;
        if (data is! Map) return <GovernmentHoliday>[];
        return data.entries
            .where((entry) => entry.value is Map)
            .map(
              (entry) => GovernmentHoliday.fromMap(
                entry.key.toString(),
                entry.value as Map,
              ),
            )
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
      });

  Stream<List<Map<String, dynamic>>> get allHistoryStream =>
      _historyRef.onValue.map((event) {
        final data = event.snapshot.value;
        if (data is! Map) return <Map<String, dynamic>>[];
        final entries =
            data.entries
                .where((entry) => entry.value is Map)
                .map((entry) {
                  final value = Map<String, dynamic>.from(entry.value as Map);
                  value['id'] = entry.key.toString();
                  return value;
                })
                .toList();
        entries.sort(
          (a, b) => ((b['changedAt'] as num?)?.toInt() ?? 0).compareTo(
            (a['changedAt'] as num?)?.toInt() ?? 0,
          ),
        );
        return entries;
      });

  Stream<List<Map<String, dynamic>>> historyStream(String holidayId) =>
      _historyRef.onValue.map((event) {
        final data = event.snapshot.value;
        if (data is! Map) return <Map<String, dynamic>>[];
        final entries =
            data.entries
                .where(
                  (entry) =>
                      entry.value is Map &&
                      (entry.value as Map)['holidayId']?.toString() == holidayId,
                )
                .map((entry) {
                  final value = Map<String, dynamic>.from(entry.value as Map);
                  value['id'] = entry.key.toString();
                  return value;
                })
                .toList();
        entries.sort(
          (a, b) => ((b['changedAt'] as num?)?.toInt() ?? 0).compareTo(
            (a['changedAt'] as num?)?.toInt() ?? 0,
          ),
        );
        return entries;
      });

  Future<void> ensureSeeded() async {
    final snapshot = await _holidaysRef.get();
    if (snapshot.exists) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    final seed = <String, dynamic>{};
    for (final item in _seedEntries) {
      final id = item[0]!;
      seed[id] = {
        'id': id,
        'title': item[1],
        'date': item[2],
        'category': item[3],
        'status': 'active',
        'notificationReference': officialNotificationReference,
        'sourceUrl': officialSourceUrl,
        'createdBy': 'official-seed',
        'updatedBy': 'official-seed',
        'createdAt': now,
        'updatedAt': now,
      };
    }

    await _holidaysRef.runTransaction((currentData) {
      if (currentData == null) {
        return Transaction.success(seed);
      }
      return Transaction.abort();
    });
  }

  Future<GovernmentHoliday> saveHoliday({
    required GovernmentHoliday holiday,
    required String uid,
  }) async {
    final reference =
        holiday.id.isEmpty ? _holidaysRef.push() : _holidaysRef.child(holiday.id);
    final id = reference.key!;
    final oldSnapshot = await reference.get();
    final oldValue =
        oldSnapshot.value is Map
            ? Map<String, dynamic>.from(oldSnapshot.value as Map)
            : null;
    final now = DateTime.now().millisecondsSinceEpoch;
    final saved = holiday.copyWith(
      id: id,
      createdBy:
          oldValue?['createdBy']?.toString().isNotEmpty == true
              ? oldValue!['createdBy'].toString()
              : uid,
      updatedBy: uid,
      createdAt: (oldValue?['createdAt'] as num?)?.toInt() ?? now,
      updatedAt: now,
      sourceUrl:
          holiday.sourceUrl.isEmpty
              ? officialSourceUrl
              : holiday.sourceUrl,
    );

    await reference.set(saved.toMap());
    await _writeHistory(
      holidayId: id,
      action: oldValue == null ? 'added' : 'updated',
      changedBy: uid,
      oldValue: oldValue,
      newValue: saved.toMap(),
    );
    return saved;
  }

  Future<void> setCancelled({
    required GovernmentHoliday holiday,
    required bool cancelled,
    required String uid,
  }) async {
    final reference = _holidaysRef.child(holiday.id);
    final oldValue = holiday.toMap();
    final now = DateTime.now().millisecondsSinceEpoch;
    final updated = holiday.copyWith(
      status: cancelled ? 'cancelled' : 'active',
      updatedBy: uid,
      updatedAt: now,
    );
    await reference.set(updated.toMap());
    await _writeHistory(
      holidayId: holiday.id,
      action: cancelled ? 'cancelled' : 'restored',
      changedBy: uid,
      oldValue: oldValue,
      newValue: updated.toMap(),
    );
  }

  Future<void> _writeHistory({
    required String holidayId,
    required String action,
    required String changedBy,
    required Map<String, dynamic>? oldValue,
    required Map<String, dynamic> newValue,
  }) async {
    final id = _historyRef.push().key!;
    await _historyRef.child(id).set({
      'holidayId': holidayId,
      'action': action,
      'changedBy': changedBy,
      'changedAt': DateTime.now().millisecondsSinceEpoch,
      'oldValue': oldValue,
      'newValue': newValue,
    });
  }

  static const List<List<String>> _seedEntries = [
    ['2027_gazetted_01', 'Republic Day', '2027-01-26', 'Gazetted'],
    ['2027_gazetted_02', 'Id-ul-Fitr', '2027-03-10', 'Gazetted'],
    ['2027_gazetted_03', 'Holi', '2027-03-23', 'Gazetted'],
    ['2027_gazetted_04', 'Good Friday', '2027-03-26', 'Gazetted'],
    ['2027_gazetted_05', 'Ram Navami', '2027-04-15', 'Gazetted'],
    ['2027_gazetted_06', 'Mahavir Jayanti', '2027-04-19', 'Gazetted'],
    ['2027_gazetted_07', 'Id-ul-Zuha (Bakrid)', '2027-05-17', 'Gazetted'],
    ['2027_gazetted_08', 'Budha Purnima', '2027-05-20', 'Gazetted'],
    ['2027_gazetted_09', 'Muharram', '2027-06-16', 'Gazetted'],
    ['2027_gazetted_10', 'Independence Day', '2027-08-15', 'Gazetted'],
    [
      '2027_gazetted_11',
      'Milad-un-Nabi or Id-e-Milad (Prophet Mohammad’s Birthday)',
      '2027-08-15',
      'Gazetted',
    ],
    ['2027_gazetted_12', 'Janmashtami (Vaishnav)', '2027-08-25', 'Gazetted'],
    [
      '2027_gazetted_13',
      'Mahatma Gandhi’s Birthday',
      '2027-10-02',
      'Gazetted',
    ],
    ['2027_gazetted_14', 'Dussehra (Vijaya Dashmi)', '2027-10-09', 'Gazetted'],
    [
      '2027_gazetted_15',
      'Maharishi Valmiki’s Birthday',
      '2027-10-15',
      'Gazetted',
    ],
    ['2027_gazetted_16', 'Diwali (Deepavali)', '2027-10-29', 'Gazetted'],
    ['2027_gazetted_17', 'Guru Nanak’s Birthday', '2027-11-14', 'Gazetted'],
    ['2027_gazetted_18', 'Christmas Day', '2027-12-25', 'Gazetted'],
    ['2027_restricted_01', 'New Year’s Day', '2027-01-01', 'Restricted'],
    [
      '2027_restricted_02',
      'Makar Sankranti / Magha Bihu',
      '2027-01-14',
      'Restricted',
    ],
    [
      '2027_restricted_03',
      'Pongal, Guru Gobind Singh’s Birthday',
      '2027-01-15',
      'Restricted',
    ],
    [
      '2027_restricted_04',
      'Sri Panchami, Basant Panchami',
      '2027-02-11',
      'Restricted',
    ],
    ['2027_restricted_05', 'Shiva Ji Jayanti', '2027-02-19', 'Restricted'],
    [
      '2027_restricted_06',
      'Guru Ravi Das’s Birthday',
      '2027-02-20',
      'Restricted',
    ],
    [
      '2027_restricted_07',
      'Swami Dayananda Saraswati’s Birthday',
      '2027-03-02',
      'Restricted',
    ],
    ['2027_restricted_08', 'Jamat-Ul-Vida', '2027-03-05', 'Restricted'],
    ['2027_restricted_09', 'Maha Shivratri', '2027-03-06', 'Restricted'],
    [
      '2027_restricted_10',
      'Holika Dahan, Dolyatra',
      '2027-03-22',
      'Restricted',
    ],
    ['2027_restricted_11', 'Easter Sunday', '2027-03-28', 'Restricted'],
    [
      '2027_restricted_12',
      'Chaitra Sukladi / Gudi Padava / Ugadi / Cheti Chand / 1st Navratra',
      '2027-04-07',
      'Restricted',
    ],
    [
      '2027_restricted_13',
      'Vaisakhi / Vishu / Meshadi (Tamil New Year’s Day)',
      '2027-04-14',
      'Restricted',
    ],
    [
      '2027_restricted_14',
      'Vaisakhadi (Bengal) / Bahag Bihu (Assam)',
      '2027-04-15',
      'Restricted',
    ],
    [
      '2027_restricted_15',
      'Guru Rabindranath Tagore’s Birthday',
      '2027-05-09',
      'Restricted',
    ],
    ['2027_restricted_16', 'Rath Yatra', '2027-07-05', 'Restricted'],
    [
      '2027_restricted_17',
      'Parsi New Year’s day / Navroz',
      '2027-08-15',
      'Restricted',
    ],
    ['2027_restricted_18', 'Raksha Bandhan', '2027-08-17', 'Restricted'],
    [
      '2027_restricted_19',
      'Ganesh Chaturthi / Vinayak Chaturthi',
      '2027-09-04',
      'Restricted',
    ],
    ['2027_restricted_20', 'Onam or Thiru Onam Day', '2027-09-12', 'Restricted'],
    ['2027_restricted_21', 'Dusshera (Saptami)', '2027-10-06', 'Restricted'],
    ['2027_restricted_22', 'Dusshera (Mahashtami)', '2027-10-07', 'Restricted'],
    ['2027_restricted_23', 'Dusshera (Mahanavmi)', '2027-10-08', 'Restricted'],
    [
      '2027_restricted_24',
      'Karaka Chaturthi (Karwa Chouth)',
      '2027-10-18',
      'Restricted',
    ],
    ['2027_restricted_25', 'Naraka Chaturdasi', '2027-10-28', 'Restricted'],
    ['2027_restricted_26', 'Govardhan Puja', '2027-10-30', 'Restricted'],
    ['2027_restricted_27', 'Bhai Duj', '2027-10-31', 'Restricted'],
    [
      '2027_restricted_28',
      'Pratihar Shashthi or Surya Shashthi (Chhath Puja)',
      '2027-11-04',
      'Restricted',
    ],
    [
      '2027_restricted_29',
      'Guru Teg Bahadur’s Martyrdom Day',
      '2027-11-24',
      'Restricted',
    ],
    [
      '2027_restricted_30',
      'Hazarat Ali’s Birthday',
      '2027-12-12',
      'Restricted',
    ],
    ['2027_restricted_31', 'Christmas Eve', '2027-12-24', 'Restricted'],
  ];
}
