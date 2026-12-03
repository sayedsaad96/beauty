import React, { createContext, useContext, useState, useCallback } from "react";
import {
  AccountStandingState,
  AdminAuditEvent,
  AdminAuthStage,
  AdminFeatureFlag,
  AdminNotificationJob,
  AdminRequiredFlowId,
  AdminSectionId,
  AdminStaffMember,
  AdminStaffRole,
  AndroidRequiredFlowId,
  AppNotification,
  AuthorizedRole,
  BookingLineItem,
  Brand,
  BrandSubscriptionRecord,
  BusinessStaffPersona,
  CalendarBlockedSlot,
  CampaignInviteRecord,
  CastingApplication,
  CastingCall,
  CmsContentItem,
  CollaborationReview,
  CollaborationSession,
  CompensationType,
  ContentPermissions,
  CRMClientRecord,
  EditableTestPricing,
  EditorialCollection,
  ExecutionLocationType,
  GrowthCampaignRecord,
  GuidedFlowId,
  MarketplaceFeeLedgerEntry,
  ModelAgreement,
  ModelContractEligibilityState,
  ModelProfile,
  ModerationCaseRecord,
  PendingBookingDraft,
  PortfolioItem,
  PromotionalGrantRecord,
  RepeatCollaborationInvite,
  SafetyReportRecord,
  ServiceBooking,
  ServiceCategory,
  ServiceItem,
  ServiceReview,
  SubscriptionPlanId,
  SubscriptionState,
  StudioVenueType,
  TeamMember,
  UIModeSimulation,
  UserEngagementPreferences,
  UserRole,
  WorkspaceMode,
} from "../types/prototype";
import {
  ADMIN_ROLE_META,
  INITIAL_ADMIN_STAFF,
  INITIAL_AUDIT_EVENTS,
  INITIAL_CAMPAIGN_INVITES,
  INITIAL_CMS_ITEMS,
  INITIAL_ENGAGEMENT_PREFS,
  INITIAL_FEATURE_FLAGS,
  INITIAL_GROWTH_CAMPAIGNS,
  INITIAL_MODERATION_CASES,
  INITIAL_NOTIFICATION_JOBS,
  INITIAL_PROMOTIONAL_GRANTS,
  INITIAL_REPEAT_COLLAB_INVITES,
} from "../data/adminAndRetentionData";
import {
  DEFAULT_TEST_PRICING,
  EDITORIAL_COLLECTIONS,
  INITIAL_AGREEMENTS,
  INITIAL_APPLICATIONS,
  INITIAL_BLOCKED_SLOTS,
  INITIAL_BOOKINGS,
  INITIAL_BRANDS,
  INITIAL_CASTINGS,
  INITIAL_COLLAB_REVIEWS,
  INITIAL_CRM_CLIENTS,
  INITIAL_FEE_LEDGER,
  INITIAL_MODELS,
  INITIAL_NOTIFICATIONS,
  INITIAL_PORTFOLIO,
  INITIAL_SAFETY_REPORTS,
  INITIAL_SERVICE_REVIEWS,
  INITIAL_SERVICES,
  INITIAL_SESSIONS,
  INITIAL_SUBSCRIPTIONS,
  PHOTOS,
} from "../data/mockData";

export type ScreenRoute =
  | { name: "root" }
  | { name: "portfolio_detail"; portfolioId: string }
  | { name: "brand_profile"; brandId: string; initialBranchId?: string }
  | {
      name: "booking_wizard";
      brandId: string;
      preselectedServiceId?: string;
      branchId?: string;
      sourcePortfolioId?: string;
      rebookFromBookingId?: string;
    }
  | { name: "booking_success"; bookingId: string }
  | { name: "booking_detail"; bookingId: string }
  | { name: "pro_crm" }
  | { name: "crm_client_detail"; clientId: string }
  | { name: "pro_branches" }
  | { name: "pro_team" }
  | { name: "pro_portfolio_manage" }
  | { name: "pro_services_manage" }
  | {
      name: "pro_subscription";
      initialTab?: "overview" | "compare" | "ledger" | "promotions";
    }
  | { name: "collab_model_directory" }
  | { name: "collab_model_detail"; modelId: string }
  | { name: "collab_create_casting" }
  | { name: "collab_repeat_invite"; preselectedModelId?: string }
  | { name: "collab_casting_manage"; castingId: string }
  | { name: "collab_session_detail"; sessionId: string }
  | { name: "collab_agreement_detail"; agreementId: string }
  | { name: "model_casting_detail"; castingId: string }
  | { name: "model_open_collab_edit" }
  | { name: "model_profile_preview" }
  | { name: "notifications_inbox" }
  | { name: "safety_center" }
  | { name: "moderation_center" }
  | { name: "privacy_consents" }
  | { name: "help_support" }
  | { name: "account_recovery" }
  | {
      name: "restricted_access";
      reason: "client_to_model" | "untrusted_business" | "unauthorized_branch";
    };

export type OnboardingStage =
  | "splash"
  | "welcome"
  | "role_select"
  | "phone_otp"
  | "profile_setup"
  | "notif_permission"
  | "app";

export interface ToastMessage {
  id: string;
  title: string;
  tone: "plum" | "success" | "warning" | "danger";
}

export function normalizeArabic(text: string): string {
  return text
    .toLowerCase()
    .replace(/[أإآ]/g, "ا")
    .replace(/ة/g, "ه")
    .replace(/ى/g, "ي")
    .replace(/[\u064B-\u065F]/g, "")
    .trim();
}

interface PrototypeContextValue {
  workspaceMode: WorkspaceMode;
  setWorkspaceMode: (mode: WorkspaceMode) => void;

  onboardingStage: OnboardingStage;
  setOnboardingStage: (stage: OnboardingStage) => void;
  activeRole: UserRole;
  authorizedRoles: AuthorizedRole[];
  pendingAuthTargetRole: AuthorizedRole;
  setPendingAuthTargetRole: (role: AuthorizedRole) => void;
  userPhone: string;
  setUserPhone: (phone: string) => void;
  clientDisplayName: string;
  setClientDisplayName: (name: string) => void;

  // Active persona entities
  activeArtistBrandId: string;
  activeCenterBrandId: string;
  selectedCenterBranchId: string;
  setSelectedCenterBranchId: (branchId: string) => void;
  centerStaffPersona: BusinessStaffPersona;
  setCenterStaffPersona: (persona: BusinessStaffPersona) => void;
  activeModelId: string;
  setActiveModelId: (modelId: string) => void;
  simulateUntrustedBusiness: boolean;
  setSimulateUntrustedBusiness: (val: boolean) => void;

  // UI & Navigation
  activeTab: string;
  setActiveTab: (tab: string) => void;
  screenStack: ScreenRoute[];
  currentScreen: ScreenRoute;
  pushScreen: (route: ScreenRoute) => void;
  popScreen: () => void;
  resetToTab: (tab: string) => void;
  switchRole: (role: UserRole) => void;
  uiMode: UIModeSimulation;
  setUiMode: (mode: UIModeSimulation) => void;

  // Modals
  roleSwitcherOpen: boolean;
  setRoleSwitcherOpen: (open: boolean) => void;
  designSystemOpen: boolean;
  setDesignSystemOpen: (open: boolean) => void;
  architectureInventoryOpen: boolean;
  setArchitectureInventoryOpen: (open: boolean) => void;
  liveSelfieModal: { open: boolean; pendingAgreementId?: string };
  openLiveSelfie: (pendingAgreementId?: string) => void;
  closeLiveSelfie: () => void;
  completeLiveSelfieSuccess: () => void;
  trustExplainBadge: null | "phone" | "photo" | "pro_access";
  setTrustExplainBadge: (badge: null | "phone" | "photo" | "pro_access") => void;
  reportSheetTarget: null | {
    id?: string;
    label: string;
    type: "account" | "casting" | "review" | "portfolio_rights";
  };
  setReportSheetTarget: (
    target: null | {
      id?: string;
      label: string;
      type: "account" | "casting" | "review" | "portfolio_rights";
    },
  ) => void;
  blockedIds: string[];
  blockEntity: (id: string, label: string) => void;

  // Data collections
  collections: EditorialCollection[];
  brands: Brand[];
  services: ServiceItem[];
  portfolio: PortfolioItem[];
  bookings: ServiceBooking[];
  blockedSlots: CalendarBlockedSlot[];
  models: ModelProfile[];
  castings: CastingCall[];
  applications: CastingApplication[];
  sessions: CollaborationSession[];
  agreements: ModelAgreement[];
  serviceReviews: ServiceReview[];
  collabReviews: CollaborationReview[];
  crmClients: CRMClientRecord[];
  notifications: AppNotification[];
  favoriteBrandIds: string[];
  savedPortfolioIds: string[];
  savedCastingIds: string[];
  recentlyViewedLookIds: string[];
  recentlyViewedBrandIds: string[];
  engagementPrefs: UserEngagementPreferences;
  repeatCollabInvites: RepeatCollaborationInvite[];
  promotionalGrants: PromotionalGrantRecord[];
  pendingBookingDraft: PendingBookingDraft | null;
  setPendingBookingDraft: (draft: PendingBookingDraft | null) => void;

  // Monetization & Safety collections
  testPricing: EditableTestPricing;
  updateTestPricing: (updates: Partial<EditableTestPricing>) => void;
  subscriptions: BrandSubscriptionRecord[];
  feeLedger: MarketplaceFeeLedgerEntry[];
  safetyReports: SafetyReportRecord[];
  accountStanding: AccountStandingState;
  setAccountStanding: (state: AccountStandingState) => void;
  appealSubmittedNote: string | null;
  submitAccountAppeal: (note: string) => void;

  // Helpers & Actions
  toasts: ToastMessage[];
  showToast: (title: string, tone?: ToastMessage["tone"]) => void;
  getServicePriceForBranch: (service: ServiceItem, branchId: string) => number;
  getServiceDurationForBranch: (service: ServiceItem, branchId: string) => number;
  toggleFavoriteBrand: (brandId: string) => void;
  toggleSavePortfolioItem: (portfolioId: string) => void;
  toggleSaveCasting: (castingId: string) => void;
  recordRecentlyViewed: (kind: "look" | "brand", id: string) => void;
  updateEngagementPrefs: (updates: Partial<UserEngagementPreferences>) => void;
  startClientRebookFromBooking: (bookingId: string) => void;
  createRepeatCollabInvite: (params: {
    brandId: string;
    modelId: string;
    newSessionTitle: string;
    newDateLabel: string;
    newTimeWindow: string;
    venueName: string;
    venueType: StudioVenueType;
    compensationType: CompensationType;
    amountEgp?: number;
    deliverablesSummary: string;
    proposedPermissions: ContentPermissions;
  }) => RepeatCollaborationInvite;
  respondToRepeatCollabInvite: (inviteId: string, decision: "accept" | "decline") => void;
  requireAuthOrContinue: (targetRole: AuthorizedRole, onAuthenticated: () => void) => void;
  completeOtpAndContinue: () => void;

  // Booking Actions
  createClientBooking: (draft: PendingBookingDraft, notes?: string) => ServiceBooking;
  markDepositSentByClient: (bookingId: string) => void;
  approveBookingByBusiness: (bookingId: string) => void;
  declineBookingByBusiness: (bookingId: string) => void;
  confirmDepositByBusiness: (bookingId: string) => void;
  completeBookingByBusiness: (bookingId: string) => void;
  rescheduleBooking: (bookingId: string, newDateLabel: string, newTimeSlot: string) => void;
  cancelBooking: (bookingId: string, by: "client" | "business") => void;
  addManualExternalBooking: (params: {
    brandId: string;
    branchId: string;
    clientName: string;
    clientPhone: string;
    serviceId: string;
    dateLabel: string;
    timeSlot: string;
  }) => void;
  addBlockedSlot: (params: {
    brandId: string;
    branchId: string;
    dateLabel: string;
    timeSlot: string;
    reason: string;
  }) => void;
  removeBlockedSlot: (slotId: string) => void;
  updateCrmClientDetails: (
    clientId: string,
    updates: { notes?: string; preferences?: string[] },
  ) => void;
  submitVerifiedServiceReview: (bookingId: string, rating: number, comment: string) => void;

  // Business Catalog, Team & Portfolio Actions
  upsertService: (item: Omit<ServiceItem, "id"> & { id?: string }) => void;
  addPortfolioItem: (params: {
    ownerId: string;
    ownerType: "brand" | "model";
    title: string;
    caption: string;
    category: string;
    imageUrl?: string;
    linkedServiceId?: string;
    branchId?: string;
    collaborationTag?: string;
  }) => PortfolioItem;
  inviteTeamMember: (brandId: string, member: Omit<TeamMember, "id">) => void;
  toggleTeamPermission: (
    brandId: string,
    memberId: string,
    permKey: keyof TeamMember["permissions"],
  ) => void;
  updateBrandProfileInfo: (
    brandId: string,
    updates: Partial<Pick<Brand, "name" | "bio" | "whatsappNumber">>,
  ) => void;

  // Subscription & Growth Actions
  setBrandSubscriptionState: (
    brandId: string,
    planId: SubscriptionPlanId,
    nextState: SubscriptionState,
  ) => void;
  toggleFeaturedPlacement: (brandId: string) => void;
  togglePromotedCasting: (brandId: string, castingId: string) => void;
  disputeFeeLedgerEntry: (entryId: string, reason: string) => void;

  // Safety & Moderation Actions
  submitSafetyReport: (params: {
    targetId?: string;
    targetLabel: string;
    targetType: SafetyReportRecord["targetType"];
    reason: string;
    note: string;
  }) => void;
  updateSafetyReportStatus: (reportId: string, nextStatus: SafetyReportRecord["status"]) => void;
  setModelContractEligibility: (modelId: string, state: ModelContractEligibilityState) => void;

  // Model & Collaborations Actions
  createModelProfileQuick: (params: {
    name: string;
    city: string;
    district: string;
    hijabStyling: ModelProfile["hijabStyling"];
  }) => void;
  updateOpenToCollaborate: (modelId: string, updates: ModelProfile["openToCollaborate"]) => void;
  applyToCasting: (castingId: string, note: string) => void;
  inviteModelToCollaborate: (modelId: string, castingId: string, personalNote: string) => void;
  createCastingCall: (params: {
    brandId: string;
    branchId: string;
    title: string;
    creativeBrief: string;
    category: string;
    venueName: string;
    venueType: StudioVenueType;
    dateLabel: string;
    timeWindow: string;
    modelSlots: number;
    compensationType: CompensationType;
    cashAmountEgp?: number;
    tfpDeliverablesSummary: string;
    visibility?: "public_pro" | "invite_only";
    isPromoted?: boolean;
    defaultPermissions?: ContentPermissions;
  }) => CastingCall;
  seedDemoApplicationsForCasting: (castingId: string) => void;
  updateApplicationStatus: (appId: string, status: CastingApplication["status"]) => void;
  sendProposalAndCreateAgreement: (
    appId: string,
    callTime: string,
    amountEgp?: number,
  ) => ModelAgreement | undefined;
  updateAgreementPermissions: (agreementId: string, perms: ContentPermissions) => void;
  proposeAgreementCounterOffer: (
    agreementId: string,
    note: string,
    proposedAmount?: number,
  ) => void;
  approveAgreementByModel: (agreementId: string) => void;
  approveAgreementByBrand: (agreementId: string) => void;
  cancelSingleModelAgreement: (agreementId: string) => void;
  markSessionCompleted: (sessionId: string) => void;
  submitDeliverableLink: (agreementId: string, externalUrl: string) => void;
  confirmDeliverableReceipt: (agreementId: string) => void;
  requestDeliverableRevision: (agreementId: string, note: string) => void;
  markCollabPaymentSent: (agreementId: string) => void;
  confirmCollabPaymentReceived: (agreementId: string) => void;
  toggleWhatsAppConsent: (agreementId: string, party: "brand" | "model") => void;
  submitCollaborationReview: (
    agreementId: string,
    fromRole: "brand" | "model",
    rating: number,
    note: string,
  ) => void;
  markAllNotificationsRead: () => void;

  // Guided Prototype Flows (A..I)
  activeGuidedFlow: GuidedFlowId | null;
  clearGuidedFlow: () => void;
  launchGuidedFlow: (flowId: GuidedFlowId) => void;

  // V1.3 Required Android Flows (1..10)
  activeAndroidFlow: AndroidRequiredFlowId | null;
  clearAndroidFlow: () => void;
  launchAndroidRequiredFlow: (flowId: AndroidRequiredFlowId) => void;

  // ——— ADMIN & GROWTH CONSOLE STATE & ACTIONS ———
  adminRole: AdminStaffRole;
  setAdminRole: (role: AdminStaffRole) => void;
  adminAuthStage: AdminAuthStage;
  setAdminAuthStage: (stage: AdminAuthStage) => void;
  adminSection: AdminSectionId;
  setAdminSection: (sec: AdminSectionId) => void;
  adminPermissionDeniedBanner: string | null;
  setAdminPermissionDeniedBanner: (msg: string | null) => void;
  adminSelectedUserTargetId: string | null;
  setAdminSelectedUserTargetId: (id: string | null) => void;
  adminCampaignBuilderOpen: boolean;
  setAdminCampaignBuilderOpen: (open: boolean) => void;
  activeAdminFlow: AdminRequiredFlowId | null;
  clearAdminFlow: () => void;
  launchAdminRequiredFlow: (flowId: AdminRequiredFlowId) => void;

  growthCampaigns: GrowthCampaignRecord[];
  campaignInvites: CampaignInviteRecord[];
  cmsItems: CmsContentItem[];
  moderationCases: ModerationCaseRecord[];
  adminAuditEvents: AdminAuditEvent[];
  featureFlags: AdminFeatureFlag[];
  notificationJobs: AdminNotificationJob[];
  adminStaff: AdminStaffMember[];

  getActiveBrandGrant: (brandId: string) => PromotionalGrantRecord | undefined;
  issuePromotionalGrant: (params: {
    targetType: "BRAND" | "MODEL" | "CLIENT";
    targetId: string;
    targetName: string;
    targetRoleLabel: string;
    benefitTitle: string;
    isProfessionalPro: boolean;
    durationDays: 30 | 60 | 90;
    campaignId?: string;
    campaignName?: string;
    reason: string;
  }) => boolean;
  extendPromotionalGrant: (grantId: string, extraDays: number, reason: string) => boolean;
  revokePromotionalGrant: (grantId: string, reason: string) => boolean;
  simulateGrantExpiration: (grantId: string) => void;
  restoreDemoActiveGrant: (grantId: string) => void;

  createGrowthCampaign: (params: {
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
    publishImmediately: boolean;
  }) => GrowthCampaignRecord | null;
  generateCampaignInvite: (params: {
    campaignId: string;
    targetRole: "makeup_artist" | "beauty_center" | "model";
    area: string;
    recipientHint: string;
  }) => CampaignInviteRecord | null;
  simulateInviteRegistrationAndGrant: (inviteId: string) => void;
  revokeCampaignInvite: (inviteId: string) => void;

  saveAndPublishCmsItem: (
    item: Omit<CmsContentItem, "id" | "updatedAtLabel" | "authorName"> & { id?: string },
  ) => boolean;
  resolveModerationCase: (
    caseId: string,
    decision: "APPROVED" | "CHANGES_REQUESTED" | "RESTRICTED" | "REJECTED",
    note: string,
  ) => boolean;
  toggleAdminFeatureFlag: (flagId: string) => boolean;
  scheduleNotificationJob: (job: Omit<AdminNotificationJob, "id">) => boolean;
  inviteAdminStaffMember: (name: string, email: string, role: AdminStaffRole) => boolean;
  updateAdminStaffRole: (staffId: string, newRole: AdminStaffRole) => boolean;
}

const PrototypeContext = createContext<PrototypeContextValue | null>(null);

export const PrototypeProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [workspaceMode, setWorkspaceMode] = useState<WorkspaceMode>("overview");
  const [onboardingStage, setOnboardingStage] = useState<OnboardingStage>("welcome");
  const [activeRole, setActiveRole] = useState<UserRole>("guest");
  const [authorizedRoles, setAuthorizedRoles] = useState<AuthorizedRole[]>([
    "client",
    "makeup_artist",
    "beauty_center",
    "model",
  ]);
  const [pendingAuthTargetRole, setPendingAuthTargetRole] = useState<AuthorizedRole>("client");
  const [userPhone, setUserPhone] = useState("01023456789");
  const [clientDisplayName, setClientDisplayName] = useState("ليلى عبد الحميد");

  const [activeArtistBrandId] = useState("brand-noor");
  const [activeCenterBrandId] = useState("brand-layali");
  const [selectedCenterBranchId, setSelectedCenterBranchId] = useState("br-layali-tagamoa");
  const [centerStaffPersona, setCenterStaffPersona] = useState<BusinessStaffPersona>("owner");
  const [activeModelId, setActiveModelId] = useState("model-mariam");
  const [simulateUntrustedBusiness, setSimulateUntrustedBusiness] = useState(false);

  const [activeTab, setActiveTab] = useState<string>("home");
  const [screenStack, setScreenStack] = useState<ScreenRoute[]>([{ name: "root" }]);
  const [uiMode, setUiMode] = useState<UIModeSimulation>("normal");

  const [roleSwitcherOpen, setRoleSwitcherOpen] = useState(false);
  const [designSystemOpen, setDesignSystemOpen] = useState(false);
  const [architectureInventoryOpen, setArchitectureInventoryOpen] = useState(false);
  const [liveSelfieModal, setLiveSelfieModal] = useState<{
    open: boolean;
    pendingAgreementId?: string;
  }>({
    open: false,
  });
  const [trustExplainBadge, setTrustExplainBadge] = useState<
    null | "phone" | "photo" | "pro_access"
  >(null);
  const [reportSheetTarget, setReportSheetTarget] = useState<null | {
    id?: string;
    label: string;
    type: "account" | "casting" | "review" | "portfolio_rights";
  }>(null);
  const [blockedIds, setBlockedIds] = useState<string[]>([]);

  const [collections, setCollections] = useState<EditorialCollection[]>(EDITORIAL_COLLECTIONS);
  const [brands, setBrands] = useState<Brand[]>(INITIAL_BRANDS);
  const [services, setServices] = useState<ServiceItem[]>(INITIAL_SERVICES);
  const [portfolio, setPortfolio] = useState<PortfolioItem[]>(INITIAL_PORTFOLIO);
  const [bookings, setBookings] = useState<ServiceBooking[]>(INITIAL_BOOKINGS);
  const [blockedSlots, setBlockedSlots] = useState<CalendarBlockedSlot[]>(INITIAL_BLOCKED_SLOTS);
  const [models, setModels] = useState<ModelProfile[]>(INITIAL_MODELS);
  const [castings, setCastings] = useState<CastingCall[]>(INITIAL_CASTINGS);
  const [applications, setApplications] = useState<CastingApplication[]>(INITIAL_APPLICATIONS);
  const [sessions, setSessions] = useState<CollaborationSession[]>(INITIAL_SESSIONS);
  const [agreements, setAgreements] = useState<ModelAgreement[]>(INITIAL_AGREEMENTS);
  const [serviceReviews, setServiceReviews] = useState<ServiceReview[]>(INITIAL_SERVICE_REVIEWS);
  const [collabReviews, setCollabReviews] = useState<CollaborationReview[]>(INITIAL_COLLAB_REVIEWS);
  const [crmClients, setCrmClients] = useState<CRMClientRecord[]>(INITIAL_CRM_CLIENTS);
  const [notifications, setNotifications] = useState<AppNotification[]>(INITIAL_NOTIFICATIONS);
  const [favoriteBrandIds, setFavoriteBrandIds] = useState<string[]>([
    "brand-noor",
    "brand-layali",
  ]);
  const [savedPortfolioIds, setSavedPortfolioIds] = useState<string[]>(["pf-1", "pf-5"]);
  const [savedCastingIds, setSavedCastingIds] = useState<string[]>(["cast-bridal-2026"]);
  const [recentlyViewedLookIds, setRecentlyViewedLookIds] = useState<string[]>([
    "pf-3",
    "pf-10-dahlia",
  ]);
  const [recentlyViewedBrandIds, setRecentlyViewedBrandIds] = useState<string[]>([
    "brand-noor",
    "brand-salma",
  ]);
  const [engagementPrefs, setEngagementPrefs] =
    useState<UserEngagementPreferences>(INITIAL_ENGAGEMENT_PREFS);
  const [repeatCollabInvites, setRepeatCollabInvites] = useState<RepeatCollaborationInvite[]>(
    INITIAL_REPEAT_COLLAB_INVITES,
  );
  const [promotionalGrants, setPromotionalGrants] = useState<PromotionalGrantRecord[]>(
    INITIAL_PROMOTIONAL_GRANTS,
  );
  const [pendingBookingDraft, setPendingBookingDraft] = useState<PendingBookingDraft | null>(null);
  const [postAuthCallback, setPostAuthCallback] = useState<(() => void) | null>(null);
  const [activeGuidedFlow, setActiveGuidedFlow] = useState<GuidedFlowId | null>(null);
  const [activeAndroidFlow, setActiveAndroidFlow] = useState<AndroidRequiredFlowId | null>(null);

  // Admin Console state
  const [adminRole, setAdminRole] = useState<AdminStaffRole>("OWNER_SUPERADMIN");
  const [adminAuthStage, setAdminAuthStage] = useState<AdminAuthStage>("authenticated");
  const [adminSection, setAdminSection] = useState<AdminSectionId>("overview");
  const [adminPermissionDeniedBanner, setAdminPermissionDeniedBanner] = useState<string | null>(
    null,
  );
  const [adminSelectedUserTargetId, setAdminSelectedUserTargetId] = useState<string | null>(null);
  const [adminCampaignBuilderOpen, setAdminCampaignBuilderOpen] = useState(false);
  const [activeAdminFlow, setActiveAdminFlow] = useState<AdminRequiredFlowId | null>(null);

  const [growthCampaigns, setGrowthCampaigns] =
    useState<GrowthCampaignRecord[]>(INITIAL_GROWTH_CAMPAIGNS);
  const [campaignInvites, setCampaignInvites] =
    useState<CampaignInviteRecord[]>(INITIAL_CAMPAIGN_INVITES);
  const [cmsItems, setCmsItems] = useState<CmsContentItem[]>(INITIAL_CMS_ITEMS);
  const [moderationCases, setModerationCases] =
    useState<ModerationCaseRecord[]>(INITIAL_MODERATION_CASES);
  const [adminAuditEvents, setAdminAuditEvents] = useState<AdminAuditEvent[]>(INITIAL_AUDIT_EVENTS);
  const [featureFlags, setFeatureFlags] = useState<AdminFeatureFlag[]>(INITIAL_FEATURE_FLAGS);
  const [notificationJobs, setNotificationJobs] =
    useState<AdminNotificationJob[]>(INITIAL_NOTIFICATION_JOBS);
  const [adminStaff, setAdminStaff] = useState<AdminStaffMember[]>(INITIAL_ADMIN_STAFF);

  const [testPricing, setTestPricing] = useState<EditableTestPricing>(DEFAULT_TEST_PRICING);
  const [subscriptions, setSubscriptions] =
    useState<BrandSubscriptionRecord[]>(INITIAL_SUBSCRIPTIONS);
  const [feeLedger, setFeeLedger] = useState<MarketplaceFeeLedgerEntry[]>(INITIAL_FEE_LEDGER);
  const [safetyReports, setSafetyReports] = useState<SafetyReportRecord[]>(INITIAL_SAFETY_REPORTS);
  const [accountStanding, setAccountStanding] = useState<AccountStandingState>("GOOD_STANDING");
  const [appealSubmittedNote, setAppealSubmittedNote] = useState<string | null>(null);

  const [toasts, setToasts] = useState<ToastMessage[]>([]);

  const showToast = useCallback((title: string, tone: ToastMessage["tone"] = "plum") => {
    const id = `${Date.now()}-${Math.random().toString(36).slice(2, 6)}`;
    setToasts((prev) => [...prev.slice(-2), { id, title, tone }]);
    setTimeout(() => {
      setToasts((prev) => prev.filter((t) => t.id !== id));
    }, 3600);
  }, []);

  const currentScreen = screenStack[screenStack.length - 1] || { name: "root" };

  const pushScreen = useCallback((route: ScreenRoute) => {
    if (route.name === "portfolio_detail") {
      setRecentlyViewedLookIds((prev) =>
        [route.portfolioId, ...prev.filter((id) => id !== route.portfolioId)].slice(0, 6),
      );
    } else if (route.name === "brand_profile") {
      setRecentlyViewedBrandIds((prev) =>
        [route.brandId, ...prev.filter((id) => id !== route.brandId)].slice(0, 6),
      );
    }
    setScreenStack((prev) => [...prev, route]);
  }, []);

  const popScreen = useCallback(() => {
    setScreenStack((prev) => {
      if (prev.length > 1) return prev.slice(0, -1);
      return prev;
    });
  }, []);

  const resetToTab = useCallback((tab: string) => {
    setActiveTab(tab);
    setScreenStack([{ name: "root" }]);
  }, []);

  const switchRole = useCallback((role: UserRole) => {
    setActiveRole(role);
    setOnboardingStage("app");
    setScreenStack([{ name: "root" }]);
    if (role === "guest" || role === "client") {
      setActiveTab("home");
    } else if (role === "makeup_artist" || role === "beauty_center") {
      setActiveTab("pro_home");
    } else if (role === "model") {
      setActiveTab("model_castings");
    }
    setRoleSwitcherOpen(false);
  }, []);

  const getServicePriceForBranch = useCallback((service: ServiceItem, branchId: string) => {
    if (service.branchPriceOverrides && service.branchPriceOverrides[branchId] !== undefined) {
      return service.branchPriceOverrides[branchId];
    }
    return service.basePriceEgp;
  }, []);

  const getServiceDurationForBranch = useCallback((service: ServiceItem, branchId: string) => {
    if (
      service.branchDurationOverrides &&
      service.branchDurationOverrides[branchId] !== undefined
    ) {
      return service.branchDurationOverrides[branchId];
    }
    return service.durationMin;
  }, []);

  const toggleFavoriteBrand = useCallback(
    (brandId: string) => {
      if (activeRole === "guest") {
        setPendingAuthTargetRole("client");
        setOnboardingStage("phone_otp");
        showToast("سجّلي الدخول برقم هاتفك لحفظ البراند في المفضلة", "warning");
        return;
      }
      setFavoriteBrandIds((prev) => {
        const exists = prev.includes(brandId);
        showToast(exists ? "تمت الإزالة من المفضلة" : "تم الحفظ في قائمتك المفضلة", "plum");
        return exists ? prev.filter((id) => id !== brandId) : [...prev, brandId];
      });
    },
    [activeRole, showToast],
  );

  const toggleSavePortfolioItem = useCallback(
    (portfolioId: string) => {
      if (activeRole === "guest") {
        setPendingAuthTargetRole("client");
        setOnboardingStage("phone_otp");
        showToast("سجّلي الدخول برقم هاتفكِ لحفظ الإطلالة في المحفوظات", "warning");
        return;
      }
      setSavedPortfolioIds((prev) => {
        const exists = prev.includes(portfolioId);
        showToast(exists ? "تمت إزالة الإطلالة من المحفوظات" : "تم حفظ الإطلالة للرجوع إليها", "plum");
        return exists ? prev.filter((id) => id !== portfolioId) : [...prev, portfolioId];
      });
    },
    [activeRole, showToast],
  );

  const toggleSaveCasting = useCallback(
    (castingId: string) => {
      setSavedCastingIds((prev) => {
        const exists = prev.includes(castingId);
        showToast(
          exists ? "تمت إزالة الفرصة من المحفوظات" : "تم حفظ فرصة التعاون للرجوع إليها",
          "plum",
        );
        return exists ? prev.filter((id) => id !== castingId) : [...prev, castingId];
      });
    },
    [showToast],
  );

  const recordRecentlyViewed = useCallback((kind: "look" | "brand", id: string) => {
    if (kind === "look") {
      setRecentlyViewedLookIds((prev) => [id, ...prev.filter((x) => x !== id)].slice(0, 6));
    } else {
      setRecentlyViewedBrandIds((prev) => [id, ...prev.filter((x) => x !== id)].slice(0, 6));
    }
  }, []);

  const updateEngagementPrefs = useCallback(
    (updates: Partial<UserEngagementPreferences>) => {
      setEngagementPrefs((prev) => ({
        ...prev,
        ...updates,
        bookingTransactional: true,
        safetyAndSecurityAlerts: true,
      }));
      showToast("تم تحديث تفضيلات الإشعارات — تظل تنبيهات المواعيد والأمان نشطة دائماً", "success");
    },
    [showToast],
  );

  const startClientRebookFromBooking = useCallback(
    (bookingId: string) => {
      const prevBk = bookings.find((b) => b.id === bookingId);
      if (!prevBk) return;
      const firstServiceId = prevBk.items[0]?.serviceId;
      pushScreen({
        name: "booking_wizard",
        brandId: prevBk.brandId,
        branchId: prevBk.branchId,
        preselectedServiceId: firstServiceId,
        rebookFromBookingId: prevBk.id,
      });
      showToast(
        "إعادة الحجز: يتم فحص الأسعار والتوافر والسياسة الحالية دون نسخ العربون السابق",
        "plum",
      );
    },
    [bookings, pushScreen, showToast],
  );

  const createRepeatCollabInvite = useCallback(
    (params: {
      brandId: string;
      modelId: string;
      newSessionTitle: string;
      newDateLabel: string;
      newTimeWindow: string;
      venueName: string;
      venueType: StudioVenueType;
      compensationType: CompensationType;
      amountEgp?: number;
      deliverablesSummary: string;
      proposedPermissions: ContentPermissions;
    }): RepeatCollaborationInvite => {
      const brand = brands.find((b) => b.id === params.brandId) || brands[0];
      const model = models.find((m) => m.id === params.modelId) || models[0];
      const newSessId = `sess-rep-${Date.now()}`;
      const newCastId = `cast-rep-${Date.now()}`;
      const newAgrId = `agr-rep-${Date.now()}`;

      const newAgr: ModelAgreement = {
        id: newAgrId,
        sessionId: newSessId,
        castingId: newCastId,
        brandId: brand.id,
        brandName: brand.name,
        modelId: model.id,
        modelName: model.name,
        modelAvatar: model.avatarUrl,
        personalCallTime: params.newTimeWindow.split("–")[0]?.trim() || "١٢:٠٠ م",
        venueName: params.venueName,
        venueType: params.venueType,
        dateLabel: params.newDateLabel,
        compensationType: params.compensationType,
        amountEgp: params.amountEgp,
        deliverablesDescription: params.deliverablesSummary,
        deliveryDeadlineLabel: "خلال ٧ أيام من الجلسة الجديدة",
        permissions: {
          ...params.proposedPermissions,
          durationNote:
            "اتفاق جديد مستقل (الإصدار v1) — الموافقات السابقة لا تمنح حقوق تصوير أو إعلانات تلقائية.",
        },
        version: 1,
        brandApproved: true,
        modelApproved: false,
        status: "AWAITING_APPROVALS",
        deliverableStatus: "AWAITING_DELIVERY",
        paymentStatus: params.compensationType === "TFP" ? "TFP_EXCHANGE" : "PENDING",
        fulfillmentStatus: "OPEN",
        brandContactConsent: true,
        modelContactConsent: false,
        brandSubmittedReview: false,
        modelSubmittedReview: false,
      };

      const newSess: CollaborationSession = {
        id: newSessId,
        castingId: newCastId,
        brandId: brand.id,
        branchId: brand.branches[0].id,
        title: params.newSessionTitle,
        dateLabel: params.newDateLabel,
        timeWindow: params.newTimeWindow,
        venueName: params.venueName,
        venueType: params.venueType,
        sharedResourceLabel: "استوديو معتمد — جلسة تعاون متكرر بعقد مستقل",
        executionStatus: "SCHEDULED",
        agreementIds: [newAgrId],
      };

      const createdInvite: RepeatCollaborationInvite = {
        id: `rep-col-${Date.now()}`,
        brandId: brand.id,
        brandName: brand.name,
        brandAvatar: brand.avatarUrl,
        modelId: model.id,
        modelName: model.name,
        previousSessionTitle: "تعاون سابق مكتمل في سجل البراند",
        previousDateLabel: "أكتوبر ٢٠٢٦",
        newSessionTitle: params.newSessionTitle,
        newDateLabel: params.newDateLabel,
        newTimeWindow: params.newTimeWindow,
        venueName: params.venueName,
        venueType: params.venueType,
        compensationType: params.compensationType,
        amountEgp: params.amountEgp,
        deliverablesSummary: params.deliverablesSummary,
        proposedPermissions: newAgr.permissions,
        status: "PENDING_MODEL_CONSENT",
        linkedNewAgreementId: newAgrId,
      };

      setSessions((prev) => [newSess, ...prev]);
      setAgreements((prev) => [newAgr, ...prev]);
      setRepeatCollabInvites((prev) => [createdInvite, ...prev]);
      setNotifications((prev) => [
        {
          id: `notif-rep-${Date.now()}`,
          targetRole: "model",
          category: "collaboration",
          title: `دعوة تعاون جديد من ${brand.name}`,
          body: `أرسلت ${brand.name} دعوة لجلسة «${params.newSessionTitle}» باتفاق وحقوق صور جديدة مستقلة تنتظر موافقتكِ.`,
          timeLabel: "الآن",
          read: false,
          targetAgreementId: newAgrId,
        },
        ...prev,
      ]);
      showToast(
        `تم إرسال دعوة تعاون جديد إلى ${model.name} باتفاق وحقوق صور مستقلة تماماً (v1)`,
        "success",
      );
      return createdInvite;
    },
    [brands, models, showToast],
  );

  const respondToRepeatCollabInvite = useCallback(
    (inviteId: string, decision: "accept" | "decline") => {
      const inv = repeatCollabInvites.find((r) => r.id === inviteId);
      if (!inv) return;

      if (decision === "decline") {
        setRepeatCollabInvites((prev) =>
          prev.map((r) => (r.id === inviteId ? { ...r, status: "DECLINED" } : r)),
        );
        if (inv.linkedNewAgreementId) {
          setAgreements((prev) =>
            prev.map((ag) =>
              ag.id === inv.linkedNewAgreementId ? { ...ag, status: "CANCELLED" } : ag,
            ),
          );
        }
        showToast("تم الاعتذار عن دعوة التعاون الجديد دون أي التزام", "warning");
        return;
      }

      const model = models.find((m) => m.id === inv.modelId);
      let targetAgrId = inv.linkedNewAgreementId;
      if (!targetAgrId) {
        const generatedId = `agr-rep-${Date.now()}`;
        targetAgrId = generatedId;
        const newAgr: ModelAgreement = {
          id: generatedId,
          sessionId: "sess-bridal-2026",
          castingId: "cast-bridal-2026",
          brandId: inv.brandId,
          brandName: inv.brandName,
          modelId: inv.modelId,
          modelName: inv.modelName,
          modelAvatar: model?.avatarUrl || PHOTOS.warmEditorialModel1,
          personalCallTime: inv.newTimeWindow.split("–")[0]?.trim() || "١٢:٠٠ م",
          venueName: inv.venueName,
          venueType: inv.venueType,
          dateLabel: inv.newDateLabel,
          compensationType: inv.compensationType,
          amountEgp: inv.amountEgp,
          deliverablesDescription: inv.deliverablesSummary,
          deliveryDeadlineLabel: "خلال ٧ أيام من التصوير",
          permissions: inv.proposedPermissions,
          version: 1,
          brandApproved: true,
          modelApproved: Boolean(model?.photoVerified),
          status: model?.photoVerified ? "CONFIRMED" : "AWAITING_VERIFICATION",
          deliverableStatus: "AWAITING_DELIVERY",
          paymentStatus: inv.compensationType === "TFP" ? "TFP_EXCHANGE" : "PENDING",
          fulfillmentStatus: "OPEN",
          brandContactConsent: true,
          modelContactConsent: true,
          brandSubmittedReview: false,
          modelSubmittedReview: false,
        };
        setAgreements((prev) => [newAgr, ...prev]);
      }

      setRepeatCollabInvites((prev) =>
        prev.map((r) =>
          r.id === inviteId
            ? { ...r, status: "ACCEPTED_NEW_AGREEMENT", linkedNewAgreementId: targetAgrId }
            : r,
        ),
      );

      if (model && !model.photoVerified) {
        setLiveSelfieModal({ open: true, pendingAgreementId: targetAgrId });
        showToast(
          "تم قبول بنود الجلسة الجديدة — أكملي مطابقة الصورة السريعة لتثبيت الاتفاق الجديد",
          "warning",
        );
      } else {
        if (inv.linkedNewAgreementId) {
          setAgreements((prev) =>
            prev.map((ag) =>
              ag.id === inv.linkedNewAgreementId
                ? { ...ag, modelApproved: true, status: "CONFIRMED" }
                : ag,
            ),
          );
        }
        showToast("تم توقيع وتأكيد الاتفاق الجديد المستقل وحقوق الصور بنجاح!", "success");
      }
    },
    [models, repeatCollabInvites, showToast],
  );

  const requireAuthOrContinue = useCallback(
    (targetRole: AuthorizedRole, onAuthenticated: () => void) => {
      if (activeRole !== "guest") {
        onAuthenticated();
        return;
      }
      setPendingAuthTargetRole(targetRole);
      setPostAuthCallback(() => onAuthenticated);
      setOnboardingStage("phone_otp");
    },
    [activeRole],
  );

  const completeOtpAndContinue = useCallback(() => {
    if (!authorizedRoles.includes(pendingAuthTargetRole)) {
      setAuthorizedRoles((prev) => [...prev, pendingAuthTargetRole]);
    }
    setActiveRole(pendingAuthTargetRole);
    if (pendingBookingDraft && pendingAuthTargetRole === "client") {
      setOnboardingStage("app");
      showToast("تم توثيق الرقم وإعادة التحقق من إتاحة الموعد والسعر بنجاح", "success");
      if (postAuthCallback) {
        postAuthCallback();
        setPostAuthCallback(null);
      }
      return;
    }
    setOnboardingStage("profile_setup");
  }, [authorizedRoles, pendingAuthTargetRole, pendingBookingDraft, postAuthCallback, showToast]);

  // Booking Engine
  const createClientBooking = useCallback(
    (draft: PendingBookingDraft, notes?: string): ServiceBooking => {
      const brand = brands.find((b) => b.id === draft.brandId)!;
      const branch = brand.branches.find((br) => br.id === draft.branchId) || brand.branches[0];
      const zoneObj = branch.homeZones.find((z) => z.zone === draft.clientZone);
      const travelFeeEgp = draft.locationType === "client_home" ? zoneObj?.feeEgp || 600 : 0;
      const subtotalEgp = draft.items.reduce((acc, it) => acc + it.unitPriceEgp * it.units, 0);
      const totalEgp = subtotalEgp + travelFeeEgp;

      // Calculate deposit
      const depositAmountEgp = draft.items.reduce((acc, it) => {
        const srv = services.find((s) => s.id === it.serviceId);
        return acc + (srv?.depositRequiredEgp || 0) * it.units;
      }, 0);

      const allInstant = draft.items.every((it) => {
        const srv = services.find((s) => s.id === it.serviceId);
        return srv?.instantConfirm;
      });

      const status =
        allInstant && depositAmountEgp === 0
          ? "CONFIRMED"
          : allInstant && depositAmountEgp > 0
            ? "AWAITING_DEPOSIT"
            : "REQUESTED";

      const newBooking: ServiceBooking = {
        id: `bk-${Date.now().toString().slice(-4)}`,
        code: `BS-${Math.floor(5000 + Math.random() * 4000)}`,
        brandId: brand.id,
        brandName: brand.name,
        branchId: branch.id,
        branchName: branch.name,
        clientName: clientDisplayName,
        clientPhone: userPhone,
        source: "in_app",
        originSource: draft.originSource || "MARKETPLACE_DISCOVERY",
        items: draft.items,
        locationType: draft.locationType,
        clientZone: draft.locationType === "client_home" ? draft.clientZone : undefined,
        clientAddress: draft.locationType === "client_home" ? draft.clientAddress : undefined,
        travelFeeEgp,
        subtotalEgp,
        totalEgp,
        depositAmountEgp,
        depositStatus: depositAmountEgp > 0 ? "REQUIRED" : "NOT_REQUIRED",
        status,
        dateIso: draft.dateIso,
        dateLabel: draft.dateLabel,
        timeSlot: draft.timeSlot,
        policySnapshot: brand.cancellationPolicy,
        notes,
      };

      if (draft.sourcePortfolioId) {
        setPortfolio((prev) =>
          prev.map((p) =>
            p.id === draft.sourcePortfolioId
              ? { ...p, bookingIntentsCount: (p.bookingIntentsCount || 0) + 1 }
              : p,
          ),
        );
      }

      setBookings((prev) => [newBooking, ...prev]);
      setFeeLedger((prev) => [
        {
          id: `fee-${Date.now()}`,
          bookingId: newBooking.id,
          bookingCode: newBooking.code,
          brandId: brand.id,
          clientName: clientDisplayName,
          dateLabel: draft.dateLabel,
          originSource: newBooking.originSource || "MARKETPLACE_DISCOVERY",
          bookingTotalEgp: totalEgp,
          feeEgp:
            (newBooking.originSource || "MARKETPLACE_DISCOVERY") === "MARKETPLACE_DISCOVERY"
              ? Math.round((totalEgp * testPricing.marketplaceTakeRatePct) / 100)
              : 0,
          status:
            (newBooking.originSource || "MARKETPLACE_DISCOVERY") === "MARKETPLACE_DISCOVERY"
              ? "ESTIMATED_HYPOTHESIS"
              : "NO_FEE",
        },
        ...prev,
      ]);
      setPendingBookingDraft(null);
      setNotifications((prev) => [
        {
          id: `notif-${Date.now()}`,
          targetRole: brand.type,
          category: "booking",
          title: `طلب حجز جديد — ${newBooking.code}`,
          body: `${clientDisplayName} أرسلت طلب حجز ليوم ${draft.dateLabel} الساعة ${draft.timeSlot}.`,
          timeLabel: "الآن",
          read: false,
          targetBookingId: newBooking.id,
        },
        ...prev,
      ]);
      return newBooking;
    },
    [brands, clientDisplayName, services, testPricing.marketplaceTakeRatePct, userPhone],
  );

  const markDepositSentByClient = useCallback(
    (bookingId: string) => {
      setBookings((prev) =>
        prev.map((b) =>
          b.id === bookingId
            ? {
                ...b,
                depositStatus: "MARKED_SENT",
              }
            : b,
        ),
      );
      showToast("تم إشعار البراند بإرسال العربون — سيُؤكد الحجز بعد تحقق البراند يدوياً", "warning");
    },
    [showToast],
  );

  const approveBookingByBusiness = useCallback(
    (bookingId: string) => {
      setBookings((prev) =>
        prev.map((b) => {
          if (b.id !== bookingId) return b;
          const nextStatus =
            b.depositAmountEgp > 0 && b.depositStatus !== "VERIFIED_MANUALLY"
              ? "AWAITING_DEPOSIT"
              : "CONFIRMED";
          return { ...b, status: nextStatus };
        }),
      );
      showToast("تمت الموافقة على الطلب وتحديث سعة التقويم", "success");
    },
    [showToast],
  );

  const declineBookingByBusiness = useCallback(
    (bookingId: string) => {
      setBookings((prev) =>
        prev.map((b) => (b.id === bookingId ? { ...b, status: "REJECTED" } : b)),
      );
      showToast("تم الاعتذار عن طلب الحجز وتحرير الموعد", "danger");
    },
    [showToast],
  );

  const confirmDepositByBusiness = useCallback(
    (bookingId: string) => {
      setBookings((prev) =>
        prev.map((b) =>
          b.id === bookingId
            ? {
                ...b,
                depositStatus: "VERIFIED_MANUALLY",
                status: "CONFIRMED",
              }
            : b,
        ),
      );
      showToast("تم تأكيد استلام العربون يدوياً وتثبيت الحجز كـ مؤكد", "success");
    },
    [showToast],
  );

  const completeBookingByBusiness = useCallback(
    (bookingId: string) => {
      setBookings((prev) =>
        prev.map((b) => (b.id === bookingId ? { ...b, status: "COMPLETED" } : b)),
      );
      showToast("تم تسجيل إتمام الموعد بنجاح", "success");
    },
    [showToast],
  );

  const rescheduleBooking = useCallback(
    (bookingId: string, newDateLabel: string, newTimeSlot: string) => {
      setBookings((prev) =>
        prev.map((b) =>
          b.id === bookingId
            ? {
                ...b,
                dateLabel: newDateLabel,
                timeSlot: newTimeSlot,
              }
            : b,
        ),
      );
      showToast("تمت إعادة جدولة الموعد مع الاحتفاظ بسجل السياسة بأمان", "success");
    },
    [showToast],
  );

  const cancelBooking = useCallback(
    (bookingId: string, by: "client" | "business") => {
      setBookings((prev) =>
        prev.map((b) =>
          b.id === bookingId
            ? {
                ...b,
                status: by === "client" ? "CANCELLED_BY_CLIENT" : "CANCELLED_BY_BUSINESS",
              }
            : b,
        ),
      );
      showToast("تم إلغاء الحجز وتحرير الموعد في التقويم وفق السياسة", "warning");
    },
    [showToast],
  );

  const addManualExternalBooking = useCallback(
    (params: {
      brandId: string;
      branchId: string;
      clientName: string;
      clientPhone: string;
      serviceId: string;
      dateLabel: string;
      timeSlot: string;
    }) => {
      const brand = brands.find((b) => b.id === params.brandId)!;
      const branch = brand.branches.find((br) => br.id === params.branchId) || brand.branches[0];
      const srv = services.find((s) => s.id === params.serviceId) || services[0];
      const unitPrice = getServicePriceForBranch(srv, branch.id);

      const manualBooking: ServiceBooking = {
        id: `bk-ext-${Date.now().toString().slice(-4)}`,
        code: `EXT-${Math.floor(100 + Math.random() * 899)}`,
        brandId: brand.id,
        brandName: brand.name,
        branchId: branch.id,
        branchName: branch.name,
        clientName: `${params.clientName} (حجز هاتفي/واتساب)`,
        clientPhone: params.clientPhone,
        source: "external_manual",
        originSource: "MANUAL_EXTERNAL",
        items: [
          {
            serviceId: srv.id,
            title: srv.title,
            unitPriceEgp: unitPrice,
            units: 1,
            durationMin: srv.durationMin,
          },
        ],
        locationType: "in_branch",
        travelFeeEgp: 0,
        subtotalEgp: unitPrice,
        totalEgp: unitPrice,
        depositAmountEgp: 0,
        depositStatus: "NOT_REQUIRED",
        status: "CONFIRMED",
        dateIso: "2026-11-18",
        dateLabel: params.dateLabel,
        timeSlot: params.timeSlot,
        policySnapshot: "حجز خارجي مسجل يدوياً لحجز المورد الزمني — لا يمنح أهلية تقييم موثق.",
      };

      setBookings((prev) => [manualBooking, ...prev]);
      setFeeLedger((prev) => [
        {
          id: `fee-ext-${Date.now()}`,
          bookingId: manualBooking.id,
          bookingCode: manualBooking.code,
          brandId: brand.id,
          clientName: `${params.clientName} (واتساب/هاتف)`,
          dateLabel: params.dateLabel,
          originSource: "MANUAL_EXTERNAL",
          bookingTotalEgp: unitPrice,
          feeEgp: 0,
          status: "NO_FEE",
        },
        ...prev,
      ]);
      setCrmClients((prev) => [
        {
          id: `crm-${Date.now()}`,
          brandId: brand.id,
          branchId: branch.id,
          name: params.clientName,
          phone: params.clientPhone,
          source: "whatsapp_manual",
          totalVisits: 1,
          lastVisitLabel: params.dateLabel,
          notes: "أضيفت عبر الحجز اليدوي الهاتفي داخل سجل البراند الخاص فقط.",
          preferences: ["حجز خارجي سريع"],
          upcomingBookingLabel: `${params.dateLabel} • ${params.timeSlot}`,
        },
        ...prev,
      ]);
      showToast("تم تثبيت الحجز الخارجي في التقويم الموحّد (٠ ج.م عمولة منصة)", "success");
    },
    [brands, getServicePriceForBranch, services, showToast],
  );

  const addBlockedSlot = useCallback(
    (params: {
      brandId: string;
      branchId: string;
      dateLabel: string;
      timeSlot: string;
      reason: string;
    }) => {
      setBlockedSlots((prev) => [
        {
          id: `blk-${Date.now()}`,
          ...params,
        },
        ...prev,
      ]);
      showToast("تم حجب الفترة الزمنية من التوافر في التقويم بنجاح", "plum");
    },
    [showToast],
  );

  const removeBlockedSlot = useCallback(
    (slotId: string) => {
      setBlockedSlots((prev) => prev.filter((s) => s.id !== slotId));
      showToast("تم تحرير الفترة الزمنية وإعادتها للتوافر", "success");
    },
    [showToast],
  );

  const updateCrmClientDetails = useCallback(
    (clientId: string, updates: { notes?: string; preferences?: string[] }) => {
      setCrmClients((prev) => prev.map((c) => (c.id === clientId ? { ...c, ...updates } : c)));
      showToast("تم حفظ ملاحظات وتفضيلات العميلة في سجل البراند الخاص", "success");
    },
    [showToast],
  );

  const submitVerifiedServiceReview = useCallback(
    (bookingId: string, rating: number, comment: string) => {
      const bk = bookings.find((b) => b.id === bookingId);
      if (!bk || bk.source !== "in_app" || bk.status !== "COMPLETED") {
        showToast("التقييم الموثق متاح فقط للحجوزات المكتملة داخل التطبيق", "danger");
        return;
      }
      const newRev: ServiceReview = {
        id: `rev-${Date.now()}`,
        brandId: bk.brandId,
        bookingId: bk.id,
        clientName: bk.clientName,
        serviceTitle: bk.items.map((i) => i.title).join(" + "),
        branchName: bk.branchName,
        rating,
        comment,
        dateLabel: "الآن",
        verifiedInApp: true,
      };
      setServiceReviews((prev) => [newRev, ...prev]);
      setBookings((prev) =>
        prev.map((b) => (b.id === bookingId ? { ...b, reviewSubmitted: true } : b)),
      );
      showToast("شكراً لكِ! تم نشر تقييمك الموثق للخدمة", "success");
    },
    [bookings, showToast],
  );

  // Catalog & Team
  const upsertService = useCallback(
    (item: Omit<ServiceItem, "id"> & { id?: string }) => {
      if (item.id) {
        setServices((prev) =>
          prev.map((s) => (s.id === item.id ? ({ ...item, id: item.id } as ServiceItem) : s)),
        );
        showToast("تم تحديث تفاصيل الخدمة وتسعيرها", "success");
      } else {
        const created: ServiceItem = {
          ...item,
          id: `srv-${Date.now()}`,
        };
        setServices((prev) => [created, ...prev]);
        showToast("تمت إضافة الخدمة الجديدة إلى كتالوج البراند", "success");
      }
    },
    [showToast],
  );

  const addPortfolioItem = useCallback(
    (params: {
      ownerId: string;
      ownerType: "brand" | "model";
      title: string;
      caption: string;
      category: string;
      imageUrl?: string;
      linkedServiceId?: string;
      branchId?: string;
      collaborationTag?: string;
    }): PortfolioItem => {
      const fallbackImages = [
        PHOTOS.softRedLip,
        PHOTOS.artistApplyingBrush,
        PHOTOS.hijabGraceful,
        PHOTOS.closeupGlow,
      ];
      const newItem: PortfolioItem = {
        id: `pf-${Date.now()}`,
        ownerId: params.ownerId,
        ownerType: params.ownerType,
        imageUrl:
          params.imageUrl || fallbackImages[Math.floor(Math.random() * fallbackImages.length)],
        title: params.title,
        caption: params.caption,
        category: params.category as ServiceCategory,
        linkedServiceId: params.linkedServiceId,
        branchId: params.branchId,
        rightsApproved: true,
        collaborationTag: params.collaborationTag,
        viewsCount: 1,
        savesCount: 0,
        bookingIntentsCount: 0,
        featuredInDiscovery: true,
      };
      setPortfolio((prev) => [newItem, ...prev]);
      showToast("تمت إضافة العمل الجديد إلى المعرض مع الإقرار بحقوق النشر", "success");
      return newItem;
    },
    [showToast],
  );

  const inviteTeamMember = useCallback(
    (brandId: string, member: Omit<TeamMember, "id">) => {
      setBrands((prev) =>
        prev.map((b) =>
          b.id === brandId
            ? {
                ...b,
                team: [...b.team, { ...member, id: `tm-${Date.now()}` }],
              }
            : b,
        ),
      );
      showToast("تم إرسال الدعوة وتخصيص صلاحيات الفرع للموظفة", "success");
    },
    [showToast],
  );

  const toggleTeamPermission = useCallback(
    (brandId: string, memberId: string, permKey: keyof TeamMember["permissions"]) => {
      setBrands((prev) =>
        prev.map((b) => {
          if (b.id !== brandId) return b;
          return {
            ...b,
            team: b.team.map((m) =>
              m.id === memberId
                ? {
                    ...m,
                    permissions: {
                      ...m.permissions,
                      [permKey]: !m.permissions[permKey],
                    },
                  }
                : m,
            ),
          };
        }),
      );
      showToast("تم تحديث مصفوفة الصلاحيات للفرع فوراً", "plum");
    },
    [showToast],
  );

  const updateBrandProfileInfo = useCallback(
    (brandId: string, updates: Partial<Pick<Brand, "name" | "bio" | "whatsappNumber">>) => {
      setBrands((prev) => prev.map((b) => (b.id === brandId ? { ...b, ...updates } : b)));
      showToast("تم حفظ تحديثات هوية البراند", "success");
    },
    [showToast],
  );

  // Monetization & Subscription Test Actions
  const updateTestPricing = useCallback(
    (updates: Partial<EditableTestPricing>) => {
      setTestPricing((prev) => ({ ...prev, ...updates }));
      showToast("تم تحديث افتراضات التسعير الاختبارية في البروتوتايب", "plum");
    },
    [showToast],
  );

  const setBrandSubscriptionState = useCallback(
    (brandId: string, planId: SubscriptionPlanId, nextState: SubscriptionState) => {
      setSubscriptions((prev) =>
        prev.map((sub) => {
          if (sub.brandId !== brandId) return sub;
          const price =
            planId === "center_pro"
              ? testPricing.centerProMonthlyEgp +
                sub.extraBranchesCount * testPricing.extraBranchMonthlyEgp
              : planId === "artist_pro"
                ? testPricing.artistProMonthlyEgp
                : 0;
          const historyLine =
            nextState === "TRIAL_ACTIVE"
              ? {
                  id: `inv-${Date.now()}`,
                  dateLabel: "الآن",
                  description: "تفعيل فترة تجريبية مجانية ١٤ يوماً (بدون خصم مالي)",
                  amountEgp: 0,
                  status: "TRIAL_NO_CHARGE" as const,
                }
              : nextState === "BILLING_PENDING"
                ? {
                    id: `inv-${Date.now()}`,
                    dateLabel: "الآن",
                    description:
                      "طلب ترقية بانتظار التحقق من موفر الفوترة (Play Billing قيد المراجعة)",
                    amountEgp: price,
                    status: "PENDING_VERIFICATION" as const,
                  }
                : nextState === "PRO_ACTIVE"
                  ? {
                      id: `inv-${Date.now()}`,
                      dateLabel: "الآن",
                      description: "محاكاة تفعيل باقة Pro لأغراض اختبار المنتج",
                      amountEgp: price,
                      status: "SIMULATED_RECEIPT" as const,
                    }
                  : null;
          return {
            ...sub,
            planId,
            state: nextState,
            trialDaysLeft: nextState === "TRIAL_ACTIVE" ? 14 : 0,
            billingHistory: historyLine ? [historyLine, ...sub.billingHistory] : sub.billingHistory,
          };
        }),
      );
      const msgMap: Record<SubscriptionState, string> = {
        FREE: "تم التحويل للباقة الأساسية المجانية — جميع السجلات والاتفاقات محفوظة بالكامل",
        TRIAL_ACTIVE: "بدأت الفترة التجريبية المجانية لمدة ١٤ يوماً بنجاح",
        PRO_ACTIVE: "تم تفعيل وضع باقة Pro التجريبي لاختبار المزايا",
        BILLING_PENDING: "حالة الفوترة معلّقة — لا تُفعّل الامتيازات دون إيصال موثق من الخادم",
        CANCEL_SCHEDULED: "تم إلغاء التجديد التلقائي مع استمرار المزايا لنهاية الدورة",
        TRIAL_EXPIRED:
          "انتهت التجربة — تظل الحجوزات الحالية وسجلات الاتفاقات وتقارير السلامة متاحة دائماً",
      };
      showToast(
        msgMap[nextState],
        nextState === "BILLING_PENDING" || nextState === "TRIAL_EXPIRED" ? "warning" : "success",
      );
    },
    [showToast, testPricing],
  );

  const toggleFeaturedPlacement = useCallback(
    (brandId: string) => {
      setSubscriptions((prev) =>
        prev.map((s) =>
          s.brandId === brandId ? { ...s, featuredPlacementActive: !s.featuredPlacementActive } : s,
        ),
      );
      setBrands((prev) =>
        prev.map((b) => (b.id === brandId ? { ...b, featuredPromoted: !b.featuredPromoted } : b)),
      );
      showToast("تم تحديث حالة الترويج المميز بوسم «مُروَّج» واضح في الاستكشاف", "plum");
    },
    [showToast],
  );

  const togglePromotedCasting = useCallback(
    (brandId: string, castingId: string) => {
      setSubscriptions((prev) =>
        prev.map((s) => {
          if (s.brandId !== brandId) return s;
          const exists = s.promotedCastingIds.includes(castingId);
          return {
            ...s,
            promotedCastingIds: exists
              ? s.promotedCastingIds.filter((id) => id !== castingId)
              : [...s.promotedCastingIds, castingId],
          };
        }),
      );
      setCastings((prev) =>
        prev.map((c) => (c.id === castingId ? { ...c, isPromoted: !c.isPromoted } : c)),
      );
      showToast("تم تحديث حالة ترويج فرصة الـ Casting المعتمدة", "plum");
    },
    [showToast],
  );

  const disputeFeeLedgerEntry = useCallback(
    (entryId: string, reason: string) => {
      setFeeLedger((prev) =>
        prev.map((f) =>
          f.id === entryId ? { ...f, status: "DISPUTED", disputeReason: reason } : f,
        ),
      );
      showToast("تم تسجيل الاعتراض على الرسوم لمراجعة سجل المصدر (Attribution)", "warning");
    },
    [showToast],
  );

  // Trust, Safety & Moderation Actions
  const submitSafetyReport = useCallback(
    (params: {
      targetId?: string;
      targetLabel: string;
      targetType: SafetyReportRecord["targetType"];
      reason: string;
      note: string;
    }) => {
      const refCode = `SAF-${Math.floor(810 + Math.random() * 180)}`;
      const created: SafetyReportRecord = {
        id: `rep-${Date.now()}`,
        referenceCode: refCode,
        targetId: params.targetId,
        targetLabel: params.targetLabel,
        targetType: params.targetType,
        reason: params.reason,
        note: params.note,
        createdAtLabel: "الآن",
        status: "SUBMITTED",
      };
      setSafetyReports((prev) => [created, ...prev]);
      showToast(
        `تم استلام البلاغ برقم ${refCode} — يمكنكِ متابعة قرار المراجعة في مركز البلاغات`,
        "success",
      );
    },
    [showToast],
  );

  const updateSafetyReportStatus = useCallback(
    (reportId: string, nextStatus: SafetyReportRecord["status"]) => {
      const targetReport = safetyReports.find((r) => r.id === reportId);
      setSafetyReports((prev) =>
        prev.map((r) =>
          r.id === reportId
            ? {
                ...r,
                status: nextStatus,
                resolutionSummary:
                  nextStatus === "RESTRICTED"
                    ? "تم تقييد الإعلان/المحتوى المخالف مؤقتاً وإيقاف التقديم عليه لحين استكمال التحقيق."
                    : nextStatus === "RESOLVED"
                      ? "تم الفصل في البلاغ وتوثيق القرار في سجل التدقيق الأمني وإغلاق الحالة."
                      : undefined,
              }
            : r,
        ),
      );
      if (targetReport?.targetType === "casting" && targetReport.targetId) {
        setCastings((prev) =>
          prev.map((c) =>
            c.id === targetReport.targetId
              ? {
                  ...c,
                  moderationRestricted: nextStatus === "RESTRICTED",
                  status: nextStatus === "RESOLVED" ? "CLOSED" : c.status,
                }
              : c,
          ),
        );
      }
      showToast(
        nextStatus === "RESTRICTED"
          ? "تم تقييد الفرصة المخالفة لحماية المستخدمات"
          : "تم تحديث حالة معالجة البلاغ",
        nextStatus === "RESTRICTED" ? "warning" : "success",
      );
    },
    [safetyReports, showToast],
  );

  const setModelContractEligibility = useCallback(
    (modelId: string, state: ModelContractEligibilityState) => {
      setModels((prev) =>
        prev.map((m) => (m.id === modelId ? { ...m, contractEligibilityState: state } : m)),
      );
      showToast("تم تحديث حالة الأهلية التعاقدية للموديل لأغراض الاختبار", "plum");
    },
    [showToast],
  );

  const submitAccountAppeal = useCallback(
    (note: string) => {
      setAppealSubmittedNote(note);
      showToast("تم تقديم طلب الالتماس والمراجعة لفريق الثقة والسلامة", "success");
    },
    [showToast],
  );

  // Model & Collaborations
  const createModelProfileQuick = useCallback(
    (params: {
      name: string;
      city: string;
      district: string;
      hijabStyling: ModelProfile["hijabStyling"];
    }) => {
      setModels((prev) =>
        prev.map((m) =>
          m.id === activeModelId
            ? {
                ...m,
                name: params.name || m.name,
                city: params.city || m.city,
                district: params.district || m.district,
                hijabStyling: params.hijabStyling,
                ageDeclared18Plus: true,
                phoneVerified: true,
              }
            : m,
        ),
      );
      showToast("تم إعداد ملف الموديل المهني (١٨+) — يمكنك التقديم على الفرص فوراً", "success");
    },
    [activeModelId, showToast],
  );

  const updateOpenToCollaborate = useCallback(
    (modelId: string, updates: ModelProfile["openToCollaborate"]) => {
      setModels((prev) =>
        prev.map((m) => (m.id === modelId ? { ...m, openToCollaborate: updates } : m)),
      );
      showToast(
        updates.active
          ? "تم نشر إعلان «متاحة للتعاون» للبراندات المعتمدة"
          : "تم إيقاف حالة التوافر مؤقتاً",
        "success",
      );
    },
    [showToast],
  );

  const applyToCasting = useCallback(
    (castingId: string, note: string) => {
      const model = models.find((m) => m.id === activeModelId)!;
      const existing = applications.find(
        (a) => a.castingId === castingId && a.modelId === activeModelId,
      );
      if (existing) {
        showToast("لديكِ طلب مقدم بالفعل على هذه الفرصة", "warning");
        return;
      }
      const newApp: CastingApplication = {
        id: `app-${Date.now()}`,
        castingId,
        modelId: model.id,
        modelName: model.name,
        modelAvatar: model.avatarUrl,
        modelCity: `${model.city} • ${model.district}`,
        photoVerified: model.photoVerified,
        note,
        appliedAtLabel: "الآن",
        status: "SUBMITTED",
      };
      setApplications((prev) => [newApp, ...prev]);
      showToast("تم إرسال تقديمك بنجاح إلى البراند!", "success");
    },
    [activeModelId, applications, models, showToast],
  );

  const inviteModelToCollaborate = useCallback(
    (modelId: string, castingId: string, personalNote: string) => {
      const model = models.find((m) => m.id === modelId)!;
      const newInvite: CastingApplication = {
        id: `inv-${Date.now()}`,
        castingId,
        modelId: model.id,
        modelName: model.name,
        modelAvatar: model.avatarUrl,
        modelCity: `${model.city} • ${model.district}`,
        photoVerified: model.photoVerified,
        note: personalNote,
        appliedAtLabel: "الآن",
        status: "OFFERED",
        isDirectInvitation: true,
      };
      setApplications((prev) => [newInvite, ...prev]);
      showToast(`تم إرسال دعوة تعاون مهنية إلى ${model.name}`, "success");
    },
    [models, showToast],
  );

  const createCastingCall = useCallback(
    (params: {
      brandId: string;
      branchId: string;
      title: string;
      creativeBrief: string;
      category: string;
      venueName: string;
      venueType: StudioVenueType;
      dateLabel: string;
      timeWindow: string;
      modelSlots: number;
      compensationType: CompensationType;
      cashAmountEgp?: number;
      tfpDeliverablesSummary: string;
      visibility?: "public_pro" | "invite_only";
      isPromoted?: boolean;
      defaultPermissions?: ContentPermissions;
    }): CastingCall => {
      const brand = brands.find((b) => b.id === params.brandId)!;
      const branch = brand.branches.find((br) => br.id === params.branchId) || brand.branches[0];
      const castingId = `cast-${Date.now()}`;
      const newCasting: CastingCall = {
        id: castingId,
        brandId: brand.id,
        brandName: brand.name,
        brandAvatar: brand.avatarUrl,
        branchId: branch.id,
        title: params.title,
        creativeBrief: params.creativeBrief,
        category: params.category,
        city: branch.city,
        district: branch.district,
        venueName: params.venueName,
        venueType: params.venueType,
        dateLabel: params.dateLabel,
        timeWindow: params.timeWindow,
        durationHours: 5,
        modelSlots: params.modelSlots,
        confirmedCount: 0,
        compensationType: params.compensationType,
        cashAmountEgp: params.cashAmountEgp,
        tfpDeliverablesSummary: params.tfpDeliverablesSummary,
        deliveryDeadlineDays: 10,
        requirements: [
          "العمر ١٨+ عاماً والتصوير داخل موقع مهني معتمد فقط",
          "موافقة مستقلة لكل موديل على بنود النشر والوقت",
        ],
        status: "OPEN",
        coverUrl: PHOTOS.btsPhotoshoot,
        visibility: params.visibility || "public_pro",
        isPromoted: params.isPromoted || false,
        defaultPermissions: params.defaultPermissions || {
          portfolio: true,
          socialMedia: true,
          paidAdvertising: false,
          otherCommercial: false,
          durationNote: "الإعلانات الممولة والاستخدام التجاري مغلقان افتراضياً.",
        },
      };

      const newSession: CollaborationSession = {
        id: `sess-${Date.now()}`,
        castingId,
        brandId: brand.id,
        branchId: branch.id,
        title: `${params.title} (${params.modelSlots} موديلز)`,
        dateLabel: params.dateLabel,
        timeWindow: params.timeWindow,
        venueName: params.venueName,
        venueType: params.venueType,
        sharedResourceLabel: "قاعة التصوير المعتمدة (حجز مورد واحد مشترك للجلسة)",
        executionStatus: "SCHEDULED",
        agreementIds: [],
      };

      setCastings((prev) => [newCasting, ...prev]);
      setSessions((prev) => [newSession, ...prev]);
      showToast("تم نشر فرصة الـ Casting وإنشاء وعاء الجلسة بنجاح", "success");
      return newCasting;
    },
    [brands, showToast],
  );

  const seedDemoApplicationsForCasting = useCallback(
    (castingId: string) => {
      const candidateModels = models.slice(0, 3);
      const generated: CastingApplication[] = candidateModels.map((m, idx) => ({
        id: `app-sim-${Date.now()}-${idx}`,
        castingId,
        modelId: m.id,
        modelName: m.name,
        modelAvatar: m.avatarUrl,
        modelCity: `${m.city} • ${m.district}`,
        photoVerified: m.photoVerified,
        note: `تقديم مهني من ${m.name} (${m.hijabStyling}) — جاهزة للحضور في الموعد المحدد بالمقر المعتمد.`,
        appliedAtLabel: "الآن",
        status: "SUBMITTED",
      }));
      setApplications((prev) => [...generated, ...prev]);
      showToast("وصلت ٣ طلبات تقديم من موديلز — يمكنكِ قبول كل موديل باتفاق مستقل", "success");
    },
    [models, showToast],
  );

  const updateApplicationStatus = useCallback(
    (appId: string, status: CastingApplication["status"]) => {
      setApplications((prev) => prev.map((a) => (a.id === appId ? { ...a, status } : a)));
      showToast("تم تحديث حالة المرشحة", "plum");
    },
    [showToast],
  );

  const sendProposalAndCreateAgreement = useCallback(
    (appId: string, callTime: string, amountEgp?: number): ModelAgreement | undefined => {
      const app = applications.find((a) => a.id === appId);
      if (!app) return undefined;
      const casting = castings.find((c) => c.id === app.castingId);
      if (!casting) return undefined;
      let session = sessions.find((s) => s.castingId === casting.id);
      const sessionId = session ? session.id : `sess-${Date.now()}`;

      const newAgr: ModelAgreement = {
        id: `agr-${Date.now()}`,
        sessionId,
        castingId: casting.id,
        brandId: casting.brandId,
        brandName: casting.brandName,
        modelId: app.modelId,
        modelName: app.modelName,
        modelAvatar: app.modelAvatar,
        personalCallTime: callTime,
        venueName: casting.venueName,
        venueType: casting.venueType,
        dateLabel: casting.dateLabel,
        compensationType: casting.compensationType,
        amountEgp: amountEgp ?? casting.cashAmountEgp,
        deliverablesDescription: casting.tfpDeliverablesSummary,
        deliveryDeadlineLabel: "خلال ١٠ أيام من الجلسة",
        permissions: {
          portfolio: true,
          socialMedia: true,
          paidAdvertising: false,
          otherCommercial: false,
          durationNote: "معرض الأعمال والسوشيال ميديا فقط؛ الإعلانات الممولة مغلقة افتراضياً.",
        },
        version: 1,
        brandApproved: true,
        modelApproved: false,
        status: "AWAITING_APPROVALS",
        deliverableStatus: "AWAITING_DELIVERY",
        paymentStatus: casting.compensationType === "TFP" ? "TFP_EXCHANGE" : "PENDING",
        fulfillmentStatus: "OPEN",
        brandContactConsent: true,
        modelContactConsent: false,
        brandSubmittedReview: false,
        modelSubmittedReview: false,
      };

      setAgreements((prev) => [...prev, newAgr]);
      if (session) {
        setSessions((prev) =>
          prev.map((s) =>
            s.id === session!.id ? { ...s, agreementIds: [...s.agreementIds, newAgr.id] } : s,
          ),
        );
      }
      setApplications((prev) =>
        prev.map((a) => (a.id === appId ? { ...a, status: "OFFERED", agreementId: newAgr.id } : a)),
      );
      showToast(`تم إرسال اتفاق مستقل إلى ${app.modelName}`, "success");
      return newAgr;
    },
    [applications, castings, sessions, showToast],
  );

  const updateAgreementPermissions = useCallback(
    (agreementId: string, perms: ContentPermissions) => {
      const isModelActor = activeRole === "model";
      setAgreements((prev) =>
        prev.map((ag) =>
          ag.id === agreementId
            ? {
                ...ag,
                permissions: perms,
                version: ag.version + 1,
                brandApproved: !isModelActor,
                modelApproved: isModelActor,
                status: "AWAITING_APPROVALS",
              }
            : ag,
        ),
      );
      showToast(
        "تم تحديث مصفوفة حقوق الصور وإنشاء نسخة اتفاق جديدة تتطلب إعادة موافقة الطرف الآخر",
        "warning",
      );
    },
    [activeRole, showToast],
  );

  const proposeAgreementCounterOffer = useCallback(
    (agreementId: string, note: string, proposedAmount?: number) => {
      setAgreements((prev) =>
        prev.map((ag) =>
          ag.id === agreementId
            ? {
                ...ag,
                counterOfferNote: note,
                amountEgp: proposedAmount ?? ag.amountEgp,
                version: ag.version + 1,
                brandApproved: false,
                modelApproved: true,
                status: "AWAITING_APPROVALS",
              }
            : ag,
        ),
      );
      showToast("تم إرسال اقتراح التعديل — يلزم موافقة الطرف الآخر على نفس النسخة", "warning");
    },
    [showToast],
  );

  const openLiveSelfie = useCallback((pendingAgreementId?: string) => {
    setLiveSelfieModal({ open: true, pendingAgreementId });
  }, []);

  const closeLiveSelfie = useCallback(() => {
    setLiveSelfieModal({ open: false });
  }, []);

  const completeLiveSelfieSuccess = useCallback(() => {
    const pendingAgrId = liveSelfieModal.pendingAgreementId;
    setModels((prev) =>
      prev.map((m) =>
        m.id === activeModelId
          ? { ...m, photoVerified: true, photoVerifiedDate: "١٢ نوفمبر ٢٠٢٦" }
          : m,
      ),
    );
    if (pendingAgrId) {
      setAgreements((prev) =>
        prev.map((ag) =>
          ag.id === pendingAgrId
            ? {
                ...ag,
                modelApproved: true,
                status: ag.brandApproved ? "CONFIRMED" : "AWAITING_APPROVALS",
              }
            : ag,
        ),
      );
      setApplications((prev) =>
        prev.map((a) =>
          a.agreementId === pendingAgrId ? { ...a, status: "ACCEPTED", photoVerified: true } : a,
        ),
      );
      showToast("نجح فحص الصورة الحية وتأكّد الاتفاق رسمياً في جدول مواعيدك!", "success");
    } else {
      showToast("تم اجتياز مطابقة الصورة الحية وتحديث شارة حسابك", "success");
    }
    setLiveSelfieModal({ open: false });
  }, [activeModelId, liveSelfieModal.pendingAgreementId, showToast]);

  const approveAgreementByModel = useCallback(
    (agreementId: string) => {
      const ag = agreements.find((x) => x.id === agreementId);
      if (!ag) return;
      const model = models.find((m) => m.id === ag.modelId);
      const elig = model?.contractEligibilityState || "ELIGIBLE_FOR_AGREEMENT";
      if (elig !== "ELIGIBLE_FOR_AGREEMENT") {
        showToast(
          "لا يمكن تأكيد الاتفاق نهائياً قبل استيفاء فحص الأهلية التعاقدية (راجعي حالة الأهلية في ملفكِ)",
          "danger",
        );
        return;
      }
      if (model && !model.photoVerified) {
        setAgreements((prev) =>
          prev.map((item) =>
            item.id === agreementId ? { ...item, status: "AWAITING_VERIFICATION" } : item,
          ),
        );
        openLiveSelfie(agreementId);
        showToast("قبل تأكيد أول تعاون: يلزم إتمام مطابقة الصورة الحية السريعة", "warning");
        return;
      }
      setAgreements((prev) =>
        prev.map((item) =>
          item.id === agreementId
            ? {
                ...item,
                modelApproved: true,
                status: item.brandApproved ? "CONFIRMED" : "AWAITING_APPROVALS",
              }
            : item,
        ),
      );
      setApplications((prev) =>
        prev.map((a) => (a.agreementId === agreementId ? { ...a, status: "ACCEPTED" } : a)),
      );
      showToast("تمت الموافقة وتأكيد الاتفاق في التقويم بنجاح!", "success");
    },
    [agreements, models, openLiveSelfie, showToast],
  );

  const approveAgreementByBrand = useCallback(
    (agreementId: string) => {
      setAgreements((prev) =>
        prev.map((item) =>
          item.id === agreementId
            ? {
                ...item,
                brandApproved: true,
                status: item.modelApproved ? "CONFIRMED" : "AWAITING_APPROVALS",
              }
            : item,
        ),
      );
      showToast("تم اعتماد نسخة الاتفاق من جانب البراند", "success");
    },
    [showToast],
  );

  const cancelSingleModelAgreement = useCallback(
    (agreementId: string) => {
      setAgreements((prev) =>
        prev.map((ag) => (ag.id === agreementId ? { ...ag, status: "CANCELLED" } : ag)),
      );
      showToast(
        "تم إلغاء اتفاق هذه الموديل فقط وتحرير وقتها دون المساس باتفاقات الموديلز الأخريات في الجلسة",
        "warning",
      );
    },
    [showToast],
  );

  const markSessionCompleted = useCallback(
    (sessionId: string) => {
      setSessions((prev) =>
        prev.map((s) => (s.id === sessionId ? { ...s, executionStatus: "SESSION_COMPLETED" } : s)),
      );
      const sess = sessions.find((s) => s.id === sessionId);
      if (sess) {
        setAgreements((prev) =>
          prev.map((ag) =>
            sess.agreementIds.includes(ag.id) && ag.status === "CONFIRMED"
              ? { ...ag, fulfillmentStatus: "DELIVERY_PENDING" }
              : ag,
          ),
        );
      }
      showToast(
        "اكتمل يوم التصوير — تبقى حالة التسليم والمستحقات مستقلة حتى الوفاء بها",
        "success",
      );
    },
    [sessions, showToast],
  );

  const submitDeliverableLink = useCallback(
    (agreementId: string, externalUrl: string) => {
      setAgreements((prev) =>
        prev.map((ag) =>
          ag.id === agreementId
            ? {
                ...ag,
                deliverableExternalUrl: externalUrl,
                deliverableStatus: "LINK_SUBMITTED",
                fulfillmentStatus: "DELIVERY_PENDING",
              }
            : ag,
        ),
      );
      showToast("تم إرسال رابط المخرجات الخارجي للموديل لمراجعته وتأكيد الاستلام", "success");
    },
    [showToast],
  );

  const confirmDeliverableReceipt = useCallback(
    (agreementId: string) => {
      setAgreements((prev) =>
        prev.map((ag) => {
          if (ag.id !== agreementId) return ag;
          const paymentDone =
            ag.paymentStatus === "TFP_EXCHANGE" || ag.paymentStatus === "CONFIRMED_RECEIVED";
          return {
            ...ag,
            deliverableStatus: "RECEIVED",
            fulfillmentStatus: paymentDone ? "FULFILLED" : "DELIVERY_PENDING",
          };
        }),
      );
      showToast("تم تأكيد استلام مخرجات التصوير بنجاح!", "success");
    },
    [showToast],
  );

  const requestDeliverableRevision = useCallback(
    (agreementId: string, note: string) => {
      setAgreements((prev) =>
        prev.map((ag) =>
          ag.id === agreementId
            ? {
                ...ag,
                deliverableStatus: "REVISION_REQUESTED",
                revisionNote: note,
              }
            : ag,
        ),
      );
      showToast("تم إرسال طلب تعديل المخرجات إلى البراند", "warning");
    },
    [showToast],
  );

  const markCollabPaymentSent = useCallback(
    (agreementId: string) => {
      setAgreements((prev) =>
        prev.map((ag) => (ag.id === agreementId ? { ...ag, paymentStatus: "MARKED_SENT" } : ag)),
      );
      showToast("تم تسجيل «أرسلت المستحقات» — بانتظار تأكيد الاستلام من الموديل", "warning");
    },
    [showToast],
  );

  const confirmCollabPaymentReceived = useCallback(
    (agreementId: string) => {
      setAgreements((prev) =>
        prev.map((ag) => {
          if (ag.id !== agreementId) return ag;
          const delivDone = ag.deliverableStatus === "RECEIVED";
          return {
            ...ag,
            paymentStatus: "CONFIRMED_RECEIVED",
            fulfillmentStatus: delivDone ? "FULFILLED" : ag.fulfillmentStatus,
          };
        }),
      );
      showToast("تم تأكيد استلام المقابل المالي! التعاون مكتمل ومؤهل للتقييم المتبادل", "success");
    },
    [showToast],
  );

  const toggleWhatsAppConsent = useCallback(
    (agreementId: string, party: "brand" | "model") => {
      setAgreements((prev) =>
        prev.map((ag) =>
          ag.id === agreementId
            ? {
                ...ag,
                brandContactConsent:
                  party === "brand" ? !ag.brandContactConsent : ag.brandContactConsent,
                modelContactConsent:
                  party === "model" ? !ag.modelContactConsent : ag.modelContactConsent,
              }
            : ag,
        ),
      );
      showToast("تم تحديث موافقة مشاركة رقم الهاتف للتنسيق عبر واتساب", "plum");
    },
    [showToast],
  );

  const submitCollaborationReview = useCallback(
    (agreementId: string, fromRole: "brand" | "model", rating: number, note: string) => {
      const ag = agreements.find((a) => a.id === agreementId);
      if (!ag) return;
      const otherAlreadySubmitted =
        fromRole === "brand" ? ag.modelSubmittedReview : ag.brandSubmittedReview;

      const newRev: CollaborationReview = {
        id: `crev-${Date.now()}`,
        sessionId: ag.sessionId,
        agreementId: ag.id,
        fromRole,
        fromName: fromRole === "brand" ? ag.brandName : ag.modelName,
        toId: fromRole === "brand" ? ag.modelId : ag.brandId,
        toName: fromRole === "brand" ? ag.modelName : ag.brandName,
        rating,
        professionalismNote: note,
        dateLabel: "الآن",
        visible: otherAlreadySubmitted,
      };

      setCollabReviews((prev) => {
        const updated = prev.map((r) =>
          r.agreementId === agreementId ? { ...r, visible: true } : r,
        );
        return [{ ...newRev, visible: otherAlreadySubmitted }, ...updated];
      });

      setAgreements((prev) =>
        prev.map((item) =>
          item.id === agreementId
            ? {
                ...item,
                brandSubmittedReview: fromRole === "brand" ? true : item.brandSubmittedReview,
                modelSubmittedReview: fromRole === "model" ? true : item.modelSubmittedReview,
              }
            : item,
        ),
      );

      showToast(
        otherAlreadySubmitted
          ? "اكتمل التقييم المتبادل من الطرفين وأصبح منشوراً الآن!"
          : "تم حفظ تقييمك المهني — يظهر للطرفين فور تقديم الطرف الآخر تقييمه أو انتهاء المهلة",
        "success",
      );
    },
    [agreements, showToast],
  );

  const blockEntity = useCallback(
    (id: string, label: string) => {
      setBlockedIds((prev) => (prev.includes(id) ? prev : [...prev, id]));
      showToast(`تم حظر «${label}» وإيقاف إمكانية التواصل وتسجيل الإجراء للأمان`, "danger");
    },
    [showToast],
  );

  const markAllNotificationsRead = useCallback(() => {
    setNotifications((prev) => prev.map((n) => ({ ...n, read: true })));
  }, []);

  const clearGuidedFlow = useCallback(() => {
    setActiveGuidedFlow(null);
  }, []);

  const clearAndroidFlow = useCallback(() => {
    setActiveAndroidFlow(null);
  }, []);

  const clearAdminFlow = useCallback(() => {
    setActiveAdminFlow(null);
  }, []);

  // ——— ADMIN CONSOLE HELPERS & AUDITABLE COMMANDS ———
  const getActiveAdminActor = useCallback(() => {
    const staff = adminStaff.find((s) => s.role === adminRole) || adminStaff[0];
    return staff;
  }, [adminRole, adminStaff]);

  const appendAuditEvent = useCallback(
    (params: {
      actionCode: string;
      actionLabelAr: string;
      targetLabel: string;
      reason: string;
      approvalRef?: string;
      beforeState: string;
      afterState: string;
    }) => {
      const actor = getActiveAdminActor();
      const evt: AdminAuditEvent = {
        id: `aud-${Date.now().toString().slice(-4)}`,
        requestId: `req_${Math.random().toString(16).slice(2, 10)}`,
        timestampLabel: "الآن • ١٨ نوفمبر ٢٠٢٦",
        actorName: actor.name,
        actorRole: adminRole,
        actionCode: params.actionCode,
        actionLabelAr: params.actionLabelAr,
        targetLabel: params.targetLabel,
        reason: params.reason,
        approvalRef: params.approvalRef,
        beforeState: params.beforeState,
        afterState: params.afterState,
      };
      setAdminAuditEvents((prev) => [evt, ...prev]);
    },
    [adminRole, getActiveAdminActor],
  );

  const getActiveBrandGrant = useCallback(
    (brandId: string) => {
      return promotionalGrants.find(
        (g) =>
          g.targetType === "BRAND" &&
          g.targetId === brandId &&
          (g.status === "ACTIVE" || g.status === "EXPIRING_SOON"),
      );
    },
    [promotionalGrants],
  );

  const issuePromotionalGrant = useCallback(
    (params: {
      targetType: "BRAND" | "MODEL" | "CLIENT";
      targetId: string;
      targetName: string;
      targetRoleLabel: string;
      benefitTitle: string;
      isProfessionalPro: boolean;
      durationDays: 30 | 60 | 90;
      campaignId?: string;
      campaignName?: string;
      reason: string;
    }): boolean => {
      const meta = ADMIN_ROLE_META[adminRole];
      if (!meta.canIssueSingleGrant) {
        setAdminPermissionDeniedBanner(
          `FORBIDDEN_ADMIN_SCOPE: دور «${meta.labelAr}» لا يملك صلاحية إصدار منح ترويجية.`,
        );
        return false;
      }
      if (params.targetType !== "BRAND" && params.isProfessionalPro) {
        setAdminPermissionDeniedBanner(
          "INVALID_ROLE_BENEFIT: لا يجوز منح باقة Professional Pro لعميلة أو موديل؛ اختر منفعة مناسبة للدور.",
        );
        return false;
      }
      const overlapping = promotionalGrants.find(
        (g) =>
          g.targetId === params.targetId && (g.status === "ACTIVE" || g.status === "EXPIRING_SOON"),
      );
      if (overlapping && adminRole !== "OWNER_SUPERADMIN") {
        setAdminPermissionDeniedBanner(
          "GRANT_OVERLAP: توجد منحة نشطة بالفعل لهذا الحساب؛ منع تكديس المنح دون اعتماد المالك (Super Admin).",
        );
        return false;
      }

      const actor = getActiveAdminActor();
      const newGrant: PromotionalGrantRecord = {
        id: `grant-${Date.now()}`,
        code: `GRT-${Math.floor(200 + Math.random() * 799)}`,
        targetType: params.targetType,
        targetId: params.targetId,
        targetName: params.targetName,
        targetRoleLabel: params.targetRoleLabel,
        benefitTitle: params.benefitTitle,
        isProfessionalPro: params.targetType === "BRAND" ? params.isProfessionalPro : false,
        includedTools:
          params.targetType === "BRAND"
            ? [
                "التقويم الموحّد وتذكيرات المواعيد",
                "ربط أعمال المعرض بالخدمات النشطة",
                "تحليلات حفظ الإطلالات وتحويل الحجز",
                "إدارة العميلات العائدات والتعاونات",
              ]
            : ["منفعة مخصصة للدور دون المساس بمجانية الاستخدام الأساسي أو بوابات السلامة"],
        sourceType: params.campaignId ? "CAMPAIGN" : "MANUAL_ADMIN",
        campaignId: params.campaignId,
        campaignName: params.campaignName,
        startDateLabel: "١٨ نوفمبر ٢٠٢٦",
        endDateLabel:
          params.durationDays === 90
            ? "١٦ فبراير ٢٠٢٧"
            : params.durationDays === 60
              ? "١٧ يناير ٢٠٢٧"
              : "١٨ ديسمبر ٢٠٢٦",
        durationDays: params.durationDays,
        daysRemaining: params.durationDays,
        status: "ACTIVE",
        issuedBy: `${actor.name} (${meta.labelAr})`,
        approvedBy: "كريم عبد اللطيف (Owner / Super Admin)",
        reason: params.reason,
        history: [
          {
            dateLabel: "الآن • ١٨ نوفمبر ٢٠٢٦",
            actor: `${actor.name}`,
            action: `إصدار منحة ترويجية مجانية (${params.durationDays} يوماً)`,
            note: "لا تُسجل كإيراد مدفوع (MRR = 0) وتنتهي تلقائياً بدون سحب مالي.",
          },
        ],
      };

      setPromotionalGrants((prev) => [
        newGrant,
        ...prev.map((g) =>
          g.targetId === params.targetId && (g.status === "ACTIVE" || g.status === "EXPIRING_SOON")
            ? { ...g, status: "EXPIRED" as const, daysRemaining: 0 }
            : g,
        ),
      ]);

      appendAuditEvent({
        actionCode: "admin.grantPromo",
        actionLabelAr: `منح منفعة ترويجية مجانية (${params.durationDays} يوماً)`,
        targetLabel: `${params.targetName} (${params.targetId})`,
        reason: params.reason,
        approvalRef: "APR-PROMO-VERIFIED",
        beforeState: overlapping ? `active_grant: ${overlapping.code}` : "entitlement: FREE_BASE",
        afterState: `promotional_grant: ${newGrant.code} (${params.durationDays}d, 0 EGP)`,
      });
      return true;
    },
    [adminRole, appendAuditEvent, getActiveAdminActor, promotionalGrants],
  );

  const extendPromotionalGrant = useCallback(
    (grantId: string, extraDays: number, reason: string): boolean => {
      const meta = ADMIN_ROLE_META[adminRole];
      if (!meta.canApproveBulkOrExtend) {
        setAdminPermissionDeniedBanner(
          `APPROVAL_REQUIRED: تمديد المنح الترويجية يتطلب اعتماد المالك (Super Admin) لمنع التمديد الذاتي غير المراقب.`,
        );
        return false;
      }
      const target = promotionalGrants.find((g) => g.id === grantId);
      if (!target) return false;
      const actor = getActiveAdminActor();

      setPromotionalGrants((prev) =>
        prev.map((g) =>
          g.id === grantId
            ? {
                ...g,
                status: "ACTIVE",
                daysRemaining: g.daysRemaining + extraDays,
                durationDays: g.durationDays + extraDays,
                endDateLabel: `ممدد (+${extraDays} يوماً باعتماد إداري)`,
                history: [
                  {
                    dateLabel: "الآن • ١٨ نوفمبر ٢٠٢٦",
                    actor: actor.name,
                    action: `تمديد معتمد للمنحة بمقدار ${extraDays} يوماً`,
                    note: reason,
                  },
                  ...g.history,
                ],
              }
            : g,
        ),
      );
      appendAuditEvent({
        actionCode: "admin.extendPromo",
        actionLabelAr: `تمديد منحة ترويجية (+${extraDays} يوماً)`,
        targetLabel: `${target.targetName} (${target.code})`,
        reason,
        approvalRef: "APR-OWNER-2FA",
        beforeState: `days_remaining: ${target.daysRemaining}`,
        afterState: `days_remaining: ${target.daysRemaining + extraDays}`,
      });
      return true;
    },
    [adminRole, appendAuditEvent, getActiveAdminActor, promotionalGrants],
  );

  const revokePromotionalGrant = useCallback(
    (grantId: string, reason: string): boolean => {
      const meta = ADMIN_ROLE_META[adminRole];
      if (!meta.canIssueSingleGrant && !meta.canApproveBulkOrExtend) {
        setAdminPermissionDeniedBanner(
          `FORBIDDEN_ADMIN_SCOPE: دور «${meta.labelAr}» غير مخول بسحب المنح الترويجية.`,
        );
        return false;
      }
      const target = promotionalGrants.find((g) => g.id === grantId);
      if (!target) return false;
      const actor = getActiveAdminActor();

      setPromotionalGrants((prev) =>
        prev.map((g) =>
          g.id === grantId
            ? {
                ...g,
                status: "REVOKED",
                daysRemaining: 0,
                history: [
                  {
                    dateLabel: "الآن • ١٨ نوفمبر ٢٠٢٦",
                    actor: actor.name,
                    action: "سحب المنحة الترويجية بسبب موثق",
                    note: `${reason} — بقيت كافة الحجوزات والاتفاقات التاريخية سليمة.`,
                  },
                  ...g.history,
                ],
              }
            : g,
        ),
      );
      appendAuditEvent({
        actionCode: "admin.revokePromo",
        actionLabelAr: "سحب منحة ترويجية مع حفظ البيانات الأساسية",
        targetLabel: `${target.targetName} (${target.code})`,
        reason,
        beforeState: `status: ${target.status}`,
        afterState: "status: REVOKED (baseline FREE_BASE, records intact)",
      });
      return true;
    },
    [adminRole, appendAuditEvent, getActiveAdminActor, promotionalGrants],
  );

  const simulateGrantExpiration = useCallback(
    (grantId: string) => {
      const target = promotionalGrants.find((g) => g.id === grantId);
      if (!target) return;
      setPromotionalGrants((prev) =>
        prev.map((g) =>
          g.id === grantId
            ? {
                ...g,
                status: "EXPIRED",
                daysRemaining: 0,
                history: [
                  {
                    dateLabel: "الآن (محاكاة انتهاء المدة)",
                    actor: "Server UTC Entitlement Resolver",
                    action: "انتهاء تلقائي للمنحة بدون خصم مالي وعودة للباقة الأساسية",
                    note: "صفر رسوم محصلة؛ الحجوزات وسجل CRM واتفاقات الموديلز متاحة بالكامل.",
                  },
                  ...g.history,
                ],
              }
            : g,
        ),
      );
      appendAuditEvent({
        actionCode: "system.promoGrantExpired",
        actionLabelAr: "انتهاء مدة المنحة الترويجية وعودة الحساب للمستوى الأساسي",
        targetLabel: `${target.targetName} (${target.code})`,
        reason: "بلوغ تاريخ انتهاء المنحة (expires_at) — لا تحويل تلقائي لاشتراك مدفوع.",
        beforeState: `status: ${target.status}`,
        afterState: "status: EXPIRED • charge: 0 EGP • data_access: PRESERVED",
      });
      showToast(
        `انتهت منحة ${target.targetName} وعاد الحساب للباقة المجانية دون أي خصم مالي ومع حفظ كافة السجلات`,
        "warning",
      );
    },
    [appendAuditEvent, promotionalGrants, showToast],
  );

  const restoreDemoActiveGrant = useCallback(
    (grantId: string) => {
      setPromotionalGrants((prev) =>
        prev.map((g) =>
          g.id === grantId
            ? {
                ...g,
                status: "ACTIVE",
                daysRemaining: 78,
              }
            : g,
        ),
      );
      showToast("تمت استعادة حالة المنحة الترويجية النشطة (٧٨ يوماً متبقية) للمعاينة", "success");
    },
    [showToast],
  );

  const createGrowthCampaign = useCallback(
    (params: {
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
      publishImmediately: boolean;
    }): GrowthCampaignRecord | null => {
      const meta = ADMIN_ROLE_META[adminRole];
      if (!meta.canManageCampaigns) {
        setAdminPermissionDeniedBanner(
          `FORBIDDEN_ADMIN_SCOPE: دور «${meta.labelAr}» غير مخول بإنشاء حملات النمو.`,
        );
        return null;
      }
      const needsOwnerApproval =
        params.publishImmediately &&
        (params.maxRecipients > 50 || params.budgetCapEgp > 25000) &&
        adminRole !== "OWNER_SUPERADMIN";

      const finalStatus = needsOwnerApproval
        ? "PENDING_APPROVAL"
        : params.publishImmediately
          ? "ACTIVE"
          : "DRAFT";

      const created: GrowthCampaignRecord = {
        id: `cmp-${Date.now()}`,
        code: `CMP-2026-${Math.floor(100 + Math.random() * 899)}`,
        name: params.name,
        objective: params.objective,
        description: params.description,
        targetAudience: params.targetAudience,
        areaScope: params.areaScope,
        eligibilityRules: params.eligibilityRules,
        benefitLabel: params.benefitLabel,
        durationDays: params.durationDays,
        maxRecipients: params.maxRecipients,
        budgetCapEgp: params.budgetCapEgp,
        spentEstimateEgp: 0,
        startDateLabel: "١٨ نوفمبر ٢٠٢٦",
        endDateLabel: "١٨ فبراير ٢٠٢٧",
        status: finalStatus,
        invitationsCount: 0,
        claimedCount: 0,
        activatedCount: 0,
        meaningfulWeek4Count: 0,
        benefitActiveCount: 0,
        approvedBy: finalStatus === "ACTIVE" ? "كريم عبد اللطيف (Owner / Super Admin)" : undefined,
      };
      setGrowthCampaigns((prev) => [created, ...prev]);
      appendAuditEvent({
        actionCode: "admin.createCampaign",
        actionLabelAr:
          finalStatus === "ACTIVE"
            ? "إنشاء واعتماد ونشر حملة نمو"
            : "إنشاء حملة نمو بانتظار الاعتماد الثانوي",
        targetLabel: `${created.name} (${created.code})`,
        reason: params.objective,
        beforeState: "campaign: NONE",
        afterState: `status: ${finalStatus} • cap: ${params.maxRecipients} • duration: ${params.durationDays}d`,
      });
      return created;
    },
    [adminRole, appendAuditEvent],
  );

  const generateCampaignInvite = useCallback(
    (params: {
      campaignId: string;
      targetRole: "makeup_artist" | "beauty_center" | "model";
      area: string;
      recipientHint: string;
    }): CampaignInviteRecord | null => {
      const meta = ADMIN_ROLE_META[adminRole];
      if (!meta.canManageCampaigns) {
        setAdminPermissionDeniedBanner(
          `FORBIDDEN_ADMIN_SCOPE: دور «${meta.labelAr}» غير مخول بإصدار روابط الدعوات.`,
        );
        return null;
      }
      const cmp = growthCampaigns.find((c) => c.id === params.campaignId);
      if (!cmp) return null;
      if (cmp.invitationsCount >= cmp.maxRecipients) {
        setAdminPermissionDeniedBanner(
          "BUDGET_EXCEEDED: تم بلوغ الحد الأقصى لمقاعد الحملة المعتمدة.",
        );
        return null;
      }
      const token = `FOUNDER-${Math.random().toString(36).slice(2, 6).toUpperCase()}-90D`;
      const inv: CampaignInviteRecord = {
        id: `inv-${Date.now()}`,
        campaignId: cmp.id,
        campaignName: cmp.name,
        inviteCode: token,
        inviteUrl: `https://beautystudio.eg/i/${token}`,
        targetRole: params.targetRole,
        area: params.area,
        recipientHint: params.recipientHint,
        status: "ISSUED",
        issuedAtLabel: "الآن • ١٨ نوفمبر ٢٠٢٦",
        expiresAtLabel: "١٨ ديسمبر ٢٠٢٦",
        attributionChannel: "رابط دعوة مشفر لمرة واحدة (Non-guessable token)",
      };
      setCampaignInvites((prev) => [inv, ...prev]);
      setGrowthCampaigns((prev) =>
        prev.map((c) => (c.id === cmp.id ? { ...c, invitationsCount: c.invitationsCount + 1 } : c)),
      );
      appendAuditEvent({
        actionCode: "admin.issueInvite",
        actionLabelAr: "توليد كود ورابط دعوة فريد لمرة واحدة",
        targetLabel: `${token} (${cmp.name})`,
        reason: `دعوة موجهة لمنطقة ${params.area}`,
        beforeState: `invites: ${cmp.invitationsCount}`,
        afterState: `invites: ${cmp.invitationsCount + 1} • code: ${token}`,
      });
      return inv;
    },
    [adminRole, appendAuditEvent, growthCampaigns],
  );

  const simulateInviteRegistrationAndGrant = useCallback(
    (inviteId: string) => {
      const inv = campaignInvites.find((i) => i.id === inviteId);
      if (!inv) return;
      const cmp = growthCampaigns.find((c) => c.id === inv.campaignId) || growthCampaigns[0];
      const targetBrand = inv.claimedEntityId
        ? brands.find((b) => b.id === inv.claimedEntityId) || brands[2]
        : brands[2];

      setCampaignInvites((prev) =>
        prev.map((i) =>
          i.id === inviteId
            ? {
                ...i,
                status: "ELIGIBLE_GRANTED",
                claimedEntityId: targetBrand.id,
                claimedEntityName: targetBrand.name,
              }
            : i,
        ),
      );
      setGrowthCampaigns((prev) =>
        prev.map((c) =>
          c.id === cmp.id
            ? {
                ...c,
                claimedCount: c.claimedCount + 1,
                activatedCount: c.activatedCount + 1,
                benefitActiveCount: c.benefitActiveCount + 1,
              }
            : c,
        ),
      );
      issuePromotionalGrant({
        targetType: "BRAND",
        targetId: targetBrand.id,
        targetName: targetBrand.name,
        targetRoleLabel: "خبيرة مكياج (Makeup Artist)",
        benefitTitle: `مزايا Makeup Artist Pro — منحة ${cmp.name} (${cmp.durationDays} يوماً مجاناً)`,
        isProfessionalPro: true,
        durationDays: cmp.durationDays,
        campaignId: cmp.id,
        campaignName: cmp.name,
        reason: `استرداد كود الدعوة ${inv.inviteCode} واستيفاء شروط توثيق الهاتف والخدمات النشطة.`,
      });
    },
    [brands, campaignInvites, growthCampaigns, issuePromotionalGrant],
  );

  const revokeCampaignInvite = useCallback(
    (inviteId: string) => {
      const inv = campaignInvites.find((i) => i.id === inviteId);
      if (!inv) return;
      setCampaignInvites((prev) =>
        prev.map((i) => (i.id === inviteId ? { ...i, status: "REVOKED" } : i)),
      );
      appendAuditEvent({
        actionCode: "admin.revokeInvite",
        actionLabelAr: "إلغاء صلاحية رابط دعوة غير مستخدم",
        targetLabel: inv.inviteCode,
        reason: "إيقاف الرابط من لوحة الحملات",
        beforeState: `status: ${inv.status}`,
        afterState: "status: REVOKED",
      });
    },
    [appendAuditEvent, campaignInvites],
  );

  const saveAndPublishCmsItem = useCallback(
    (
      item: Omit<CmsContentItem, "id" | "updatedAtLabel" | "authorName"> & { id?: string },
    ): boolean => {
      const meta = ADMIN_ROLE_META[adminRole];
      if (!meta.canPublishCms) {
        setAdminPermissionDeniedBanner(
          `FORBIDDEN_ADMIN_SCOPE: دور «${meta.labelAr}» لا يملك صلاحية نشر محتوى الصفحة الرئيسية (CMS).`,
        );
        return false;
      }
      if (item.status === "PUBLISHED" && !item.rightsVerified) {
        setAdminPermissionDeniedBanner(
          "RIGHTS_NOT_VERIFIED: لا يمكن نشر صورة في الصفحة الرئيسية دون إقرار سريان ترخيص العرض والترويج.",
        );
        return false;
      }
      const actor = getActiveAdminActor();
      const finalId = item.id || `cms-${Date.now()}`;
      const saved: CmsContentItem = {
        ...item,
        id: finalId,
        updatedAtLabel: "الآن • ١٨ نوفمبر ٢٠٢٦",
        authorName: `${actor.name} (${meta.labelAr})`,
        approvedBy: item.status === "PUBLISHED" ? actor.name : item.approvedBy,
      };

      setCmsItems((prev) => {
        const exists = prev.some((x) => x.id === finalId);
        return exists ? prev.map((x) => (x.id === finalId ? saved : x)) : [saved, ...prev];
      });

      if (
        saved.status === "PUBLISHED" &&
        (saved.placement === "EDITORIAL_COLLECTION" || saved.placement === "CAMPAIGN_BANNER")
      ) {
        setCollections((prev) => {
          const colId = `col-cms-${saved.id}`;
          const newCol: EditorialCollection = {
            id: colId,
            title: saved.title,
            subtitle: saved.subtitle,
            badge: saved.badge,
            coverUrl: saved.imageUrl,
            category: saved.linkedCategory || "سواريه وخطوبة",
            portfolioIds: ["pf-3", "pf-4", "pf-10-dahlia", "pf-1"],
          };
          const exists = prev.some((c) => c.id === colId);
          return exists ? prev.map((c) => (c.id === colId ? newCol : c)) : [newCol, ...prev];
        });
      }

      appendAuditEvent({
        actionCode: "admin.publishEditorial",
        actionLabelAr:
          saved.status === "PUBLISHED"
            ? "نشر عنصر تحريري في واجهة أندرويد بعد التحقق من الحقوق"
            : `حفظ عنصر CMS بحالة ${saved.status}`,
        targetLabel: `${saved.title} (${saved.placement})`,
        reason: saved.rightsLicenseNote,
        beforeState: item.id ? "status: DRAFT" : "item: NEW",
        afterState: `status: ${saved.status} • ownership_transferred: FALSE`,
      });
      return true;
    },
    [adminRole, appendAuditEvent, getActiveAdminActor],
  );

  const resolveModerationCase = useCallback(
    (
      caseId: string,
      decision: "APPROVED" | "CHANGES_REQUESTED" | "RESTRICTED" | "REJECTED",
      note: string,
    ): boolean => {
      const meta = ADMIN_ROLE_META[adminRole];
      if (!meta.canModerateSafety) {
        setAdminPermissionDeniedBanner(
          `FORBIDDEN_ADMIN_SCOPE: دور «${meta.labelAr}» ممنوع من الفصل في قضايا السلامة أو اعتماد أول Casting أو الاطلاع على أدلة التحقق.`,
        );
        return false;
      }
      const targetCase = moderationCases.find((c) => c.id === caseId);
      if (!targetCase) return false;

      if (targetCase.requiresSecondApproval && adminRole !== "OWNER_SUPERADMIN") {
        setAdminPermissionDeniedBanner(
          "APPROVAL_REQUIRED: هذه العملية الحساسة (استرداد ملكية براند) تتطلب موافقة الطرف الثاني (Owner / Super Admin).",
        );
        return false;
      }

      const actor = getActiveAdminActor();
      setModerationCases((prev) =>
        prev.map((c) =>
          c.id === caseId
            ? {
                ...c,
                status: decision,
                internalNotes: note ? [note, ...c.internalNotes] : c.internalNotes,
                timeline: [
                  {
                    timeLabel: "الآن • ١٨ نوفمبر ٢٠٢٦",
                    actor: `${actor.name} (${meta.labelAr})`,
                    event: `قرار المراجعة: ${decision} — ${note || "تم التوثيق وإرسال الإشعار"}`,
                  },
                  ...c.timeline,
                ],
              }
            : c,
        ),
      );

      if (targetCase.id === "mod-first-casting-velvet" && decision === "APPROVED") {
        setBrands((prev) =>
          prev.map((b) =>
            b.id === "brand-velvet" ? { ...b, professionalAccessEnabled: true } : b,
          ),
        );
        setCastings((prev) => {
          if (prev.some((c) => c.id === "cast-velvet-approved")) return prev;
          const approvedCasting: CastingCall = {
            id: "cast-velvet-approved",
            brandId: "brand-velvet",
            brandName: "دار فيلفت للتجميل",
            brandAvatar: PHOTOS.softRedLip,
            branchId: "br-velvet-maadi",
            title: "تصوير كتالوج سهرات دار فيلفت — المعادي (أول Casting معتمد)",
            creativeBrief:
              "جلسة تصوير احترافية داخل فرع سرايات المعادي لإبراز مكياج السهرات الحريري وتصفيف الشعر.",
            category: "سواريه وخطوبة",
            city: "القاهرة",
            district: "المعادي",
            venueName: "فرع سرايات المعادي — جناح التصوير المعتمد",
            venueType: "مقر صالون / بيوتي سنتر",
            dateLabel: "الأربعاء ٢٥ نوفمبر ٢٠٢٦",
            timeWindow: "٠١:٠٠ م – ٠٥:٠٠ م",
            durationHours: 4,
            modelSlots: 2,
            confirmedCount: 0,
            compensationType: "Paid",
            cashAmountEgp: 2500,
            tfpDeliverablesSummary: "٨ صور معدلة عالية الدقة لكل موديل خلال ٧ أيام",
            deliveryDeadlineDays: 7,
            requirements: [
              "العمر ١٨+ واستيفاء الأهلية التعاقدية المستقلة للموديل",
              "موافقة مستقلة على مصفوفة حقوق الصور قبل التأكيد",
            ],
            status: "OPEN",
            coverUrl: PHOTOS.bridalSoftEyes,
            visibility: "public_pro",
          };
          return [approvedCasting, ...prev];
        });
      }

      if (
        targetCase.targetEntityType === "casting" &&
        (decision === "RESTRICTED" || decision === "REJECTED")
      ) {
        setCastings((prev) =>
          prev.map((c) =>
            c.id === targetCase.targetEntityId
              ? { ...c, moderationRestricted: true, status: "CLOSED" }
              : c,
          ),
        );
      }

      appendAuditEvent({
        actionCode: "admin.reviewSafety",
        actionLabelAr: `قرار إشراف وسلامة (${decision})`,
        targetLabel: `${targetCase.caseCode} • ${targetCase.subjectTitle}`,
        reason: note || "قرار مراجعة موثق وفق Playbook السلامة",
        beforeState: `status: ${targetCase.status}`,
        afterState: `status: ${decision}`,
      });
      return true;
    },
    [adminRole, appendAuditEvent, getActiveAdminActor, moderationCases],
  );

  const toggleAdminFeatureFlag = useCallback(
    (flagId: string): boolean => {
      const meta = ADMIN_ROLE_META[adminRole];
      if (!meta.canManageStaffAndFlags) {
        setAdminPermissionDeniedBanner(
          `FORBIDDEN_ADMIN_SCOPE: تعديل رايات الميزات محصور بالمالك (Super Admin).`,
        );
        return false;
      }
      const target = featureFlags.find((f) => f.id === flagId);
      if (!target) return false;
      if (target.isSafetyCriticalLocked) {
        setAdminPermissionDeniedBanner(
          "SAFETY_GATE_IMMUTABLE: لا يمكن تعطيل ضوابط السلامة الأساسية أو عزل RLS عبر Feature Flags.",
        );
        return false;
      }
      setFeatureFlags((prev) =>
        prev.map((f) =>
          f.id === flagId
            ? {
                ...f,
                enabled: !f.enabled,
                rolloutPct: !f.enabled ? 100 : 0,
                updatedAtLabel: "الآن • ١٨ نوفمبر ٢٠٢٦",
              }
            : f,
        ),
      );
      appendAuditEvent({
        actionCode: "admin.toggleFeatureFlag",
        actionLabelAr: `${!target.enabled ? "تفعيل" : "إيقاف"} راية ميزة تشغيلية`,
        targetLabel: target.key,
        reason: "تحديث إعدادات الإطلاق من لوحة المالك",
        beforeState: `enabled: ${target.enabled}`,
        afterState: `enabled: ${!target.enabled}`,
      });
      return true;
    },
    [adminRole, appendAuditEvent, featureFlags],
  );

  const scheduleNotificationJob = useCallback(
    (job: Omit<AdminNotificationJob, "id">): boolean => {
      const meta = ADMIN_ROLE_META[adminRole];
      if (!meta.canManageCampaigns && adminRole !== "OPS_MANAGER") {
        setAdminPermissionDeniedBanner(
          `FORBIDDEN_ADMIN_SCOPE: دور «${meta.labelAr}» غير مخول بجدولة رسائل الحملات.`,
        );
        return false;
      }
      const created: AdminNotificationJob = {
        ...job,
        id: `njob-${Date.now()}`,
      };
      setNotificationJobs((prev) => [created, ...prev]);
      appendAuditEvent({
        actionCode: "admin.scheduleMessage",
        actionLabelAr: "جدولة إشعار مضبوط بالموافقة وساعات الهدوء",
        targetLabel: created.title,
        reason: `الشريحة: ${created.targetSegment} (استبعاد المنسحبين: ${created.suppressedOptOutCount})`,
        beforeState: "job: DRAFT",
        afterState: `status: ${created.status} • quiet_hours: ${created.quietHoursEnforced}`,
      });
      return true;
    },
    [adminRole, appendAuditEvent],
  );

  const inviteAdminStaffMember = useCallback(
    (name: string, email: string, role: AdminStaffRole): boolean => {
      if (adminRole !== "OWNER_SUPERADMIN") {
        setAdminPermissionDeniedBanner(
          "FORBIDDEN_ADMIN_SCOPE: دعوة أعضاء فريق الإدارة محصورة بالمالك (Super Admin) مع فرض MFA.",
        );
        return false;
      }
      const created: AdminStaffMember = {
        id: `adm-${Date.now()}`,
        name,
        email,
        role,
        mfaEnforced: true,
        status: "ACTIVE",
        lastActiveLabel: "دعوة صادرة (تتطلب إعداد MFA)",
        scopeSummary: ADMIN_ROLE_META[role].summary,
      };
      setAdminStaff((prev) => [created, ...prev]);
      appendAuditEvent({
        actionCode: "admin.inviteStaff",
        actionLabelAr: "إضافة عضو فريق إدارة بصلاحيات محددة وMFA إلزامي",
        targetLabel: `${name} (${email})`,
        reason: `تعيين دور ${ADMIN_ROLE_META[role].labelAr}`,
        beforeState: "membership: NONE",
        afterState: `role: ${role} • mfa_required: TRUE`,
      });
      return true;
    },
    [adminRole, appendAuditEvent],
  );

  const updateAdminStaffRole = useCallback(
    (staffId: string, newRole: AdminStaffRole): boolean => {
      if (adminRole !== "OWNER_SUPERADMIN") {
        setAdminPermissionDeniedBanner(
          "FORBIDDEN_ADMIN_SCOPE: تعديل أدوار الموظفين محصور بالمالك (Super Admin).",
        );
        return false;
      }
      const target = adminStaff.find((s) => s.id === staffId);
      if (!target) return false;
      setAdminStaff((prev) =>
        prev.map((s) =>
          s.id === staffId
            ? { ...s, role: newRole, scopeSummary: ADMIN_ROLE_META[newRole].summary }
            : s,
        ),
      );
      appendAuditEvent({
        actionCode: "admin.updateStaffRole",
        actionLabelAr: "تحديث صلاحية موظف إدارة",
        targetLabel: target.name,
        reason: "تحديث مصفوفة الصلاحيات",
        beforeState: `role: ${target.role}`,
        afterState: `role: ${newRole}`,
      });
      return true;
    },
    [adminRole, adminStaff, appendAuditEvent],
  );

  // ——— V1.3 10 REQUIRED ANDROID FLOWS LAUNCHER ———
  const launchAndroidRequiredFlow = useCallback(
    (flowId: AndroidRequiredFlowId) => {
      setWorkspaceMode("android");
      setActiveAndroidFlow(flowId);
      setActiveGuidedFlow(null);
      setUiMode("normal");
      setSimulateUntrustedBusiness(false);
      setAccountStanding("GOOD_STANDING");

      if (flowId === "1") {
        setActiveRole("client");
        setOnboardingStage("app");
        setActiveTab("home");
        setScreenStack([{ name: "root" }, { name: "portfolio_detail", portfolioId: "pf-5" }]);
        showToast("مسار ١: افتحي الإطلالة واضغطي «احجزي موعدك» لإتمام حجز الخدمة المرتبطة", "plum");
      } else if (flowId === "2") {
        setActiveRole("client");
        setOnboardingStage("app");
        setActiveTab("bookings");
        setScreenStack([{ name: "root" }, { name: "booking_detail", bookingId: "bk-103" }]);
        showToast(
          "مسار ٢: اضغطي «احجزي مرة تانية» لإعادة فحص السعر والتوافر الحالي دون نسخ العربون السابق",
          "plum",
        );
      } else if (flowId === "3") {
        setActiveRole("makeup_artist");
        setOnboardingStage("app");
        setActiveTab("pro_home");
        setScreenStack([{ name: "root" }]);
        showToast(
          "مسار ٣: اضغطي «إضافة حجز خارجي» لتسجيل حجز واتساب في التقويم بـ ٠٪ عمولة",
          "plum",
        );
      } else if (flowId === "4") {
        setCenterStaffPersona("owner");
        setActiveRole("beauty_center");
        setOnboardingStage("app");
        setActiveTab("pro_home");
        setScreenStack([{ name: "root" }]);
        showToast(
          "مسار ٤: بدّلي بين فروع التجمع وزايد والكوربة واختبري صلاحية المالكة مقابل مديرة الفرع",
          "plum",
        );
      } else if (flowId === "5") {
        setActiveModelId("model-mariam");
        setActiveRole("model");
        setOnboardingStage("app");
        setActiveTab("model_castings");
        setScreenStack([{ name: "root" }]);
        showToast("مسار ٥: احفظي الفرصة أو قدّمي مجاناً ثم أكدي الاتفاق الأول بعد فحص الصورة", "plum");
      } else if (flowId === "6") {
        setActiveRole("makeup_artist");
        setOnboardingStage("app");
        setActiveTab("pro_collabs");
        setScreenStack([
          { name: "root" },
          { name: "collab_session_detail", sessionId: "sess-bridal-2026" },
        ]);
        showToast("مسار ٦: جلسة مشتركة تضم ٣ موديلز باتفاقات وحقوق مستقلة لكل موديل", "plum");
      } else if (flowId === "7") {
        setActiveRole("makeup_artist");
        setOnboardingStage("app");
        setActiveTab("pro_collabs");
        setScreenStack([
          { name: "root" },
          { name: "collab_repeat_invite", preselectedModelId: "model-malak" },
        ]);
        showToast(
          "مسار ٧: ادعي موديل سبق التعاون معها لجلسة جديدة باتفاق وموافقة حقوق صور جديدة ومستقلة",
          "plum",
        );
      } else if (flowId === "8") {
        setPromotionalGrants((prev) =>
          prev.map((g) =>
            g.id === "grant-noor-90d" ? { ...g, status: "ACTIVE", daysRemaining: 78 } : g,
          ),
        );
        setActiveRole("makeup_artist");
        setOnboardingStage("app");
        setActiveTab("pro_home");
        setScreenStack([{ name: "root" }]);
        showToast(
          "مسار ٨: استعرضي بطاقة «أهلًا بيكي في برنامج المحترفين المؤسسين» ومزايا الـ ٩٠ يوماً المجانية",
          "success",
        );
      } else if (flowId === "9") {
        setPromotionalGrants((prev) =>
          prev.map((g) =>
            g.id === "grant-noor-90d" ? { ...g, status: "EXPIRED", daysRemaining: 0 } : g,
          ),
        );
        setActiveRole("makeup_artist");
        setOnboardingStage("app");
        setActiveTab("pro_home");
        setScreenStack([{ name: "root" }, { name: "pro_subscription", initialTab: "overview" }]);
        showToast(
          "مسار ٩: انتهت منحة الـ ٩٠ يوماً المجانية — لا خصم مالي تلقائي وجميع الحجوزات وCRM محفوظة",
          "warning",
        );
      } else if (flowId === "10") {
        setActiveRole("client");
        setOnboardingStage("app");
        setActiveTab("account");
        setScreenStack([{ name: "root" }, { name: "privacy_consents" }]);
        showToast(
          "مسار ١٠: تحكمي في التسويق وساعات الهدوء مع بقاء تنبيهات المواعيد والسلامة مفعّلة",
          "plum",
        );
      }
    },
    [showToast],
  );

  // ——— V1.3 12 REQUIRED ADMIN FLOWS LAUNCHER ———
  const launchAdminRequiredFlow = useCallback((flowId: AdminRequiredFlowId) => {
    setWorkspaceMode("admin");
    setActiveAdminFlow(flowId);
    setAdminPermissionDeniedBanner(null);

    if (flowId === "1") {
      setAdminRole("OWNER_SUPERADMIN");
      setAdminAuthStage("login");
      setAdminSection("overview");
    } else if (flowId === "2") {
      setAdminAuthStage("authenticated");
      setAdminRole("OWNER_SUPERADMIN");
      setAdminSection("users");
      setAdminSelectedUserTargetId("brand-noor");
    } else if (flowId === "3") {
      setAdminAuthStage("authenticated");
      setAdminRole("OWNER_SUPERADMIN");
      setAdminSection("campaigns");
      setAdminCampaignBuilderOpen(true);
    } else if (flowId === "4") {
      setAdminAuthStage("authenticated");
      setAdminRole("GROWTH_MARKETER");
      setAdminSection("campaigns");
      setAdminCampaignBuilderOpen(false);
    } else if (flowId === "5") {
      setAdminAuthStage("authenticated");
      setAdminRole("OWNER_SUPERADMIN");
      setAdminSection("promotional_pro");
    } else if (flowId === "6") {
      setAdminAuthStage("authenticated");
      setAdminRole("OWNER_SUPERADMIN");
      setAdminSection("promotional_pro");
    } else if (flowId === "7") {
      setAdminAuthStage("authenticated");
      setAdminRole("CONTENT_MANAGER");
      setAdminSection("cms");
    } else if (flowId === "8") {
      setAdminAuthStage("authenticated");
      setAdminRole("TRUST_SAFETY");
      setAdminSection("moderation");
    } else if (flowId === "9") {
      setAdminAuthStage("authenticated");
      setAdminRole("TRUST_SAFETY");
      setAdminSection("moderation");
    } else if (flowId === "10") {
      setAdminAuthStage("authenticated");
      setAdminRole("FINANCE_ANALYST");
      setAdminSection("analytics");
    } else if (flowId === "11") {
      setAdminAuthStage("authenticated");
      setAdminRole("GROWTH_MARKETER");
      setAdminSection("moderation");
      setAdminPermissionDeniedBanner(
        "FORBIDDEN_ADMIN_SCOPE: حاول مسؤول النمو (Growth Marketer) الوصول لإجراءات الفصل في بلاغات السلامة أو تعديل تقييم موثق — تم رفض العملية وتسجيل المحاولة.",
      );
    } else if (flowId === "12") {
      setAdminAuthStage("authenticated");
      setAdminRole("OWNER_SUPERADMIN");
      setAdminSection("promotional_pro");
    }
  }, []);

  // Mandatory Clickable Prototype Flows (A..I per Master Prompt Section 14)
  const launchGuidedFlow = useCallback(
    (flowId: GuidedFlowId) => {
      setActiveGuidedFlow(flowId);
      setUiMode("normal");
      setSimulateUntrustedBusiness(false);
      setAccountStanding("GOOD_STANDING");

      if (flowId === "A") {
        // Flow A — Client Booking: Portfolio Discovery -> Look Detail -> Service -> Branch/Location -> Availability -> Review -> OTP if needed -> Booking Status
        setPendingBookingDraft(null);
        setActiveRole("guest");
        setOnboardingStage("app");
        setActiveTab("home");
        setScreenStack([{ name: "root" }, { name: "portfolio_detail", portfolioId: "pf-5" }]);
        showToast(
          "مسار A: اكتشفي الإطلالة ← اضغطي «احجزي موعدك» لاختيار الفرع والموعد والتوثيق بـ OTP",
          "plum",
        );
      } else if (flowId === "B") {
        // Flow B — Makeup Artist Daily Operations: Dashboard -> Add WhatsApp Booking -> Calendar -> Edit/Reschedule -> Client Details
        setActiveRole("makeup_artist");
        setOnboardingStage("app");
        setActiveTab("pro_home");
        setScreenStack([{ name: "root" }]);
        showToast(
          "مسار B: اضغطي «إضافة حجز خارجي» لتسجيل حجز واتساب ثم تابعي التقويم وسجل العميلات",
          "plum",
        );
      } else if (flowId === "C") {
        // Flow C — Beauty Center Operations: Center Overview -> Branch Selection -> Resource Calendar -> Booking Management -> Staff Permissions
        setCenterStaffPersona("owner");
        setActiveRole("beauty_center");
        setOnboardingStage("app");
        setActiveTab("pro_home");
        setScreenStack([{ name: "root" }]);
        showToast(
          "مسار C: بدّلي بين فروع التجمع وزايد والكوربة واختبري صلاحيات المالك مقابل مديرة الفرع",
          "plum",
        );
      } else if (flowId === "D") {
        // Flow D — Model Casting: Discover Casting -> Details -> Apply -> Application Status -> Individual Offer -> Verification if required -> Confirm Agreement
        setActiveModelId("model-mariam");
        setModels((prev) =>
          prev.map((m) =>
            m.id === "model-mariam"
              ? {
                  ...m,
                  photoVerified: false,
                  contractEligibilityState: "ELIGIBLE_FOR_AGREEMENT",
                }
              : m,
          ),
        );
        setAgreements((prev) =>
          prev.map((ag) =>
            ag.id === "agr-3m-mariam"
              ? { ...ag, modelApproved: false, status: "AWAITING_APPROVALS" }
              : ag,
          ),
        );
        setActiveRole("model");
        setOnboardingStage("app");
        setActiveTab("model_castings");
        setScreenStack([{ name: "root" }]);
        showToast(
          "مسار D: قدّمي على الفرصة مجاناً ثم افتحي عرض الاتفاق في «طلباتي» لإتمام التحقق من الصورة عند أول تأكيد",
          "plum",
        );
      } else if (flowId === "E") {
        // Flow E — Three-Model Collaboration: Business Creates Casting -> Reviews Applicants -> Selects 3 Models -> Individual Agreements -> Confirmation -> Delivery -> Review
        setActiveRole("makeup_artist");
        setOnboardingStage("app");
        setActiveTab("pro_collabs");
        setScreenStack([
          { name: "root" },
          { name: "collab_session_detail", sessionId: "sess-bridal-2026" },
        ]);
        showToast(
          "مسار E: جلسة تصوير واحدة تضم ٣ موديلز بـ ٣ اتفاقات وأجور وحقوق وتسليم مستقل لكل موديل",
          "plum",
        );
      } else if (flowId === "F") {
        // Flow F — Content Rights: Open Collaboration -> View Rights Matrix -> Approve/Decline Selected Permissions -> View Final Agreement -> Request Revision
        setActiveModelId("model-malak");
        setActiveRole("model");
        setOnboardingStage("app");
        setActiveTab("model_schedule");
        setScreenStack([
          { name: "root" },
          { name: "collab_agreement_detail", agreementId: "agr-delivery-demo" },
        ]);
        showToast(
          "مسار F: راجعي مصفوفة حقوق استخدام الصور (الإعلانات مغلقة افتراضياً)، عدّلي الأذونات لإصدار نسخة جديدة أو اطلبي تعديل المخرجات",
          "plum",
        );
      } else if (flowId === "G") {
        // Flow G — Subscription: Business Dashboard -> Compare Plans -> Trial -> Plan Active -> Upgrade / Cancel / Expired State
        setActiveRole("makeup_artist");
        setOnboardingStage("app");
        setActiveTab("pro_home");
        setScreenStack([{ name: "root" }, { name: "pro_subscription", initialTab: "compare" }]);
        showToast(
          "مسار G: قارني الباقات بأسعار الفرضيات القابلة للتعديل، ابدئي التجربة أو اختبري انتهاءها مع بقاء السجلات متاحة",
          "plum",
        );
      } else if (flowId === "H") {
        // Flow H — Portfolio Conversion: Professional Uploads Permitted Work -> Links Relevant Service -> Portfolio Appears in Discovery -> Client Opens Look -> Booking Intent
        setActiveRole("makeup_artist");
        setOnboardingStage("app");
        setActiveTab("pro_portfolio");
        setScreenStack([{ name: "root" }]);
        showToast(
          "مسار H: ارفعي عملاً مصرحاً به واربطيه بخدمة، ثم اضغطي «معاينة في اكتشاف العميلة» لبدء الحجز منه مباشرة",
          "plum",
        );
      } else if (flowId === "I") {
        // Flow I — Safety: Report Inappropriate Casting -> Submit Report -> Moderation Status -> Restricted / Resolved State
        setActiveModelId("model-mariam");
        setActiveRole("model");
        setOnboardingStage("app");
        setActiveTab("model_castings");
        setScreenStack([
          { name: "root" },
          { name: "model_casting_detail", castingId: "cast-suspicious-demo" },
        ]);
        showToast(
          "مسار I: أبلغي عن فرصة الـ Casting المشبوهة من زر الإبلاغ ثم تابعي تقييدها وحلها في مركز البلاغات",
          "warning",
        );
      }
    },
    [showToast],
  );

  return (
    <PrototypeContext.Provider
      value={{
        workspaceMode,
        setWorkspaceMode,
        onboardingStage,
        setOnboardingStage,
        activeRole,
        authorizedRoles,
        pendingAuthTargetRole,
        setPendingAuthTargetRole,
        userPhone,
        setUserPhone,
        clientDisplayName,
        setClientDisplayName,
        activeArtistBrandId,
        activeCenterBrandId,
        selectedCenterBranchId,
        setSelectedCenterBranchId,
        centerStaffPersona,
        setCenterStaffPersona,
        activeModelId,
        setActiveModelId,
        simulateUntrustedBusiness,
        setSimulateUntrustedBusiness,
        activeTab,
        setActiveTab,
        screenStack,
        currentScreen,
        pushScreen,
        popScreen,
        resetToTab,
        switchRole,
        uiMode,
        setUiMode,
        roleSwitcherOpen,
        setRoleSwitcherOpen,
        designSystemOpen,
        setDesignSystemOpen,
        architectureInventoryOpen,
        setArchitectureInventoryOpen,
        liveSelfieModal,
        openLiveSelfie,
        closeLiveSelfie,
        completeLiveSelfieSuccess,
        trustExplainBadge,
        setTrustExplainBadge,
        reportSheetTarget,
        setReportSheetTarget,
        blockedIds,
        blockEntity,
        collections,
        brands,
        services,
        portfolio,
        bookings,
        blockedSlots,
        models,
        castings,
        applications,
        sessions,
        agreements,
        serviceReviews,
        collabReviews,
        crmClients,
        notifications,
        favoriteBrandIds,
        savedPortfolioIds,
        savedCastingIds,
        recentlyViewedLookIds,
        recentlyViewedBrandIds,
        engagementPrefs,
        repeatCollabInvites,
        promotionalGrants,
        pendingBookingDraft,
        setPendingBookingDraft,
        testPricing,
        updateTestPricing,
        subscriptions,
        feeLedger,
        safetyReports,
        accountStanding,
        setAccountStanding,
        appealSubmittedNote,
        submitAccountAppeal,
        toasts,
        showToast,
        getServicePriceForBranch,
        getServiceDurationForBranch,
        toggleFavoriteBrand,
        toggleSavePortfolioItem,
        toggleSaveCasting,
        recordRecentlyViewed,
        updateEngagementPrefs,
        startClientRebookFromBooking,
        createRepeatCollabInvite,
        respondToRepeatCollabInvite,
        requireAuthOrContinue,
        completeOtpAndContinue,
        createClientBooking,
        markDepositSentByClient,
        approveBookingByBusiness,
        declineBookingByBusiness,
        confirmDepositByBusiness,
        completeBookingByBusiness,
        rescheduleBooking,
        cancelBooking,
        addManualExternalBooking,
        addBlockedSlot,
        removeBlockedSlot,
        updateCrmClientDetails,
        submitVerifiedServiceReview,
        upsertService,
        addPortfolioItem,
        inviteTeamMember,
        toggleTeamPermission,
        updateBrandProfileInfo,
        setBrandSubscriptionState,
        toggleFeaturedPlacement,
        togglePromotedCasting,
        disputeFeeLedgerEntry,
        submitSafetyReport,
        updateSafetyReportStatus,
        setModelContractEligibility,
        createModelProfileQuick,
        updateOpenToCollaborate,
        applyToCasting,
        inviteModelToCollaborate,
        createCastingCall,
        seedDemoApplicationsForCasting,
        updateApplicationStatus,
        sendProposalAndCreateAgreement,
        updateAgreementPermissions,
        proposeAgreementCounterOffer,
        approveAgreementByModel,
        approveAgreementByBrand,
        cancelSingleModelAgreement,
        markSessionCompleted,
        submitDeliverableLink,
        confirmDeliverableReceipt,
        requestDeliverableRevision,
        markCollabPaymentSent,
        confirmCollabPaymentReceived,
        toggleWhatsAppConsent,
        submitCollaborationReview,
        markAllNotificationsRead,
        activeGuidedFlow,
        clearGuidedFlow,
        launchGuidedFlow,
        activeAndroidFlow,
        clearAndroidFlow,
        launchAndroidRequiredFlow,
        adminRole,
        setAdminRole,
        adminAuthStage,
        setAdminAuthStage,
        adminSection,
        setAdminSection,
        adminPermissionDeniedBanner,
        setAdminPermissionDeniedBanner,
        adminSelectedUserTargetId,
        setAdminSelectedUserTargetId,
        adminCampaignBuilderOpen,
        setAdminCampaignBuilderOpen,
        activeAdminFlow,
        clearAdminFlow,
        launchAdminRequiredFlow,
        growthCampaigns,
        campaignInvites,
        cmsItems,
        moderationCases,
        adminAuditEvents,
        featureFlags,
        notificationJobs,
        adminStaff,
        getActiveBrandGrant,
        issuePromotionalGrant,
        extendPromotionalGrant,
        revokePromotionalGrant,
        simulateGrantExpiration,
        restoreDemoActiveGrant,
        createGrowthCampaign,
        generateCampaignInvite,
        simulateInviteRegistrationAndGrant,
        revokeCampaignInvite,
        saveAndPublishCmsItem,
        resolveModerationCase,
        toggleAdminFeatureFlag,
        scheduleNotificationJob,
        inviteAdminStaffMember,
        updateAdminStaffRole,
      }}
    >
      {children}
    </PrototypeContext.Provider>
  );
};

export function usePrototype(): PrototypeContextValue {
  const ctx = useContext(PrototypeContext);
  if (!ctx) throw new Error("usePrototype must be used within PrototypeProvider");
  return ctx;
}
