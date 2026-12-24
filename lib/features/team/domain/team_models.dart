const allBrandPermissions = <String>[
  'BOOKINGS_VIEW',
  'BOOKINGS_MANAGE',
  'MANUAL_BOOKING_CREATE',
  'DEPOSITS_VERIFY',
  'SERVICES_MANAGE',
  'PRICING_MANAGE',
  'RESOURCES_MANAGE',
  'MEDIA_MANAGE',
  'CRM_VIEW',
  'CRM_CONTACT_VIEW',
  'REVIEWS_REPLY',
  'COLLAB_DIRECTORY_VIEW',
  'COLLAB_CASTING_WRITE',
  'SIGN_COLLABORATION',
  'COLLAB_FINANCE_ACK',
  'COLLAB_CONTACT_VIEW',
];

class PermissionGroup {
  const PermissionGroup({required this.key, required this.permissions});

  final String key;
  final List<String> permissions;
}

const brandPermissionGroups = <PermissionGroup>[
  PermissionGroup(
    key: 'bookings',
    permissions: ['BOOKINGS_VIEW', 'BOOKINGS_MANAGE', 'MANUAL_BOOKING_CREATE'],
  ),
  PermissionGroup(key: 'deposits', permissions: ['DEPOSITS_VERIFY']),
  PermissionGroup(key: 'services', permissions: ['SERVICES_MANAGE']),
  PermissionGroup(key: 'pricing', permissions: ['PRICING_MANAGE']),
  PermissionGroup(key: 'resources', permissions: ['RESOURCES_MANAGE']),
  PermissionGroup(key: 'media', permissions: ['MEDIA_MANAGE']),
  PermissionGroup(key: 'crm', permissions: ['CRM_VIEW', 'CRM_CONTACT_VIEW']),
  PermissionGroup(key: 'reviews', permissions: ['REVIEWS_REPLY']),
  PermissionGroup(
    key: 'collabs',
    permissions: [
      'COLLAB_DIRECTORY_VIEW',
      'COLLAB_CASTING_WRITE',
      'SIGN_COLLABORATION',
      'COLLAB_FINANCE_ACK',
      'COLLAB_CONTACT_VIEW',
    ],
  ),
];

class TeamMemberItem {
  const TeamMemberItem({
    required this.membershipId,
    required this.userId,
    required this.memberRole,
    required this.status,
    required this.permissionsByBranch,
    this.inviteExpiresAt,
    this.acceptedAt,
  });

  final String membershipId;
  final String userId;
  final String memberRole;
  final String status;
  final Map<String, Set<String>> permissionsByBranch;
  final DateTime? inviteExpiresAt;
  final DateTime? acceptedAt;

  bool get isOwner => memberRole == 'OWNER';
  bool get isActive => status == 'ACTIVE';
  bool get isInvited => status == 'INVITED';
  bool get isRevoked => status == 'REVOKED';

  Set<String> permissionsForBranch(String branchId) =>
      Set<String>.from(permissionsByBranch[branchId] ?? const <String>{});
}

class TeamOverview {
  const TeamOverview({
    required this.brandId,
    required this.isOwner,
    required this.branches,
    required this.members,
  });

  final String brandId;
  final bool isOwner;
  final Map<String, String> branches;
  final List<TeamMemberItem> members;
}
