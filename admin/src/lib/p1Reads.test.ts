import { beforeEach, describe, expect, it, vi } from "vitest";
import {
  loadAdminActionRequests,
  loadCmsScheduleReviews,
  loadMarketingCampaigns,
} from "./p1Reads";

const mockOrder = vi.fn();
const mockSelect = vi.fn(() => ({ order: mockOrder }));
const mockFrom = vi.fn(() => ({ select: mockSelect }));

vi.mock("./supabase", () => ({
  getAdminSupabaseClient: () => ({ from: mockFrom }),
}));

describe("p1Reads", () => {
  beforeEach(() => {
    vi.clearAllMocks();
    mockOrder.mockResolvedValue({ data: [], error: null });
  });

  it("queries v_admin_cms_schedule_reviews", async () => {
    await loadCmsScheduleReviews();
    expect(mockFrom).toHaveBeenCalledWith("v_admin_cms_schedule_reviews");
  });

  it("queries v_admin_marketing_campaigns", async () => {
    await loadMarketingCampaigns();
    expect(mockFrom).toHaveBeenCalledWith("v_admin_marketing_campaigns");
  });

  it("queries v_admin_action_requests", async () => {
    await loadAdminActionRequests();
    expect(mockFrom).toHaveBeenCalledWith("v_admin_action_requests");
  });
});
