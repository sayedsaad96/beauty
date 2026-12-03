export type UserRole = "guest" | "client" | "makeup_artist" | "beauty_center" | "model";

export type AuthorizedRole = Exclude<UserRole, "guest">;

export type UIModeSimulation =
  | "normal"
  | "loading"
  | "empty"
  | "error"
  | "offline"
  | "auth_expired";

export type BusinessStaffPersona = "owner" | "branch_manager" | "authorized_staff";

export type BookingOriginSource =
  | "MARKETPLACE_DISCOVERY"
  | "BRAND_SHARE_LINK"
  | "RETURNING_CLIENT"
  | "MANUAL_EXTERNAL";

export type ServiceCategory =
  | "زفاف وعرائس"
  | "سواريه وخطوبة"
  | "تصوير تحريري"
  | "شعر وتصفيف"
  | "عناية بالبشرة";

export type BookingStatus =
  | "REQUESTED"
  | "AWAITING_DEPOSIT"
  | "CONFIRMED"
  | "COMPLETED"
  | "REJECTED"
  | "EXPIRED"
  | "CANCELLED_BY_CLIENT"
  | "CANCELLED_BY_BUSINESS"
  | "NO_SHOW";

export type DepositStatus =
  | "NOT_REQUIRED"
  | "REQUIRED"
  | "MARKED_SENT"
  | "VERIFIED_MANUALLY"
  | "REFUND_PENDING";

export type ExecutionLocationType = "in_branch" | "client_home";

export interface Branch {
  id: string;
  name: string;
  district: string;
  city: string;
  address: string;
  workingHours: string;
  studioChairs: number;
  vipRooms: number;
  supportsHomeService: boolean;
  homeZones: { zone: string; feeEgp: number }[];
}

export interface ServiceItem {
  id: string;
  brandId: string;
  title: string;
  category: ServiceCategory;
  description: string;
  basePriceEgp: number;
  branchPriceOverrides?: Record<string, number>;
  durationMin: number;
  branchDurationOverrides?: Record<string, number>;
  depositRequiredEgp: number;
  allowsHomeService: boolean;
  instantConfirm: boolean;
  maxUnitsPerSlot: number;
  active: boolean;
}

export interface PortfolioItem {
  id: string;
  ownerId: string;
  ownerType: "brand" | "model";
  imageUrl: string;
  title: string;
  caption: string;
  category: string;
  linkedServiceId?: string;
  branchId?: string;
  rightsApproved: boolean;
  collaborationTag?: string;
  mediaType?: "photo" | "short_video";
  viewsCount?: number;
  savesCount?: number;
  bookingIntentsCount?: number;
  featuredInDiscovery?: boolean;
}

export interface EditorialCollection {
  id: string;
  title: string;
  subtitle: string;
  badge: string;
  coverUrl: string;
  category?: ServiceCategory;
  portfolioIds: string[];
}

export interface ServiceReview {
  id: string;
  brandId: string;
  bookingId: string;
  clientName: string;
  serviceTitle: string;
  branchName: string;
  rating: number;
  comment: string;
  dateLabel: string;
  verifiedInApp: boolean;
  brandReply?: string;
  reported?: boolean;
}

export interface CollaborationReview {
  id: string;
  sessionId: string;
  agreementId: string;
  fromRole: "brand" | "model";
  fromName: string;
  toId: string;
  toName: string;
  rating: number;
  professionalismNote: string;
  dateLabel: string;
  visible: boolean;
}

export interface TeamMember {
  id: string;
  name: string;
  roleTitle: string;
  phone: string;
  assignedBranchIds: string[];
  permissions: {
    bookings: boolean;
    services: boolean;
    pricing: boolean;
    deposits: boolean;
    portfolio: boolean;
    collaborations: boolean;
  };
}

export interface CRMClientRecord {
  id: string;
  brandId: string;
  branchId?: string;
  name: string;
  phone: string;
  source: "in_app" | "whatsapp_manual";
  totalVisits: number;
  lastVisitLabel: string;
  notes: string;
  preferences?: string[];
  upcomingBookingLabel?: string;
}

export interface CalendarBlockedSlot {
  id: string;
  brandId: string;
  branchId: string;
  dateLabel: string;
  timeSlot: string;
  reason: string;
}

export interface Brand {
  id: string;
  slug: string;
  type: "makeup_artist" | "beauty_center";
  name: string;
  englishSubtitle: string;
  coverUrl: string;
  avatarUrl: string;
  bio: string;
  city: string;
  primaryDistrict: string;
  rating: number;
  reviewCount: number;
  priceRangeLabel: string;
  whatsappNumber: string;
  depositInstructions: string;
  cancellationPolicy: string;
  professionalAccessEnabled: boolean;
  phoneVerified: boolean;
  featuredPromoted?: boolean;
  branches: Branch[];
  team: TeamMember[];
}

export interface BookingLineItem {
  serviceId: string;
  title: string;
  unitPriceEgp: number;
  units: number;
  durationMin: number;
}

export interface ServiceBooking {
  id: string;
  code: string;
  brandId: string;
  brandName: string;
  branchId: string;
  branchName: string;
  clientName: string;
  clientPhone: string;
  source: "in_app" | "external_manual";
  originSource?: BookingOriginSource;
  items: BookingLineItem[];
  locationType: ExecutionLocationType;
  clientZone?: string;
  clientAddress?: string;
  travelFeeEgp: number;
  subtotalEgp: number;
  totalEgp: number;
  depositAmountEgp: number;
  depositStatus: DepositStatus;
  status: BookingStatus;
  dateIso: string;
  dateLabel: string;
  timeSlot: string;
  policySnapshot: string;
  reviewSubmitted?: boolean;
  notes?: string;
}

export type ModelContractEligibilityState =
  | "ELIGIBLE_FOR_AGREEMENT"
  | "PENDING_REVIEW"
  | "ADDITIONAL_EVIDENCE_REQUIRED"
  | "MANUAL_REVIEW"
  | "NOT_ELIGIBLE";

export interface ModelProfile {
  id: string;
  name: string;
  englishTag: string;
  city: string;
  district: string;
  avatarUrl: string;
  coverUrl: string;
  bio: string;
  specialties: string[];
  hijabStyling: "محجبة" | "غير محجبة" | "تقبل الإطلالتين";
  compensationPreference: "مدفوع أو TFP" | "مدفوع فقط" | "TFP للمشاريع التحريرية";
  phoneVerified: boolean;
  photoVerified: boolean;
  photoVerifiedDate?: string;
  ageDeclared18Plus: boolean;
  birthYear?: number;
  contractEligibilityState?: ModelContractEligibilityState;
  openToCollaborate: {
    active: boolean;
    headline: string;
    preferredZones: string[];
    availabilityNote: string;
    compensationType: "Paid" | "TFP" | "Negotiable";
  };
  collabRating: number;
  completedCollabs: number;
}

export type CompensationType = "Paid" | "TFP" | "Negotiable";

export type StudioVenueType =
  | "استوديو تصوير معتمد"
  | "مقر صالون / بيوتي سنتر"
  | "فندق / قاعة فعاليات رسمية";

export type CastingStatus = "DRAFT" | "OPEN" | "FILLED" | "CLOSED" | "CANCELLED";

export interface CastingCall {
  id: string;
  brandId: string;
  brandName: string;
  brandAvatar: string;
  branchId: string;
  title: string;
  creativeBrief: string;
  category: string;
  city: string;
  district: string;
  venueName: string;
  venueType: StudioVenueType;
  dateLabel: string;
  timeWindow: string;
  durationHours: number;
  modelSlots: number;
  confirmedCount: number;
  compensationType: CompensationType;
  cashAmountEgp?: number;
  tfpDeliverablesSummary: string;
  deliveryDeadlineDays: number;
  requirements: string[];
  status: CastingStatus;
  coverUrl: string;
  isPromoted?: boolean;
  visibility?: "public_pro" | "invite_only";
  defaultPermissions?: ContentPermissions;
  moderationRestricted?: boolean;
}

export type ApplicationStatus =
  | "SUBMITTED"
  | "SHORTLISTED"
  | "OFFERED"
  | "COUNTER_PROPOSED"
  | "ACCEPTED"
  | "DECLINED";

export interface CastingApplication {
  id: string;
  castingId: string;
  modelId: string;
  modelName: string;
  modelAvatar: string;
  modelCity: string;
  photoVerified: boolean;
  note: string;
  appliedAtLabel: string;
  status: ApplicationStatus;
  isDirectInvitation?: boolean;
  agreementId?: string;
}

export interface ContentPermissions {
  portfolio: boolean;
  socialMedia: boolean;
  paidAdvertising: boolean;
  otherCommercial: boolean;
  durationNote: string;
}

export type AgreementStatus =
  | "DRAFT"
  | "AWAITING_APPROVALS"
  | "AWAITING_VERIFICATION"
  | "CONFIRMED"
  | "CANCELLED"
  | "DISPUTED";

export type SessionExecutionStatus = "SCHEDULED" | "SESSION_COMPLETED" | "CANCELLED";

export type DeliverableStatus =
  | "AWAITING_DELIVERY"
  | "LINK_SUBMITTED"
  | "RECEIVED"
  | "REVISION_REQUESTED";

export type PaymentTrackStatus = "TFP_EXCHANGE" | "PENDING" | "MARKED_SENT" | "CONFIRMED_RECEIVED";

export type FulfillmentStatus = "OPEN" | "DELIVERY_PENDING" | "FULFILLED" | "DISPUTED";

export interface ModelAgreement {
  id: string;
  sessionId: string;
  castingId: string;
  brandId: string;
  brandName: string;
  modelId: string;
  modelName: string;
  modelAvatar: string;
  personalCallTime: string;
  venueName: string;
  venueType: StudioVenueType;
  dateLabel: string;
  compensationType: CompensationType;
  amountEgp?: number;
  deliverablesDescription: string;
  deliveryDeadlineLabel: string;
  permissions: ContentPermissions;
  version: number;
  brandApproved: boolean;
  modelApproved: boolean;
  counterOfferNote?: string;
  status: AgreementStatus;
  deliverableStatus: DeliverableStatus;
  deliverableExternalUrl?: string;
  revisionNote?: string;
  paymentStatus: PaymentTrackStatus;
  fulfillmentStatus: FulfillmentStatus;
  brandContactConsent: boolean;
  modelContactConsent: boolean;
  brandSubmittedReview: boolean;
  modelSubmittedReview: boolean;
}

export interface CollaborationSession {
  id: string;
  castingId: string;
  brandId: string;
  branchId: string;
  title: string;
  dateLabel: string;
  timeWindow: string;
  venueName: string;
  venueType: StudioVenueType;
  sharedResourceLabel: string;
  executionStatus: SessionExecutionStatus;
  agreementIds: string[];
}

export interface AppNotification {
  id: string;
  targetRole: AuthorizedRole;
  category: "booking" | "collaboration" | "verification" | "review" | "safety";
  title: string;
  body: string;
  timeLabel: string;
  read: boolean;
  targetBookingId?: string;
  targetAgreementId?: string;
  targetCastingId?: string;
}

export interface PendingBookingDraft {
  brandId: string;
  branchId: string;
  items: BookingLineItem[];
  locationType: ExecutionLocationType;
  clientZone: string;
  clientAddress: string;
  dateIso: string;
  dateLabel: string;
  timeSlot: string;
  originSource?: BookingOriginSource;
  sourcePortfolioId?: string;
}

// Subscription, Attribution & Business Growth (Research Hypotheses — Editable)
export type SubscriptionPlanId = "free" | "artist_pro" | "center_pro";

export type SubscriptionState =
  | "FREE"
  | "TRIAL_ACTIVE"
  | "PRO_ACTIVE"
  | "BILLING_PENDING"
  | "CANCEL_SCHEDULED"
  | "TRIAL_EXPIRED";

export interface EditableTestPricing {
  artistProMonthlyEgp: number;
  centerProMonthlyEgp: number;
  extraBranchMonthlyEgp: number;
  featuredPlacementEgp: number;
  promotedCastingEgp: number;
  marketplaceTakeRatePct: number;
}

export interface BillingHistoryEntry {
  id: string;
  dateLabel: string;
  description: string;
  amountEgp: number;
  status: "TRIAL_NO_CHARGE" | "PENDING_VERIFICATION" | "SIMULATED_RECEIPT" | "FAILED";
}

export interface BrandSubscriptionRecord {
  brandId: string;
  planId: SubscriptionPlanId;
  state: SubscriptionState;
  trialDaysLeft: number;
  renewalDateLabel: string;
  extraBranchesCount: number;
  featuredPlacementActive: boolean;
  promotedCastingIds: string[];
  billingHistory: BillingHistoryEntry[];
}

export interface MarketplaceFeeLedgerEntry {
  id: string;
  bookingId: string;
  bookingCode: string;
  brandId: string;
  clientName: string;
  dateLabel: string;
  originSource: BookingOriginSource;
  bookingTotalEgp: number;
  feeEgp: number;
  status: "NO_FEE" | "ESTIMATED_HYPOTHESIS" | "DISPUTED" | "WAIVED_CREDIT";
  disputeReason?: string;
}

// Trust, Moderation & Safety Records
export interface SafetyReportRecord {
  id: string;
  referenceCode: string;
  targetId?: string;
  targetLabel: string;
  targetType: "account" | "casting" | "review" | "portfolio_rights";
  reason: string;
  note: string;
  createdAtLabel: string;
  status: "SUBMITTED" | "RESTRICTED" | "RESOLVED";
  resolutionSummary?: string;
}

export type AccountStandingState = "GOOD_STANDING" | "RESTRICTED_COLLAB" | "SUSPENDED";

export type GuidedFlowId = "A" | "B" | "C" | "D" | "E" | "F" | "G" | "H" | "I";

// ——— V1.3 / V1.5 UNIFIED PROJECT, RETENTION & ADMIN CONSOLE TYPES ———

export type WorkspaceMode = "overview" | "android" | "admin" | "roadmap";

export type AndroidRequiredFlowId = "1" | "2" | "3" | "4" | "5" | "6" | "7" | "8" | "9" | "10";

export type AdminRequiredFlowId =
  | "1"
  | "2"
  | "3"
  | "4"
  | "5"
  | "6"
  | "7"
  | "8"
  | "9"
  | "10"
  | "11"
  | "12";

export interface UserEngagementPreferences {
  bookingTransactional: boolean; // Always protected from marketing opt-out
  collaborationOperational: boolean;
  safetyAndSecurityAlerts: boolean; // Mandatory
  savedProNewLooksOptIn: boolean;
  rebookingRemindersOptIn: boolean;
  optionalOffersOptIn: boolean;
  weeklyDigestOptIn: boolean;
  quietHoursEnabled: boolean;
  quietHoursWindow: string;
  weeklyMarketingCap: number;
}

export type AdminStaffRole =
  | "OWNER_SUPERADMIN"
  | "GROWTH_MARKETER"
  | "CONTENT_MANAGER"
  | "TRUST_SAFETY"
  | "OPS_MANAGER"
  | "FINANCE_ANALYST";

export type AdminAuthStage = "login" | "mfa" | "authenticated" | "unauthorized" | "session_expired";

export type AdminSectionId =
  | "overview"
  | "users"
  | "professionals"
  | "models"
  | "bookings_collabs"
  | "cms"
  | "moderation"
  | "campaigns"
  | "promotional_pro"
  | "analytics"
  | "notifications"
  | "staff_permissions"
  | "audit_logs"
  | "settings_flags";

export type EntitlementOriginKind = "PAID_VERIFIED" | "PROMOTIONAL_GRANT" | "TRIAL" | "FREE_BASE";

export type PromotionalGrantStatus = "ACTIVE" | "EXPIRING_SOON" | "EXPIRED" | "REVOKED";

export interface PromotionalGrantRecord {
  id: string;
  code: string;
  targetType: "BRAND" | "MODEL" | "CLIENT";
  targetId: string;
  targetName: string;
  targetRoleLabel: string;
  benefitTitle: string;
  isProfessionalPro: boolean; // True ONLY for Makeup Artist / Beauty Center grants
  includedTools: string[];
  sourceType: "CAMPAIGN" | "MANUAL_ADMIN";
  campaignId?: string;
  campaignName?: string;
  startDateLabel: string;
  endDateLabel: string;
  durationDays: number;
  daysRemaining: number;
  status: PromotionalGrantStatus;
  issuedBy: string;
  approvedBy: string;
  reason: string;
  history: { dateLabel: string; actor: string; action: string; note: string }[];
}

export type CampaignStatus = "DRAFT" | "PENDING_APPROVAL" | "ACTIVE" | "PAUSED" | "ENDED";

export interface GrowthCampaignRecord {
  id: string;
  code: string;
  name: string;
  objective: string;
  description: string;
  targetAudience: ("makeup_artist" | "beauty_center" | "model" | "client")[];
  areaScope: string;
  eligibilityRules: string[];
  benefitLabel: string;
  durationDays: 30 | 60 | 90;
  maxRecipients: number;
  budgetCapEgp: number;
  spentEstimateEgp: number;
  startDateLabel: string;
  endDateLabel: string;
  status: CampaignStatus;
  invitationsCount: number;
  claimedCount: number;
  activatedCount: number;
  meaningfulWeek4Count: number;
  benefitActiveCount: number;
  approvedBy?: string;
}

export interface CampaignInviteRecord {
  id: string;
  campaignId: string;
  campaignName: string;
  inviteCode: string;
  inviteUrl: string;
  targetRole: "makeup_artist" | "beauty_center" | "model";
  area: string;
  recipientHint: string;
  status: "ISSUED" | "CLAIMED_REGISTERED" | "ELIGIBLE_GRANTED" | "EXPIRED" | "REVOKED";
  issuedAtLabel: string;
  expiresAtLabel: string;
  claimedEntityName?: string;
  claimedEntityId?: string;
  attributionChannel: string;
}

export type CmsPlacement =
  | "HOMEPAGE_HERO"
  | "EDITORIAL_COLLECTION"
  | "CAMPAIGN_BANNER"
  | "FEATURED_PROS"
  | "LOCAL_DISCOVERY"
  | "EDUCATIONAL_TIP"
  | "ANNOUNCEMENT_STRIP";

export type CmsPublishStatus = "DRAFT" | "IN_REVIEW" | "SCHEDULED" | "PUBLISHED" | "ARCHIVED";

export interface CmsContentItem {
  id: string;
  title: string;
  subtitle: string;
  badge: string;
  placement: CmsPlacement;
  audience: "all" | "client" | "professionals" | "models";
  areaScope: string;
  imageUrl: string;
  linkedCategory?: ServiceCategory;
  rightsVerified: boolean;
  rightsLicenseNote: string;
  status: CmsPublishStatus;
  scheduledForLabel?: string;
  updatedAtLabel: string;
  authorName: string;
  approvedBy?: string;
}

export type ModerationQueueCategory =
  | "FIRST_CASTING_REVIEW"
  | "NEW_BUSINESS_TRUST"
  | "UNSAFE_CASTING"
  | "PORTFOLIO_RIGHTS"
  | "PROFILE_REPORT"
  | "PRIVACY_COMPLAINT"
  | "APPEAL_REQUEST";

export interface ModerationCaseRecord {
  id: string;
  caseCode: string;
  category: ModerationQueueCategory;
  severity: "CRITICAL" | "HIGH" | "MEDIUM" | "NORMAL";
  subjectTitle: string;
  targetEntityId: string;
  targetEntityType: "casting" | "brand" | "model" | "portfolio" | "review";
  reporterMasked: string;
  summary: string;
  evidenceItems: string[];
  status: "PENDING_REVIEW" | "CHANGES_REQUESTED" | "APPROVED" | "RESTRICTED" | "REJECTED";
  createdAtLabel: string;
  assignedRole: AdminStaffRole;
  internalNotes: string[];
  requiresSecondApproval?: boolean;
  timeline: { timeLabel: string; actor: string; event: string }[];
}

export interface AdminAuditEvent {
  id: string;
  requestId: string;
  timestampLabel: string;
  actorName: string;
  actorRole: AdminStaffRole;
  actionCode: string;
  actionLabelAr: string;
  targetLabel: string;
  reason: string;
  approvalRef?: string;
  beforeState: string;
  afterState: string;
}

export interface AdminFeatureFlag {
  id: string;
  key: string;
  titleAr: string;
  descriptionAr: string;
  stage: "V1_CONFIG" | "P1_PILOT" | "BILLING_GATED";
  enabled: boolean;
  environment: "pilot_cairo" | "staging" | "all_egypt";
  rolloutPct: number;
  isSafetyCriticalLocked?: boolean;
  updatedAtLabel: string;
}

export interface AdminNotificationJob {
  id: string;
  title: string;
  channelType: "TRANSACTIONAL" | "OPT_IN_MARKETING";
  targetSegment: string;
  eligibleCount: number;
  suppressedOptOutCount: number;
  quietHoursEnforced: boolean;
  frequencyCapLabel: string;
  scheduledLabel: string;
  status: "ACTIVE_TEMPLATE" | "DRAFT" | "PENDING_APPROVAL" | "SCHEDULED" | "SENT_SIMULATED";
  bodyPreviewAr: string;
}

export interface AdminStaffMember {
  id: string;
  name: string;
  email: string;
  role: AdminStaffRole;
  mfaEnforced: boolean;
  status: "ACTIVE" | "SUSPENDED";
  lastActiveLabel: string;
  scopeSummary: string;
}

export interface RepeatCollaborationInvite {
  id: string;
  brandId: string;
  brandName: string;
  brandAvatar: string;
  modelId: string;
  modelName: string;
  previousSessionTitle: string;
  previousDateLabel: string;
  newSessionTitle: string;
  newDateLabel: string;
  newTimeWindow: string;
  venueName: string;
  venueType: StudioVenueType;
  compensationType: CompensationType;
  amountEgp?: number;
  deliverablesSummary: string;
  proposedPermissions: ContentPermissions;
  status: "PENDING_MODEL_CONSENT" | "ACCEPTED_NEW_AGREEMENT" | "DECLINED";
  linkedNewAgreementId?: string;
}
