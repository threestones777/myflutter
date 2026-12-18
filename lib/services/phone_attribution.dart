class PhoneAttribution {
  const PhoneAttribution({
    required this.province,
    required this.city,
    required this.carrier,
  });

  factory PhoneAttribution.fromMap(Map<Object?, Object?> map) {
    return PhoneAttribution(
      province: map['province'] as String? ?? '',
      city: map['city'] as String? ?? '',
      carrier: map['carrier'] as String? ?? '',
    );
  }

  final String province;
  final String city;
  final String carrier;

  String get label {
    if (province.isEmpty) return carrier;
    if (carrier.isEmpty) {
      return city.isEmpty || city == province ? province : '$province $city';
    }
    if (city.isEmpty || city == province) return '$province $carrier';
    return '$province $city $carrier';
  }
}
