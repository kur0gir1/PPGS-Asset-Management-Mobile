import 'package:intl/intl.dart';

const int warrantyExpiringSoonDays = 30;

enum WarrantyStatusKind { none, active, expiringSoon, expired }

class WarrantyInfo {
  const WarrantyInfo({
    required this.status,
    required this.label,
    this.daysRemaining,
    this.endDateYmd,
    this.provider,
  });

  final WarrantyStatusKind status;
  final String label;
  final int? daysRemaining;
  final String? endDateYmd;
  final String? provider;
}

/// Returns current calendar date in canonical `Asia/Manila` (`UTC+8`).
DateTime manilaTodayDate([DateTime? referenceUtc]) {
  final nowUtc = (referenceUtc ?? DateTime.now()).toUtc();
  final manila = nowUtc.add(const Duration(hours: 8));
  return DateTime.utc(manila.year, manila.month, manila.day);
}

DateTime? parseYmdDate(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(trimmed);
  if (match != null) {
    final y = int.tryParse(match.group(1)!);
    final m = int.tryParse(match.group(2)!);
    final d = int.tryParse(match.group(3)!);
    if (y != null && m != null && d != null) {
      final dt = DateTime.utc(y, m, d);
      if (dt.year == y && dt.month == m && dt.day == d) {
        return dt;
      }
    }
    return null;
  }
  final parsed = DateTime.tryParse(trimmed);
  if (parsed == null) return null;
  final manila = parsed.toUtc().add(const Duration(hours: 8));
  return DateTime.utc(manila.year, manila.month, manila.day);
}

String formatYmdDate(DateTime date) =>
    DateFormat('yyyy-MM-dd').format(DateTime(date.year, date.month, date.day));

DateTime? calculateWarrantyEndDate(DateTime start, int months) {
  if (months <= 0) return null;
  final targetMonthStart = DateTime.utc(start.year, start.month + months, 1);
  final daysInTargetMonth = DateTime.utc(
    targetMonthStart.year,
    targetMonthStart.month + 1,
    0,
  ).day;
  final clampedDay = start.day < daysInTargetMonth ? start.day : daysInTargetMonth;
  return DateTime.utc(targetMonthStart.year, targetMonthStart.month, clampedDay);
}

WarrantyInfo evaluateWarranty({
  String? warrantyEndDate,
  int? warrantyMonths,
  String? warrantyProvider,
  String? dateDelivered,
  String? datePurchased,
  DateTime? referenceUtc,
}) {
  final provider = warrantyProvider?.trim().isNotEmpty == true
      ? warrantyProvider!.trim()
      : null;

  var end = parseYmdDate(warrantyEndDate);
  if (end == null && warrantyMonths != null && warrantyMonths > 0) {
    final start = parseYmdDate(dateDelivered) ?? parseYmdDate(datePurchased);
    if (start != null) {
      end = calculateWarrantyEndDate(start, warrantyMonths);
    }
  }

  if (end == null) {
    return WarrantyInfo(
      status: WarrantyStatusKind.none,
      label: 'None',
      provider: provider,
    );
  }

  final today = manilaTodayDate(referenceUtc);
  final daysRemaining = end.difference(today).inDays;
  final endStr = formatYmdDate(end);

  if (daysRemaining < 0) {
    return WarrantyInfo(
      status: WarrantyStatusKind.expired,
      label: 'Expired',
      daysRemaining: daysRemaining,
      endDateYmd: endStr,
      provider: provider,
    );
  }

  if (daysRemaining <= warrantyExpiringSoonDays) {
    return WarrantyInfo(
      status: WarrantyStatusKind.expiringSoon,
      label: 'Expiring Soon',
      daysRemaining: daysRemaining,
      endDateYmd: endStr,
      provider: provider,
    );
  }

  return WarrantyInfo(
    status: WarrantyStatusKind.active,
    label: 'Under Warranty',
    daysRemaining: daysRemaining,
    endDateYmd: endStr,
    provider: provider,
  );
}
