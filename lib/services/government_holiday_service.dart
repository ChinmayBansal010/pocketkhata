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
            data.entries.where((entry) => entry.value is Map).map((entry) {
              final value = Map<String, dynamic>.from(entry.value as Map);
              value['id'] = entry.key.toString();
              return value;
            }).toList();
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
                      (entry.value as Map)['holidayId']?.toString() ==
                          holidayId,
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
    final now = DateTime.now().millisecondsSinceEpoch;
    final seed = <String, dynamic>{};

    for (final item in _seedEntries) {
      final id = item[0];
      final year = int.parse(id.substring(0, 4));
      seed[id] = {
        'id': id,
        'title': item[1],
        'date': item[2],
        'category': item[3],
        'status': 'active',
        'notificationReference': _notificationReferenceForYear(year),
        'sourceUrl': _sourceUrlForYear(year),
        'createdBy': 'official-seed',
        'updatedBy': 'official-seed',
        'createdAt': now,
        'updatedAt': now,
      };
    }

    await _holidaysRef.runTransaction((currentData) {
      final existing = <String, dynamic>{};
      if (currentData is Map) {
        for (final entry in currentData.entries) {
          existing[entry.key.toString()] = entry.value;
        }
      }

      var changed = false;
      for (final entry in seed.entries) {
        if (!existing.containsKey(entry.key)) {
          existing[entry.key] = entry.value;
          changed = true;
        }
      }

      if (!changed) return Transaction.abort();
      return Transaction.success(existing);
    });
  }

  String _notificationReferenceForYear(int year) {
    switch (year) {
      case 2002:
        return 'Central Government (Delhi/New Delhi) • DoPT OM No. 12/6/2001-JCA';
      case 2003:
        return 'Central Government (Delhi/New Delhi) • DoPT OM No. 12/4/2002-JCA';
      case 2007:
        return 'Central Government (Delhi/New Delhi) • DoPT OM No. 12/2/2006-JCA';
      case 2008:
        return 'Central Government (Delhi/New Delhi) • DoPT OM No. 12/1/2007-JCA';
      case 2009:
        return 'Central Government (Delhi/New Delhi) • DoPT OM F.No.12/11/2008-JCA';
      case 2011:
        return 'Delhi Government GAD notification • F.29/1/2010/GAD/CN/4315-4359';
      case 2016:
        return 'Central Government (Delhi/New Delhi) • DoPT OM F.No.12/7/2015-JCA-2';
      case 2012:
        return 'Delhi Government GAD notification • F.29/1/2011/GAD/CN/III/1077-1128';
      case 2013:
        return 'Delhi Government GAD notification • F.29/2/2012/GAD/CN/III/3325-3372';
      case 2010:
        return 'Delhi Government notification • F. No. F.29/1/2009/GAD/CN/Pt-I/3124-31';
      case 2014:
        return 'Delhi Government notification • F.53/12/2013/GAD/CN/dsgadii/3942-3991';
      case 2015:
        return 'Delhi Government notification • F.53/1/2014/GAD/CN/dsgad/IF/2350-2345';
      case 2017:
        return 'Delhi Government notification • F.53/22/2016/GAD/CN';
      case 2018:
        return 'Delhi Gazette notification • F.53/99/2017/GAD/CN/3456-3504';
      case 2019:
        return 'Delhi Government notification • F.53/211/GAD/CN/2018/4397-4445';
      case 2020:
        return 'F. No. 53/296/GAD/CN/2019/4662-4710';
      case 2021:
        return 'F. No. 53/401/GAD/CN/2020/3327-3375';
      case 2022:
        return 'F.53/461/GAD/CN/2021/4090-4138';
      case 2023:
        return 'F. No. 53/538/GAD/CN/2022/2128-2173';
      case 2024:
        return 'F. No. 53/627/GAD/CN/2023/2023-2258';
      case 2025:
        return 'F. No. 53/689/GAD/CN/2024-25/2018-2064';
      case 2026:
        return 'F. No. 53/812/GAD/CN/2025/4540-4576';
      case 2027:
        return 'F. No. 53/866/GAD/CN/2026/7021-7064';
      default:
        return officialNotificationReference;
    }
  }

  String _sourceUrlForYear(int year) {
    switch (year) {
      case 2002:
      case 2003:
        return 'https://www.scribd.com/document/1050451626/HOLIDAY-POLICY-HOURS-OF-WORK';
      case 2007:
        return 'https://www.scribd.com/document/921146658/Govt-Holiday-List-07';
      case 2008:
        return 'https://www.referencer.in/Files/Holidays2008.pdf';
      case 2009:
        return 'https://www.referencer.in/Files/Holidays2009.pdf';
      case 2011:
        return 'https://it.delhigovt.nic.in/writereaddata/Cir201152278.01.2010.pdf';
      case 2016:
        return 'https://www.staffnews.in/2015/06/list-of-holidays-2016-for-central-govt-office-delhi.html';
      case 2012:
        return 'https://it.delhigovt.nic.in/writereaddata/Cir20121311.pdf';
      case 2013:
        return 'https://it.delhigovt.nic.in/writereaddata/Cir201352803.pdf';
      case 2010:
        return 'https://it.delhigovt.nic.in/writereaddata/egaz2011811.pdf';
      case 2014:
        return 'https://it.delhigovt.nic.in/writereaddata/cir2014521112.pdf';
      case 2015:
        return 'https://delhi.gov.in/sites/default/files/documents/Government-NCT-Delhi-Holiday2015.pdf';
      case 2017:
        return 'https://delhi.gov.in/sites/default/files/documents/Government-2017_0.pdf';
      case 2018:
        return 'https://it.delhigovt.nic.in/writereaddata/egaz2017812.pdf';
      case 2019:
        return 'https://it.delhigovt.nic.in/writereaddata/egaz20188110.pdf';
      case 2020:
        return 'https://delhi.gov.in/sites/default/files/documents/Gazetted-Holiday-2020.pdf';
      case 2021:
        return 'https://delhi.gov.in/sites/default/files/documents/Gazzeted_holiday_2021.pdf';
      case 2022:
        return 'https://www.edudel.nic.in/upload/upload_2021_22/129_dt_25022022.pdf';
      case 2023:
        return 'https://egazette.gov.in/WriteReadData/2022/240398.pdf';
      case 2024:
        return 'https://egazette.gov.in/WriteReadData/2023/249564.pdf';
      case 2025:
        return 'https://egazette.gov.in/WriteReadData/2024/258677.pdf';
      case 2026:
        return 'https://egazette.gov.in/WriteReadData/2025/268239.pdf';
      case 2027:
        return 'https://gad.delhi.gov.in/sites/default/files/gad/circulars-orders/holidays_2027_gnctd_1.pdf';
      default:
        return officialSourceUrl;
    }
  }

  Future<GovernmentHoliday> saveHoliday({
    required GovernmentHoliday holiday,
    required String uid,
  }) async {
    final reference =
        holiday.id.isEmpty
            ? _holidaysRef.push()
            : _holidaysRef.child(holiday.id);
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
          holiday.sourceUrl.isEmpty ? officialSourceUrl : holiday.sourceUrl,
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
    ['2002_gazetted_01', 'Republic Day', '2002-01-26', 'Gazetted'],
    ['2002_gazetted_02', 'Id-ul-Zuha (Bakrid)', '2002-02-23', 'Gazetted'],
    ['2002_gazetted_03', 'Maha Shivaratri', '2002-03-12', 'Gazetted'],
    ['2002_gazetted_04', 'Muharram', '2002-03-25', 'Gazetted'],
    ['2002_gazetted_05', 'Good Friday', '2002-03-29', 'Gazetted'],
    ['2002_gazetted_06', 'Mahavir Jayanti', '2002-04-25', 'Gazetted'],
    ['2002_gazetted_07', 'Milad-Un-Nabi', '2002-05-25', 'Gazetted'],
    ['2002_gazetted_08', 'Buddha Purnima', '2002-05-26', 'Gazetted'],
    ['2002_gazetted_09', 'Independence Day', '2002-08-15', 'Gazetted'],
    ['2002_gazetted_10', 'Janmashtami', '2002-08-30', 'Gazetted'],
    ['2002_gazetted_11', 'Mahatma Gandhi’s Birthday', '2002-10-02', 'Gazetted'],
    ['2002_gazetted_12', 'Dussehra (Mahanavami)', '2002-10-14', 'Gazetted'],
    ['2002_gazetted_13', 'Dussehra (Vijaya Dashami)', '2002-10-15', 'Gazetted'],
    ['2002_gazetted_14', 'Diwali (Deepavali)', '2002-11-04', 'Gazetted'],
    ['2002_gazetted_15', 'Guru Nanak’s Birthday', '2002-11-19', 'Gazetted'],
    ['2002_gazetted_16', 'Id-ul-Fitr', '2002-12-06', 'Gazetted'],
    ['2002_gazetted_17', 'Christmas Day', '2002-12-25', 'Gazetted'],
    ['2003_gazetted_01', 'Republic Day', '2003-01-26', 'Gazetted'],
    ['2003_gazetted_02', 'Id-ul-Zuha (Bakrid)', '2003-02-12', 'Gazetted'],
    ['2003_gazetted_03', 'Muharram', '2003-03-14', 'Gazetted'],
    ['2003_gazetted_04', 'Holi', '2003-03-19', 'Gazetted'],
    ['2003_gazetted_05', 'Ram Navami', '2003-04-11', 'Gazetted'],
    ['2003_gazetted_06', 'Mahavir Jayanti', '2003-04-15', 'Gazetted'],
    ['2003_gazetted_07', 'Good Friday', '2003-04-18', 'Gazetted'],
    ['2003_gazetted_08', 'Milad-Un-Nabi', '2003-05-14', 'Gazetted'],
    ['2003_gazetted_09', 'Buddha Purnima', '2003-05-16', 'Gazetted'],
    ['2003_gazetted_10', 'Independence Day', '2003-08-15', 'Gazetted'],
    ['2003_gazetted_11', 'Janmashtami', '2003-08-20', 'Gazetted'],
    ['2003_gazetted_12', 'Mahatma Gandhi’s Birthday', '2003-10-02', 'Gazetted'],
    ['2003_gazetted_13', 'Dussehra (Vijaya Dashami)', '2003-10-04', 'Gazetted'],
    ['2003_gazetted_14', 'Diwali (Deepavali)', '2003-10-25', 'Gazetted'],
    ['2003_gazetted_15', 'Guru Nanak’s Birthday', '2003-11-08', 'Gazetted'],
    ['2003_gazetted_16', 'Id-ul-Fitr', '2003-11-26', 'Gazetted'],
    ['2003_gazetted_17', 'Christmas Day', '2003-12-25', 'Gazetted'],
    ['2007_gazetted_01', 'Id-ul-Zuha (Bakrid)', '2007-01-01', 'Gazetted'],
    ['2007_gazetted_02', 'Republic Day', '2007-01-26', 'Gazetted'],
    ['2007_gazetted_03', 'Muharram', '2007-01-30', 'Gazetted'],
    ['2007_gazetted_04', 'Maha Shivaratri', '2007-02-16', 'Gazetted'],
    ['2007_gazetted_05', 'Ram Navami', '2007-03-27', 'Gazetted'],
    ['2007_gazetted_06', 'Mahavir Jayanti', '2007-03-31', 'Gazetted'],
    ['2007_gazetted_07', 'Milad-Un-Nabi', '2007-04-01', 'Gazetted'],
    ['2007_gazetted_08', 'Good Friday', '2007-04-06', 'Gazetted'],
    ['2007_gazetted_09', 'Buddha Purnima', '2007-05-02', 'Gazetted'],
    ['2007_gazetted_10', 'Independence Day', '2007-08-15', 'Gazetted'],
    ['2007_gazetted_11', 'Janmashtami', '2007-09-04', 'Gazetted'],
    ['2007_gazetted_12', 'Mahatma Gandhi’s Birthday', '2007-10-02', 'Gazetted'],
    ['2007_gazetted_13', 'Id-ul-Fitr', '2007-10-14', 'Gazetted'],
    ['2007_gazetted_14', 'Dussehra (Vijaya Dashami)', '2007-10-27', 'Gazetted'],
    ['2007_gazetted_15', 'Diwali (Deepavali)', '2007-11-09', 'Gazetted'],
    ['2007_gazetted_16', 'Guru Nanak’s Birthday', '2007-11-24', 'Gazetted'],
    ['2007_gazetted_17', 'Id-ul-Zuha (Bakrid)', '2007-12-21', 'Gazetted'],
    ['2007_gazetted_18', 'Christmas Day', '2007-12-25', 'Gazetted'],
    ['2008_gazetted_01', 'Muharram', '2008-01-19', 'Gazetted'],
    ['2008_gazetted_02', 'Republic Day', '2008-01-26', 'Gazetted'],
    ['2008_gazetted_03', 'Maha Shivaratri', '2008-03-06', 'Gazetted'],
    ['2008_gazetted_04', 'Milad-Un-Nabi or Id-E-Milad', '2008-03-21', 'Gazetted'],
    ['2008_gazetted_05', 'Good Friday', '2008-03-21', 'Gazetted'],
    ['2008_gazetted_06', 'Holi', '2008-03-22', 'Gazetted'],
    ['2008_gazetted_07', 'Ram Navami (Vaishnava)', '2008-04-14', 'Gazetted'],
    ['2008_gazetted_08', 'Mahavir Jayanti', '2008-04-18', 'Gazetted'],
    ['2008_gazetted_09', 'Buddha Purnima', '2008-05-20', 'Gazetted'],
    ['2008_gazetted_10', 'Independence Day', '2008-08-15', 'Gazetted'],
    ['2008_gazetted_11', 'Mahatma Gandhi’s Birthday', '2008-10-02', 'Gazetted'],
    ['2008_gazetted_12', 'Id-ul-Fitr', '2008-10-02', 'Gazetted'],
    ['2008_gazetted_13', 'Dussehra (Vijaya Dashami)', '2008-10-09', 'Gazetted'],
    ['2008_gazetted_14', 'Diwali (Deepavali)', '2008-10-28', 'Gazetted'],
    ['2008_gazetted_15', 'Guru Nanak’s Birthday', '2008-11-13', 'Gazetted'],
    ['2008_gazetted_16', 'Id-ul-Zuha (Bakrid)', '2008-12-09', 'Gazetted'],
    ['2008_gazetted_17', 'Christmas Day', '2008-12-25', 'Gazetted'],
    ['2009_gazetted_01', 'Muharram', '2009-01-08', 'Gazetted'],
    ['2009_gazetted_02', 'Republic Day', '2009-01-26', 'Gazetted'],
    ['2009_gazetted_03', 'Milad-Un-Nabi or Id-E-Milad', '2009-03-10', 'Gazetted'],
    ['2009_gazetted_04', 'Holi (Dola Yatra)', '2009-03-11', 'Gazetted'],
    ['2009_gazetted_05', 'Ram Navami', '2009-04-03', 'Gazetted'],
    ['2009_gazetted_06', 'Mahavir Jayanti', '2009-04-07', 'Gazetted'],
    ['2009_gazetted_07', 'Good Friday', '2009-04-10', 'Gazetted'],
    ['2009_gazetted_08', 'Buddha Purnima', '2009-05-09', 'Gazetted'],
    ['2009_gazetted_09', 'Janmashtami (Vaishnava)', '2009-08-14', 'Gazetted'],
    ['2009_gazetted_10', 'Independence Day', '2009-08-15', 'Gazetted'],
    ['2009_gazetted_11', 'Id-ul-Fitr', '2009-09-21', 'Gazetted'],
    ['2009_gazetted_12', 'Dussehra (Vijaya Dashami)', '2009-09-28', 'Gazetted'],
    ['2009_gazetted_13', 'Mahatma Gandhi’s Birthday', '2009-10-02', 'Gazetted'],
    ['2009_gazetted_14', 'Diwali (Deepavali)', '2009-10-17', 'Gazetted'],
    ['2009_gazetted_15', 'Guru Nanak’s Birthday', '2009-11-02', 'Gazetted'],
    ['2009_gazetted_16', 'Id-ul-Zuha (Bakrid)', '2009-11-28', 'Gazetted'],
    ['2009_gazetted_17', 'Christmas Day', '2009-12-25', 'Gazetted'],
    ['2009_gazetted_18', 'Muharram', '2009-12-28', 'Gazetted'],
    ['2011_gazetted_01', 'Republic Day', '2011-01-26', 'Gazetted'],
    ['2011_gazetted_02', 'Milad-Un-Nabi or Id-E-Milad', '2011-02-16', 'Gazetted'],
    ['2011_gazetted_03', 'Maha Shivaratri', '2011-03-02', 'Gazetted'],
    ['2011_gazetted_04', 'Ram Navami', '2011-04-12', 'Gazetted'],
    ['2011_gazetted_05', 'Mahavir Jayanti', '2011-04-16', 'Gazetted'],
    ['2011_gazetted_06', 'Good Friday', '2011-04-22', 'Gazetted'],
    ['2011_gazetted_07', 'Buddha Purnima', '2011-05-17', 'Gazetted'],
    ['2011_gazetted_08', 'Independence Day', '2011-08-15', 'Gazetted'],
    ['2011_gazetted_09', 'Janmashtami (Vaishnava)', '2011-08-22', 'Gazetted'],
    ['2011_gazetted_10', 'Id-ul-Fitr', '2011-08-31', 'Gazetted'],
    ['2011_gazetted_11', 'Mahatma Gandhi’s Birthday', '2011-10-02', 'Gazetted'],
    ['2011_gazetted_12', 'Dussehra (Vijaya Dashami)', '2011-10-06', 'Gazetted'],
    ['2011_gazetted_13', 'Maharishi Valmiki’s Birthday', '2011-10-11', 'Gazetted'],
    ['2011_gazetted_14', 'Diwali (Deepavali)', '2011-10-26', 'Gazetted'],
    ['2011_gazetted_15', 'Id-ul-Zuha (Bakrid)', '2011-11-07', 'Gazetted'],
    ['2011_gazetted_16', 'Guru Nanak’s Birthday', '2011-11-10', 'Gazetted'],
    ['2011_gazetted_17', 'Muharram', '2011-12-06', 'Gazetted'],
    ['2011_gazetted_18', 'Christmas Day', '2011-12-25', 'Gazetted'],
    ['2016_gazetted_01', 'Republic Day', '2016-01-26', 'Gazetted'],
    ['2016_gazetted_02', 'Holi', '2016-03-24', 'Gazetted'],
    ['2016_gazetted_03', 'Good Friday', '2016-03-25', 'Gazetted'],
    ['2016_gazetted_04', 'Ram Navami', '2016-04-15', 'Gazetted'],
    ['2016_gazetted_05', 'Mahavir Jayanti', '2016-04-20', 'Gazetted'],
    ['2016_gazetted_06', 'Buddha Purnima', '2016-05-21', 'Gazetted'],
    ['2016_gazetted_07', 'Id-ul-Fitr', '2016-07-06', 'Gazetted'],
    ['2016_gazetted_08', 'Independence Day', '2016-08-15', 'Gazetted'],
    ['2016_gazetted_09', 'Janmashtami', '2016-08-25', 'Gazetted'],
    ['2016_gazetted_10', 'Id-ul-Zuha (Bakrid)', '2016-09-12', 'Gazetted'],
    ['2016_gazetted_11', 'Mahatma Gandhi’s Birthday', '2016-10-02', 'Gazetted'],
    ['2016_gazetted_12', 'Dussehra', '2016-10-11', 'Gazetted'],
    ['2016_gazetted_13', 'Muharram', '2016-10-12', 'Gazetted'],
    ['2016_gazetted_14', 'Diwali (Deepavali)', '2016-10-30', 'Gazetted'],
    ['2016_gazetted_15', 'Guru Nanak’s Birthday', '2016-11-14', 'Gazetted'],
    ['2016_gazetted_16', 'Milad-Un-Nabi or Id-E-Milad', '2016-12-13', 'Gazetted'],
    ['2016_gazetted_17', 'Christmas Day', '2016-12-25', 'Gazetted'],
    ['2012_gazetted_01', 'Republic Day', '2012-01-26', 'Gazetted'],
    ['2012_gazetted_02', 'Milad-Un-Nabi or Id-E-Milad', '2012-02-05', 'Gazetted'],
    ['2012_gazetted_03', 'Maha Shivaratri', '2012-02-20', 'Gazetted'],
    ['2012_gazetted_04', 'Holi', '2012-03-08', 'Gazetted'],
    ['2012_gazetted_05', 'Mahavir Jayanti', '2012-04-05', 'Gazetted'],
    ['2012_gazetted_06', 'Good Friday', '2012-04-06', 'Gazetted'],
    ['2012_gazetted_07', 'Buddha Purnima', '2012-05-06', 'Gazetted'],
    ['2012_gazetted_08', 'Janmashtami (Vaishnava)', '2012-08-10', 'Gazetted'],
    ['2012_gazetted_09', 'Independence Day', '2012-08-15', 'Gazetted'],
    ['2012_gazetted_10', 'Id-ul-Fitr', '2012-08-20', 'Gazetted'],
    ['2012_gazetted_11', 'Mahatma Gandhi’s Birthday', '2012-10-02', 'Gazetted'],
    ['2012_gazetted_12', 'Dussehra (Vijaya Dashami)', '2012-10-24', 'Gazetted'],
    ['2012_gazetted_13', 'Id-ul-Zuha (Bakrid)', '2012-10-27', 'Gazetted'],
    ['2012_gazetted_14', 'Maharishi Valmiki’s Birthday', '2012-10-29', 'Gazetted'],
    ['2012_gazetted_15', 'Diwali (Deepavali)', '2012-11-13', 'Gazetted'],
    ['2012_gazetted_16', 'Muharram', '2012-11-25', 'Gazetted'],
    ['2012_gazetted_17', 'Guru Nanak’s Birthday', '2012-11-28', 'Gazetted'],
    ['2012_gazetted_18', 'Christmas Day', '2012-12-25', 'Gazetted'],
    ['2013_gazetted_01', 'Milad-Un-Nabi or Id-E-Milad', '2013-01-25', 'Gazetted'],
    ['2013_gazetted_02', 'Republic Day', '2013-01-26', 'Gazetted'],
    ['2013_gazetted_03', 'Holi', '2013-03-27', 'Gazetted'],
    ['2013_gazetted_04', 'Good Friday', '2013-03-29', 'Gazetted'],
    ['2013_gazetted_05', 'Ram Navami', '2013-04-19', 'Gazetted'],
    ['2013_gazetted_06', 'Mahavir Jayanti', '2013-04-24', 'Gazetted'],
    ['2013_gazetted_07', 'Buddha Purnima', '2013-05-25', 'Gazetted'],
    ['2013_gazetted_08', 'Id-ul-Fitr', '2013-08-09', 'Gazetted'],
    ['2013_gazetted_09', 'Independence Day', '2013-08-15', 'Gazetted'],
    ['2013_gazetted_10', 'Janmashtami (Vaishnava)', '2013-08-28', 'Gazetted'],
    ['2013_gazetted_11', 'Mahatma Gandhi’s Birthday', '2013-10-02', 'Gazetted'],
    ['2013_gazetted_12', 'Dussehra (Vijaya Dashami)', '2013-10-13', 'Gazetted'],
    ['2013_gazetted_13', 'Id-ul-Zuha (Bakrid)', '2013-10-16', 'Gazetted'],
    ['2013_gazetted_14', 'Maharishi Valmiki’s Birthday', '2013-10-18', 'Gazetted'],
    ['2013_gazetted_15', 'Diwali (Deepavali)', '2013-11-03', 'Gazetted'],
    ['2013_gazetted_16', 'Muharram', '2013-11-14', 'Gazetted'],
    ['2013_gazetted_17', 'Guru Nanak’s Birthday', '2013-11-17', 'Gazetted'],
    ['2013_gazetted_18', 'Christmas Day', '2013-12-25', 'Gazetted'],
    ['2010_gazetted_01', 'Republic Day', '2010-01-26', 'Gazetted'],
    ['2010_gazetted_02', 'Milad-un-Nabi', '2010-02-27', 'Gazetted'],
    ['2010_gazetted_03', 'Holi', '2010-03-01', 'Gazetted'],
    ['2010_gazetted_04', 'Ram Navami', '2010-03-24', 'Gazetted'],
    ['2010_gazetted_05', 'Mahavir Jayanti', '2010-03-28', 'Gazetted'],
    ['2010_gazetted_06', 'Good Friday', '2010-04-02', 'Gazetted'],
    ['2010_gazetted_07', 'Buddha Purnima', '2010-05-27', 'Gazetted'],
    ['2010_gazetted_08', 'Independence Day', '2010-08-15', 'Gazetted'],
    ['2010_gazetted_09', 'Janmashtami', '2010-09-02', 'Gazetted'],
    ['2010_gazetted_10', 'Id-ul-Fitr', '2010-09-11', 'Gazetted'],
    ['2010_gazetted_11', 'Mahatma Gandhi’s Birthday', '2010-10-02', 'Gazetted'],
    ['2010_gazetted_12', 'Dussehra', '2010-10-17', 'Gazetted'],
    ['2010_gazetted_13', 'Maharishi Valmiki’s Birthday', '2010-10-22', 'Gazetted'],
    ['2010_gazetted_14', 'Diwali (Deepavali)', '2010-11-05', 'Gazetted'],
    ['2010_gazetted_15', 'Id-ul-Zuha (Bakrid)', '2010-11-17', 'Gazetted'],
    ['2010_gazetted_16', 'Guru Nanak’s Birthday', '2010-11-21', 'Gazetted'],
    ['2010_gazetted_17', 'Muharram', '2010-12-17', 'Gazetted'],
    ['2010_gazetted_18', 'Christmas Day', '2010-12-25', 'Gazetted'],
    ['2014_gazetted_01', 'Milad-un-Nabi', '2014-01-14', 'Gazetted'],
    ['2014_gazetted_02', 'Republic Day', '2014-01-26', 'Gazetted'],
    ['2014_gazetted_03', 'Holi', '2014-03-17', 'Gazetted'],
    ['2014_gazetted_04', 'Ram Navami', '2014-04-08', 'Gazetted'],
    ['2014_gazetted_05', 'Mahavir Jayanti', '2014-04-13', 'Gazetted'],
    ['2014_gazetted_06', 'Good Friday', '2014-04-18', 'Gazetted'],
    ['2014_gazetted_07', 'Buddha Purnima', '2014-05-14', 'Gazetted'],
    ['2014_gazetted_08', 'Id-ul-Fitr', '2014-07-29', 'Gazetted'],
    ['2014_gazetted_09', 'Independence Day', '2014-08-15', 'Gazetted'],
    ['2014_gazetted_10', 'Janmashtami (Vaishnava)', '2014-08-18', 'Gazetted'],
    ['2014_gazetted_11', 'Mahatma Gandhi’s Birthday', '2014-10-02', 'Gazetted'],
    ['2014_gazetted_12', 'Dussehra', '2014-10-03', 'Gazetted'],
    ['2014_gazetted_13', 'Id-ul-Zuha (Bakrid)', '2014-10-06', 'Gazetted'],
    ['2014_gazetted_14', 'Maharishi Valmiki’s Birthday', '2014-10-08', 'Gazetted'],
    ['2014_gazetted_15', 'Diwali (Deepavali)', '2014-10-23', 'Gazetted'],
    ['2014_gazetted_16', 'Muharram', '2014-11-04', 'Gazetted'],
    ['2014_gazetted_17', 'Guru Nanak’s Birthday', '2014-11-06', 'Gazetted'],
    ['2014_gazetted_18', 'Christmas Day', '2014-12-25', 'Gazetted'],
    ['2015_gazetted_01', 'Milad-un-Nabi', '2015-01-04', 'Gazetted'],
    ['2015_gazetted_02', 'Republic Day', '2015-01-26', 'Gazetted'],
    ['2015_gazetted_03', 'Holi', '2015-03-06', 'Gazetted'],
    ['2015_gazetted_04', 'Ram Navami', '2015-03-28', 'Gazetted'],
    ['2015_gazetted_05', 'Mahavir Jayanti', '2015-04-02', 'Gazetted'],
    ['2015_gazetted_06', 'Good Friday', '2015-04-03', 'Gazetted'],
    ['2015_gazetted_07', 'Buddha Purnima', '2015-05-04', 'Gazetted'],
    ['2015_gazetted_08', 'Id-ul-Fitr', '2015-07-18', 'Gazetted'],
    ['2015_gazetted_09', 'Independence Day', '2015-08-15', 'Gazetted'],
    ['2015_gazetted_10', 'Janmashtami', '2015-09-05', 'Gazetted'],
    ['2015_gazetted_11', 'Id-ul-Zuha (Bakrid)', '2015-09-25', 'Gazetted'],
    ['2015_gazetted_12', 'Mahatma Gandhi’s Birthday', '2015-10-02', 'Gazetted'],
    ['2015_gazetted_13', 'Dussehra', '2015-10-22', 'Gazetted'],
    ['2015_gazetted_14', 'Muharram', '2015-10-24', 'Gazetted'],
    ['2015_gazetted_15', 'Maharishi Valmiki’s Birthday', '2015-10-27', 'Gazetted'],
    ['2015_gazetted_16', 'Diwali (Deepavali)', '2015-11-11', 'Gazetted'],
    ['2015_gazetted_17', 'Guru Nanak’s Birthday', '2015-11-25', 'Gazetted'],
    ['2015_gazetted_18', 'Milad-un-Nabi', '2015-12-24', 'Gazetted'],
    ['2015_gazetted_19', 'Christmas Day', '2015-12-25', 'Gazetted'],
    ['2017_gazetted_01', 'Republic Day', '2017-01-26', 'Gazetted'],
    ['2017_gazetted_02', 'Maha Shivratri', '2017-02-24', 'Gazetted'],
    ['2017_gazetted_03', 'Holi', '2017-03-13', 'Gazetted'],
    ['2017_gazetted_04', 'Ram Navami', '2017-04-04', 'Gazetted'],
    ['2017_gazetted_05', 'Mahavir Jayanti', '2017-04-09', 'Gazetted'],
    ['2017_gazetted_06', 'Good Friday', '2017-04-14', 'Gazetted'],
    ['2017_gazetted_07', 'Buddha Purnima', '2017-05-10', 'Gazetted'],
    ['2017_gazetted_08', 'Id-ul-Fitr', '2017-06-26', 'Gazetted'],
    ['2017_gazetted_09', 'Independence Day', '2017-08-15', 'Gazetted'],
    ['2017_gazetted_10', 'Id-ul-Zuha (Bakrid)', '2017-09-02', 'Gazetted'],
    ['2017_gazetted_11', 'Dussehra', '2017-09-30', 'Gazetted'],
    ['2017_gazetted_12', 'Muharram', '2017-10-01', 'Gazetted'],
    ['2017_gazetted_13', 'Mahatma Gandhi’s Birthday', '2017-10-02', 'Gazetted'],
    ['2017_gazetted_14', 'Maharishi Valmiki’s Birthday', '2017-10-05', 'Gazetted'],
    ['2017_gazetted_15', 'Diwali (Deepavali)', '2017-10-19', 'Gazetted'],
    ['2017_gazetted_16', 'Guru Nanak’s Birthday', '2017-11-04', 'Gazetted'],
    ['2017_gazetted_17', 'Milad-un-Nabi', '2017-12-02', 'Gazetted'],
    ['2017_gazetted_18', 'Christmas Day', '2017-12-25', 'Gazetted'],
    ['2018_gazetted_01', 'Republic Day', '2018-01-26', 'Gazetted'],
    ['2018_gazetted_02', 'Holi', '2018-03-02', 'Gazetted'],
    ['2018_gazetted_03', 'Mahavir Jayanti', '2018-03-29', 'Gazetted'],
    ['2018_gazetted_04', 'Good Friday', '2018-03-30', 'Gazetted'],
    ['2018_gazetted_05', 'Annual Closing of Bank Accounts', '2018-04-02', 'Gazetted'],
    ['2018_gazetted_06', 'Buddha Purnima', '2018-04-30', 'Gazetted'],
    ['2018_gazetted_07', 'Id-ul-Fitr', '2018-06-16', 'Gazetted'],
    ['2018_gazetted_08', 'Independence Day', '2018-08-15', 'Gazetted'],
    ['2018_gazetted_09', 'Id-ul-Zuha (Bakrid)', '2018-08-22', 'Gazetted'],
    ['2018_gazetted_10', 'Muharram', '2018-09-21', 'Gazetted'],
    ['2018_gazetted_11', 'Mahatma Gandhi’s Birthday', '2018-10-02', 'Gazetted'],
    ['2018_gazetted_12', 'Dussehra', '2018-10-19', 'Gazetted'],
    ['2018_gazetted_13', 'Diwali (Deepavali)', '2018-11-07', 'Gazetted'],
    ['2018_gazetted_14', 'Milad-un-Nabi', '2018-11-21', 'Gazetted'],
    ['2018_gazetted_15', 'Guru Nanak’s Birthday', '2018-11-23', 'Gazetted'],
    ['2018_gazetted_16', 'Christmas Day', '2018-12-25', 'Gazetted'],
    ['2019_gazetted_01', 'Republic Day', '2019-01-26', 'Gazetted'],
    ['2019_gazetted_02', 'Maha Shivaratri', '2019-03-04', 'Gazetted'],
    ['2019_gazetted_03', 'Holi', '2019-03-21', 'Gazetted'],
    ['2019_gazetted_04', 'Mahavir Jayanti', '2019-04-17', 'Gazetted'],
    ['2019_gazetted_05', 'Good Friday', '2019-04-19', 'Gazetted'],
    ['2019_gazetted_06', 'Buddha Purnima', '2019-05-18', 'Gazetted'],
    ['2019_gazetted_07', 'Id-ul-Fitr', '2019-06-05', 'Gazetted'],
    ['2019_gazetted_08', 'Id-ul-Zuha (Bakrid)', '2019-08-12', 'Gazetted'],
    ['2019_gazetted_09', 'Independence Day', '2019-08-15', 'Gazetted'],
    ['2019_gazetted_10', 'Janmashtami', '2019-08-24', 'Gazetted'],
    ['2019_gazetted_11', 'Muharram', '2019-09-10', 'Gazetted'],
    ['2019_gazetted_12', 'Mahatma Gandhi’s Birthday', '2019-10-02', 'Gazetted'],
    ['2019_gazetted_13', 'Dussehra', '2019-10-08', 'Gazetted'],
    ['2019_gazetted_14', 'Maharishi Valmiki’s Birthday', '2019-10-13', 'Gazetted'],
    ['2019_gazetted_15', 'Diwali (Deepavali)', '2019-10-27', 'Gazetted'],
    ['2019_gazetted_16', 'Milad-un-Nabi', '2019-11-10', 'Gazetted'],
    ['2019_gazetted_17', 'Guru Nanak’s Birthday', '2019-11-12', 'Gazetted'],
    ['2019_gazetted_18', 'Christmas Day', '2019-12-25', 'Gazetted'],
    ['2020_gazetted_01', 'Republic Day', '2020-01-26', 'Gazetted'],
    ['2020_gazetted_02', 'Holi', '2020-03-10', 'Gazetted'],
    ['2020_gazetted_03', 'Ram Navami', '2020-04-02', 'Gazetted'],
    ['2020_gazetted_04', 'Mahavir Jayanti', '2020-04-06', 'Gazetted'],
    ['2020_gazetted_05', 'Good Friday', '2020-04-10', 'Gazetted'],
    ['2020_gazetted_06', 'Buddha Purnima', '2020-05-07', 'Gazetted'],
    ['2020_gazetted_07', 'Id-ul-Fitr', '2020-05-25', 'Gazetted'],
    ['2020_gazetted_08', 'Id-ul-Zuha (Bakrid)', '2020-08-01', 'Gazetted'],
    ['2020_gazetted_09', 'Janmashtami', '2020-08-12', 'Gazetted'],
    ['2020_gazetted_10', 'Independence Day', '2020-08-15', 'Gazetted'],
    ['2020_gazetted_11', 'Muharram', '2020-08-30', 'Gazetted'],
    ['2020_gazetted_12', 'Mahatma Gandhi’s Birthday', '2020-10-02', 'Gazetted'],
    ['2020_gazetted_13', 'Dussehra', '2020-10-25', 'Gazetted'],
    ['2020_gazetted_14', 'Milad-un-Nabi or Id-e-Milad', '2020-10-30', 'Gazetted'],
    ['2020_gazetted_15', 'Maharishi Valmiki’s Birthday', '2020-10-31', 'Gazetted'],
    ['2020_gazetted_16', 'Diwali (Deepavali)', '2020-11-14', 'Gazetted'],
    ['2020_gazetted_17', 'Guru Nanak’s Birthday', '2020-11-30', 'Gazetted'],
    ['2020_gazetted_18', 'Christmas Day', '2020-12-25', 'Gazetted'],
    ['2021_gazetted_01', 'Republic Day', '2021-01-26', 'Gazetted'],
    ['2021_gazetted_02', 'Holi', '2021-03-29', 'Gazetted'],
    ['2021_gazetted_03', 'Good Friday', '2021-04-02', 'Gazetted'],
    ['2021_gazetted_04', 'Ram Navami', '2021-04-21', 'Gazetted'],
    ['2021_gazetted_05', 'Mahavir Jayanti', '2021-04-25', 'Gazetted'],
    ['2021_gazetted_06', 'Id-ul-Fitr', '2021-05-14', 'Gazetted'],
    ['2021_gazetted_07', 'Buddha Purnima', '2021-05-26', 'Gazetted'],
    ['2021_gazetted_08', 'Id-ul-Zuha (Bakrid)', '2021-07-21', 'Gazetted'],
    ['2021_gazetted_09', 'Independence Day', '2021-08-15', 'Gazetted'],
    ['2021_gazetted_10', 'Muharram', '2021-08-19', 'Gazetted'],
    ['2021_gazetted_11', 'Janmashtami', '2021-08-30', 'Gazetted'],
    ['2021_gazetted_12', 'Mahatma Gandhi’s Birthday', '2021-10-02', 'Gazetted'],
    ['2021_gazetted_13', 'Dussehra', '2021-10-15', 'Gazetted'],
    ['2021_gazetted_14', 'Milad-un-Nabi or Id-e-Milad', '2021-10-19', 'Gazetted'],
    ['2021_gazetted_15', 'Maharishi Valmiki’s Birthday', '2021-10-20', 'Gazetted'],
    ['2021_gazetted_16', 'Diwali (Deepavali)', '2021-11-04', 'Gazetted'],
    ['2021_gazetted_17', 'Guru Nanak’s Birthday', '2021-11-19', 'Gazetted'],
    ['2021_gazetted_18', 'Christmas Day', '2021-12-25', 'Gazetted'],
    ['2022_gazetted_01', 'Republic Day', '2022-01-26', 'Gazetted'],
    ['2022_gazetted_02', 'Maha Shivratri', '2022-03-01', 'Gazetted'],
    ['2022_gazetted_03', 'Holi', '2022-03-18', 'Gazetted'],
    ['2022_gazetted_04', 'Mahavir Jayanti', '2022-04-14', 'Gazetted'],
    ['2022_gazetted_05', 'Good Friday', '2022-04-15', 'Gazetted'],
    ['2022_gazetted_06', 'Id-ul-Fitr', '2022-05-03', 'Gazetted'],
    ['2022_gazetted_07', 'Buddha Purnima', '2022-05-16', 'Gazetted'],
    ['2022_gazetted_08', 'Id-ul-Zuha (Bakrid)', '2022-07-10', 'Gazetted'],
    ['2022_gazetted_09', 'Muharram', '2022-08-09', 'Gazetted'],
    ['2022_gazetted_10', 'Independence Day', '2022-08-15', 'Gazetted'],
    ['2022_gazetted_11', 'Janmashtami', '2022-08-19', 'Gazetted'],
    ['2022_gazetted_12', 'Mahatma Gandhi’s Birthday', '2022-10-02', 'Gazetted'],
    ['2022_gazetted_13', 'Dussehra', '2022-10-05', 'Gazetted'],
    ['2022_gazetted_14', 'Milad-un-Nabi or Id-e-Milad', '2022-10-09', 'Gazetted'],
    ['2022_gazetted_15', 'Maharishi Valmiki’s Birthday', '2022-10-09', 'Gazetted'],
    ['2022_gazetted_16', 'Diwali (Deepavali)', '2022-10-24', 'Gazetted'],
    ['2022_gazetted_17', 'Guru Nanak’s Birthday', '2022-11-08', 'Gazetted'],
    ['2022_gazetted_18', 'Christmas Day', '2022-12-25', 'Gazetted'],
    ['2023_gazetted_01', 'Republic Day', '2023-01-26', 'Gazetted'],
    ['2023_gazetted_02', 'Holi', '2023-03-08', 'Gazetted'],
    ['2023_gazetted_03', 'Ram Navami', '2023-03-30', 'Gazetted'],
    ['2023_gazetted_04', 'Mahavir Jayanti', '2023-04-04', 'Gazetted'],
    ['2023_gazetted_05', 'Good Friday', '2023-04-07', 'Gazetted'],
    ['2023_gazetted_06', 'Id-ul-Fitr', '2023-04-22', 'Gazetted'],
    ['2023_gazetted_07', 'Buddha Purnima', '2023-05-05', 'Gazetted'],
    ['2023_gazetted_08', 'Id-ul-Zuha (Bakrid)', '2023-06-29', 'Gazetted'],
    ['2023_gazetted_09', 'Muharram', '2023-07-29', 'Gazetted'],
    ['2023_gazetted_10', 'Independence Day', '2023-08-15', 'Gazetted'],
    ['2023_gazetted_11', 'Janmashtami', '2023-09-07', 'Gazetted'],
    ['2023_gazetted_12', 'Milad-un-Nabi or Id-e-Milad', '2023-09-28', 'Gazetted'],
    ['2023_gazetted_13', 'Mahatma Gandhi’s Birthday', '2023-10-02', 'Gazetted'],
    ['2023_gazetted_14', 'Dussehra', '2023-10-24', 'Gazetted'],
    ['2023_gazetted_15', 'Maharishi Valmiki’s Birthday', '2023-10-28', 'Gazetted'],
    ['2023_gazetted_16', 'Diwali (Deepavali)', '2023-11-12', 'Gazetted'],
    ['2023_gazetted_17', 'Guru Nanak’s Birthday', '2023-11-27', 'Gazetted'],
    ['2023_gazetted_18', 'Christmas Day', '2023-12-25', 'Gazetted'],
    ['2024_gazetted_01', 'Republic Day', '2024-01-26', 'Gazetted'],
    ['2024_gazetted_02', 'Holi', '2024-03-25', 'Gazetted'],
    ['2024_gazetted_03', 'Good Friday', '2024-03-29', 'Gazetted'],
    ['2024_gazetted_04', 'Id-ul-Fitr', '2024-04-11', 'Gazetted'],
    ['2024_gazetted_05', 'Ram Navami', '2024-04-17', 'Gazetted'],
    ['2024_gazetted_06', 'Mahavir Jayanti', '2024-04-21', 'Gazetted'],
    ['2024_gazetted_07', 'Buddha Purnima', '2024-05-23', 'Gazetted'],
    ['2024_gazetted_08', 'Id-ul-Zuha (Bakrid)', '2024-06-17', 'Gazetted'],
    ['2024_gazetted_09', 'Muharram', '2024-07-17', 'Gazetted'],
    ['2024_gazetted_10', 'Independence Day', '2024-08-15', 'Gazetted'],
    ['2024_gazetted_11', 'Janmashtami', '2024-08-26', 'Gazetted'],
    ['2024_gazetted_12', 'Milad-un-Nabi or Id-e-Milad', '2024-09-16', 'Gazetted'],
    ['2024_gazetted_13', 'Mahatma Gandhi’s Birthday', '2024-10-02', 'Gazetted'],
    ['2024_gazetted_14', 'Dussehra', '2024-10-12', 'Gazetted'],
    ['2024_gazetted_15', 'Maharishi Valmiki’s Birthday', '2024-10-17', 'Gazetted'],
    ['2024_gazetted_16', 'Diwali (Deepavali)', '2024-10-31', 'Gazetted'],
    ['2024_gazetted_17', 'Guru Nanak’s Birthday', '2024-11-15', 'Gazetted'],
    ['2024_gazetted_18', 'Christmas Day', '2024-12-25', 'Gazetted'],
    ['2025_gazetted_01', 'Republic Day', '2025-01-26', 'Gazetted'],
    ['2025_gazetted_02', 'Maha Shivaratri', '2025-02-26', 'Gazetted'],
    ['2025_gazetted_03', 'Holi', '2025-03-14', 'Gazetted'],
    ['2025_gazetted_04', 'Id-ul-Fitr', '2025-03-31', 'Gazetted'],
    ['2025_gazetted_05', 'Mahavir Jayanti', '2025-04-10', 'Gazetted'],
    ['2025_gazetted_06', 'Good Friday', '2025-04-18', 'Gazetted'],
    ['2025_gazetted_07', 'Buddha Purnima', '2025-05-12', 'Gazetted'],
    ['2025_gazetted_08', 'Id-ul-Zuha (Bakrid)', '2025-06-07', 'Gazetted'],
    ['2025_gazetted_09', 'Muharram', '2025-07-06', 'Gazetted'],
    ['2025_gazetted_10', 'Independence Day', '2025-08-15', 'Gazetted'],
    ['2025_gazetted_11', 'Janmashtami', '2025-08-16', 'Gazetted'],
    ['2025_gazetted_12', 'Milad-un-Nabi or Id-e-Milad', '2025-09-05', 'Gazetted'],
    ['2025_gazetted_13', 'Mahatma Gandhi’s Birthday', '2025-10-02', 'Gazetted'],
    ['2025_gazetted_14', 'Dussehra', '2025-10-02', 'Gazetted'],
    ['2025_gazetted_15', 'Maharishi Valmiki’s Birthday', '2025-10-07', 'Gazetted'],
    ['2025_gazetted_16', 'Diwali (Deepavali)', '2025-10-20', 'Gazetted'],
    ['2025_gazetted_17', 'Guru Nanak’s Birthday', '2025-11-05', 'Gazetted'],
    ['2025_gazetted_18', 'Christmas Day', '2025-12-25', 'Gazetted'],
    ['2026_gazetted_01', 'Republic Day', '2026-01-26', 'Gazetted'],
    ['2026_gazetted_02', 'Holi', '2026-03-04', 'Gazetted'],
    ['2026_gazetted_03', 'Id-ul-Fitr', '2026-03-21', 'Gazetted'],
    ['2026_gazetted_04', 'Ram Navami', '2026-03-26', 'Gazetted'],
    ['2026_gazetted_05', 'Mahavir Jayanti', '2026-03-31', 'Gazetted'],
    ['2026_gazetted_06', 'Good Friday', '2026-04-03', 'Gazetted'],
    ['2026_gazetted_07', 'Buddha Purnima', '2026-05-01', 'Gazetted'],
    ['2026_gazetted_08', 'Id-ul-Zuha (Bakrid)', '2026-05-27', 'Gazetted'],
    ['2026_gazetted_09', 'Muharram', '2026-06-26', 'Gazetted'],
    ['2026_gazetted_10', 'Independence Day', '2026-08-15', 'Gazetted'],
    ['2026_gazetted_11', 'Milad-un-Nabi or Id-e-Milad', '2026-08-26', 'Gazetted'],
    ['2026_gazetted_12', 'Janmashtami (Vaishnav)', '2026-09-04', 'Gazetted'],
    ['2026_gazetted_13', 'Mahatma Gandhi’s Birthday', '2026-10-02', 'Gazetted'],
    ['2026_gazetted_14', 'Dussehra', '2026-10-20', 'Gazetted'],
    ['2026_gazetted_15', 'Maharishi Valmiki’s Birthday', '2026-10-26', 'Gazetted'],
    ['2026_gazetted_16', 'Diwali (Deepavali)', '2026-11-08', 'Gazetted'],
    ['2026_gazetted_17', 'Guru Nanak’s Birthday', '2026-11-24', 'Gazetted'],
    ['2026_gazetted_18', 'Christmas Day', '2026-12-25', 'Gazetted'],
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
    ['2027_gazetted_13', 'Mahatma Gandhi’s Birthday', '2027-10-02', 'Gazetted'],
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
    [
      '2027_restricted_20',
      'Onam or Thiru Onam Day',
      '2027-09-12',
      'Restricted',
    ],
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
