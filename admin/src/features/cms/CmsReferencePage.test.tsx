import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { beforeEach, expect, test, vi } from "vitest";
import { AdminAuthProvider } from "../auth/AuthContext";
import type { AdminAuthAdapter, AdminMe } from "../auth/types";
import { AreasPage } from "../reference-data/AreasPage";
import { CategoriesPage } from "../reference-data/CategoriesPage";
import { CmsPage } from "./CmsPage";

const mocks = vi.hoisted(() => ({
  editorial: vi.fn(),
  licensed: vi.fn(),
  areas: vi.fn(),
  categories: vi.fn(),
  send: vi.fn(),
}));

vi.mock("./cmsApi", () => ({
  loadAdminEditorial: mocks.editorial,
  loadLicensedPortfolioItems: mocks.licensed,
}));
vi.mock("../reference-data/referenceDataApi", () => ({
  loadAdminAreas: mocks.areas,
  loadAdminCategories: mocks.categories,
}));
vi.mock("../../lib/supabase", () => ({
  getAdminSupabaseClient: () => ({
    auth: {
      getSession: async () => ({
        data: { session: { access_token: "test-token" } },
        error: null,
      }),
    },
    functions: {
      invoke: async (_fn: string, opts: { body: unknown }) =>
        mocks.send(opts.body),
    },
  }),
}));

const ownerAdapter: AdminAuthAdapter = {
  hasActiveSession: async () => true,
  signInWithPassword: async () => ({ ok: true, data: undefined }),
  getAssuranceLevel: async () => ({
    currentLevel: "aal2",
    nextLevel: "aal2",
    lastTotpVerifiedAtMs: Date.now(),
  }),
  listTotpFactors: async () => [{ id: "f-1", status: "verified" }],
  enrollTotp: async () => ({ ok: false, error: "ENROLL_FAILED" }),
  verifyTotp: async () => ({ ok: true, data: undefined }),
  fetchAdminMe: async (): Promise<AdminMe> => ({
    role: "OWNER_SUPERADMIN",
    permissions: ["CMS_PUBLISH"],
    aal: "aal2",
  }),
  signOut: async () => undefined,
  subscribeAuthChanges: () => () => undefined,
};

beforeEach(() => {
  vi.clearAllMocks();
});

test("AT-58 CMS draft shows RTL preview, has no scheduling fields, and shows CONTENT_RIGHTS_DENIED", async () => {
  mocks.editorial.mockResolvedValue([
    {
      id: "ed-1",
      title: "موسم الزفاف",
      subtitle: "أفضل الإطلالات",
      placement: "HOME_HERO",
      area_scope: [],
      status: "DRAFT",
      sort: 1,
      visible: true,
      rights_verified: false,
      cover_media_id: null,
      cover_portfolio_item_id: null,
      published_at: null,
      version: 1,
      items: [],
    },
  ]);
  mocks.licensed.mockResolvedValue([]);
  mocks.areas.mockResolvedValue([]);
  mocks.send.mockResolvedValue({
    data: { error: { code: "CONTENT_RIGHTS_DENIED", retryable: false } },
    error: null,
  });

  render(
    <AdminAuthProvider adapter={ownerAdapter}>
      <CmsPage />
    </AdminAuthProvider>,
  );

  expect(await screen.findByText("موسم الزفاف")).toBeInTheDocument();
  await userEvent.click(
    screen.getByRole("button", { name: "إنشاء محتوى جديد" }),
  );
  expect(screen.getByLabelText("معاينة Android RTL")).toBeInTheDocument();
  expect(screen.queryByLabelText(/جدولة|publish_at/)).not.toBeInTheDocument();
  await userEvent.click(screen.getByRole("button", { name: "إلغاء" }));

  await userEvent.click(screen.getByRole("button", { name: "نشر" }));
  await userEvent.type(screen.getByLabelText(/سبب الإجراء/), "نشر موسم الزفاف");
  await userEvent.click(screen.getByRole("button", { name: "تأكيد" }));

  expect(
    await screen.findByText(/حقوق استخدام الغلاف أو العناصر غير مؤكدة/),
  ).toBeInTheDocument();
});

test("AT-58 categories and areas save via commands with reason", async () => {
  mocks.categories.mockResolvedValue([
    {
      id: "cat-1",
      slug: "bridal",
      name_ar: "عرائس",
      icon_key: "sparkles",
      sort: 1,
      is_active: true,
      version: 1,
    },
  ]);
  mocks.areas.mockResolvedValue([
    {
      id: "gov-1",
      parent_id: null,
      level: "GOVERNORATE",
      name_ar: "القاهرة",
      is_active: true,
      sort: 1,
      version: 1,
    },
  ]);
  mocks.send.mockResolvedValue({ data: { state: "ACTIVE" }, error: null });

  const { unmount } = render(
    <AdminAuthProvider adapter={ownerAdapter}>
      <CategoriesPage />
    </AdminAuthProvider>,
  );
  await userEvent.click(
    await screen.findByRole("button", { name: "تعديل" }),
  );
  await userEvent.type(
    screen.getByLabelText(/سبب التعديل/),
    "تحديث ترتيب التصنيف",
  );
  await userEvent.click(screen.getByRole("button", { name: "حفظ" }));
  expect(mocks.send).toHaveBeenCalledWith(
    expect.objectContaining({ command: "admin.manageCategories" }),
  );
  unmount();

  render(
    <AdminAuthProvider adapter={ownerAdapter}>
      <AreasPage />
    </AdminAuthProvider>,
  );
  await userEvent.click(
    await screen.findByRole("button", { name: "تعديل" }),
  );
  await userEvent.type(
    screen.getByLabelText(/سبب التعديل/),
    "تعديل حالة المنطقة",
  );
  await userEvent.click(screen.getByRole("button", { name: "حفظ" }));
  expect(mocks.send).toHaveBeenCalledWith(
    expect.objectContaining({ command: "admin.manageAreas" }),
  );
});
