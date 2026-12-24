const manualExternalChannels = <String>[
  'WHATSAPP',
  'PHONE',
  'WALK_IN',
  'OTHER',
];

class ManualBookingBranch {
  const ManualBookingBranch({required this.id, required this.name});

  final String id;
  final String name;
}

class ManualBookingService {
  const ManualBookingService({
    required this.branchServiceId,
    required this.branchId,
    required this.name,
  });

  final String branchServiceId;
  final String branchId;
  final String name;
}

class ManualBookingCustomer {
  const ManualBookingCustomer({required this.id, required this.displayName});

  final String id;
  final String displayName;
}

class ManualBookingSetupData {
  const ManualBookingSetupData({
    required this.brandId,
    required this.branches,
    required this.services,
    required this.customers,
    required this.canVerifyDeposit,
  });

  final String brandId;
  final List<ManualBookingBranch> branches;
  final List<ManualBookingService> services;
  final List<ManualBookingCustomer> customers;
  final bool canVerifyDeposit;
}

class ManualBookingCreated {
  const ManualBookingCreated({required this.bookingId, required this.state});

  final String bookingId;
  final String state;
}
