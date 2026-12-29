class StandBooking {
  final int slotId;
  final int applicationId;
  final String date;
  final int hour;
  final String status;
  final String statusDisplay;
  final bool isPast;
  final List<StandPartner> partners;

  StandBooking({
    required this.slotId,
    required this.applicationId,
    required this.date,
    required this.hour,
    required this.status,
    required this.statusDisplay,
    required this.isPast,
    required this.partners,
  });

  factory StandBooking.fromJson(Map<String, dynamic> json) {
    return StandBooking(
      slotId: json['slot_id'] as int,
      applicationId: json['application_id'] as int,
      date: json['date'] as String,
      hour: json['hour'] as int,
      status: json['status'] as String,
      statusDisplay: json['status_display'] as String,
      isPast: json['is_past'] as bool,
      partners: (json['partners'] as List<dynamic>?)
              ?.map((p) => StandPartner.fromJson(p as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}

class StandPartner {
  final int userId;
  final String name;
  final String phone;

  StandPartner({
    required this.userId,
    required this.name,
    required this.phone,
  });

  factory StandPartner.fromJson(Map<String, dynamic> json) {
    return StandPartner(
      userId: json['user_id'] as int,
      name: json['name'] as String,
      phone: json['phone'] as String? ?? '',
    );
  }
}
