import { act, fireEvent, render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { MemoryRouter, Route, Routes } from "react-router-dom";
import { afterEach, describe, expect, test, vi } from "vitest";
import { AuthGuard } from "../../app/AuthGuard";
import { AppRoutes } from "../../app/router";
import { AdminAuthProvider } from "./AuthContext";
import { useAdminAuth } from "./useAdminAuth";
import type {
  AdminAuthAdapter,
  AdminAuthResult,
  AdminLoginErrorCode,
  AdminMe,
  AdminMfaErrorCode,
  AssuranceLevelSummary,
  TotpFactorSummary,
} from "./types";

interface FakeAuthOptions {
  hasSession?: boolean;
  assurance?: AssuranceLevelSummary;
  factors?: TotpFactorSummary[];
  adminMe?: AdminMe | null;
  loginResult?: AdminAuthResult<void, AdminLoginErrorCode>;
  validTotpCode?: string;
}

function createFakeAdapter(options: FakeAuthOptions = {}) {
  let hasSession = options.hasSession ?? false;
  let assurance: AssuranceLevelSummary = options.assurance ?? {
    currentLevel: null,
    nextLevel: null,
    lastTotpVerifiedAtMs: null,
  };
  let factors: TotpFactorSummary[] = options.factors ?? [];
  const adminMe = options.adminMe === undefined ? null : options.adminMe;
  const validCode = options.validTotpCode ?? "123456";
  let signOutCalls = 0;

  const adapter: AdminAuthAdapter = {
    async hasActiveSession() {
      return hasSession;
    },
    async signInWithPassword() {
      if (options.loginResult && !options.loginResult.ok) {
        return options.loginResult;
      }
      hasSession = true;
      assurance = {
        currentLevel: "aal1",
        nextLevel: "aal2",
        lastTotpVerifiedAtMs: null,
      };
      return { ok: true, data: undefined };
    },
    async getAssuranceLevel() {
      return assurance;
    },
    async listTotpFactors() {
      return factors;
    },
    async enrollTotp() {
      return {
        ok: true,
        data: {
          factorId: "totp-enrolled-1",
          qrCodeSvg: "data:image/svg+xml;utf8,<svg></svg>",
          secret: "JBSWY3DPEHPK3PXP",
          uri: "otpauth://totp/BeautyAdmin?secret=JBSWY3DPEHPK3PXP",
        },
      };
    },
    async verifyTotp(factorId, code): Promise<AdminAuthResult<void, AdminMfaErrorCode>> {
      if (code !== validCode) {
        return { ok: false, error: "INVALID_CODE" };
      }
      factors = [{ id: factorId, status: "verified" }];
      assurance = {
        currentLevel: "aal2",
        nextLevel: "aal2",
        lastTotpVerifiedAtMs: Date.now(),
      };
      return { ok: true, data: undefined };
    },
    async fetchAdminMe() {
      return assurance.currentLevel === "aal2" ? adminMe : null;
    },
    async signOut() {
      signOutCalls += 1;
      hasSession = false;
      assurance = {
        currentLevel: null,
        nextLevel: null,
        lastTotpVerifiedAtMs: null,
      };
    },
    subscribeAuthChanges() {
      return () => undefined;
    },
  };

  return {
    adapter,
    getSignOutCalls: () => signOutCalls,
  };
}

afterEach(() => {
  vi.useRealTimers();
});

describe("M1-13 Admin authentication (AT-57)", () => {
  test("AT-57 login has no prefilled credentials or role picker and shows lockout errors", async () => {
    const { adapter } = createFakeAdapter({
      loginResult: { ok: false, error: "RATE_LIMITED" },
    });
    render(
      <AdminAuthProvider adapter={adapter}>
        <MemoryRouter initialEntries={["/accounts"]}>
          <AppRoutes />
        </MemoryRouter>
      </AdminAuthProvider>,
    );

    const emailInput = (await screen.findByLabelText(
      "البريد الإلكتروني",
    )) as HTMLInputElement;
    const passwordInput = screen.getByLabelText(
      "كلمة المرور",
    ) as HTMLInputElement;

    expect(emailInput.value).toBe("");
    expect(passwordInput.value).toBe("");
    expect(screen.queryByRole("combobox")).not.toBeInTheDocument();

    await userEvent.type(emailInput, "owner@beauty.invalid");
    await userEvent.type(passwordInput, "SecretPass123!");
    await userEvent.click(
      screen.getByRole("button", { name: "متابعة إلى التحقق الثنائي" }),
    );

    expect(await screen.findByRole("alert")).toHaveTextContent(
      "تم تقييد محاولات الدخول مؤقتًا",
    );
  });

  test("AT-57 first login without TOTP enrolls QR, rejects wrong TOTP, and upgrades to aal2", async () => {
    const { adapter } = createFakeAdapter({
      adminMe: {
        role: "TRUST_SAFETY",
        permissions: ["MODERATION_DECIDE", "AUDIT_READ"],
        aal: "aal2",
      },
      validTotpCode: "654321",
    });

    render(
      <AdminAuthProvider adapter={adapter}>
        <MemoryRouter initialEntries={["/login"]}>
          <AppRoutes />
        </MemoryRouter>
      </AdminAuthProvider>,
    );

    await userEvent.type(
      await screen.findByLabelText("البريد الإلكتروني"),
      "ts@beauty.invalid",
    );
    await userEvent.type(
      screen.getByLabelText("كلمة المرور"),
      "StrongPass#2026",
    );
    await userEvent.click(
      screen.getByRole("button", { name: "متابعة إلى التحقق الثنائي" }),
    );

    expect(
      await screen.findByRole("heading", { name: "إعداد التحقق الثنائي (TOTP)" }),
    ).toBeInTheDocument();
    expect(
      await screen.findByAltText("رمز QR لإعداد التحقق الثنائي"),
    ).toBeInTheDocument();
    expect(screen.getByText("JBSWY3DPEHPK3PXP")).toBeInTheDocument();

    // Wrong TOTP is rejected
    const totpInput = screen.getByLabelText("رمز التحقق (٦ أرقام)");
    await userEvent.type(totpInput, "000000");
    await userEvent.click(screen.getByRole("button", { name: "تأكيد الرمز" }));
    expect(await screen.findByRole("alert")).toHaveTextContent(
      "رمز التحقق غير صحيح",
    );

    // Valid TOTP completes enrollment and enters the shell as TRUST_SAFETY
    await userEvent.clear(totpInput);
    await userEvent.type(totpInput, "654321");
    await userEvent.click(screen.getByRole("button", { name: "تأكيد الرمز" }));

    expect(await screen.findByText("الثقة والسلامة")).toBeInTheDocument();
    expect(
      screen.getByRole("navigation", { name: "التنقل الرئيسي" }),
    ).toBeInTheDocument();
  });

  test("AT-57 aal1 session cannot mount protected admin routes or load route data", async () => {
    const protectedLoader = vi.fn();
    function ProtectedPage() {
      protectedLoader();
      return <h1>بيانات إدارية محمية</h1>;
    }

    const { adapter } = createFakeAdapter({
      hasSession: true,
      assurance: {
        currentLevel: "aal1",
        nextLevel: "aal2",
        lastTotpVerifiedAtMs: null,
      },
      factors: [{ id: "f-verified", status: "verified" }],
      adminMe: {
        role: "OWNER_SUPERADMIN",
        permissions: ["AUDIT_READ"],
        aal: "aal2",
      },
    });

    render(
      <AdminAuthProvider adapter={adapter}>
        <MemoryRouter initialEntries={["/protected"]}>
          <Routes>
            <Route path="/mfa" element={<h1>تحدي التحقق الثنائي</h1>} />
            <Route element={<AuthGuard />}>
              <Route path="/protected" element={<ProtectedPage />} />
            </Route>
          </Routes>
        </MemoryRouter>
      </AdminAuthProvider>,
    );

    expect(
      await screen.findByRole("heading", { name: "تحدي التحقق الثنائي" }),
    ).toBeInTheDocument();
    expect(protectedLoader).not.toHaveBeenCalled();
  });

  test("AT-57 aal2 user without active v_admin_me sees generic 403 with request ID and no table names", async () => {
    const { adapter } = createFakeAdapter({
      hasSession: true,
      assurance: {
        currentLevel: "aal2",
        nextLevel: "aal2",
        lastTotpVerifiedAtMs: Date.now(),
      },
      factors: [{ id: "f-verified", status: "verified" }],
      adminMe: null,
    });

    render(
      <AdminAuthProvider adapter={adapter}>
        <MemoryRouter initialEntries={["/"]}>
          <AppRoutes />
        </MemoryRouter>
      </AdminAuthProvider>,
    );

    expect(
      await screen.findByRole("heading", { name: "غير مصرح بالوصول" }),
    ).toBeInTheDocument();
    expect(screen.getByText(/رقم المرجع:/)).toBeInTheDocument();
    expect(document.body.textContent).not.toMatch(
      /admin_staff_memberships|v_admin_me|public\./i,
    );
  });

  test("shows 2-minute idle warning and expires session after 30 minutes of inactivity", async () => {
    vi.useFakeTimers();
    let currentTime = 1_700_000_000_000;
    const { adapter, getSignOutCalls } = createFakeAdapter({
      hasSession: true,
      assurance: {
        currentLevel: "aal2",
        nextLevel: "aal2",
        lastTotpVerifiedAtMs: currentTime,
      },
      factors: [{ id: "f-verified", status: "verified" }],
      adminMe: {
        role: "OWNER_SUPERADMIN",
        permissions: ["AUDIT_READ"],
        aal: "aal2",
      },
    });

    render(
      <AdminAuthProvider
        adapter={adapter}
        idleTimeoutMs={30 * 60 * 1000}
        idleWarningMs={2 * 60 * 1000}
        now={() => currentTime}
      >
        <MemoryRouter initialEntries={["/"]}>
          <AppRoutes />
        </MemoryRouter>
      </AdminAuthProvider>,
    );

    await act(async () => {
      await Promise.resolve();
      await Promise.resolve();
    });
    expect(screen.getByText("المالك الأعلى")).toBeInTheDocument();

    // Advance 28 minutes -> warning banner appears
    currentTime += 28 * 60 * 1000 + 1000;
    await act(async () => {
      vi.advanceTimersByTime(1000);
    });
    expect(
      screen.getByText(/ستنتهي جلستكِ تلقائيًا/).closest('[role="alert"]'),
    ).not.toBeNull();

    // Advance past 30 minutes -> signs out and shows Session Expired (AD-04)
    currentTime += 2 * 60 * 1000;
    await act(async () => {
      vi.advanceTimersByTime(1000);
      await Promise.resolve();
    });

    expect(getSignOutCalls()).toBe(1);
    expect(
      screen.getByRole("heading", { name: "انتهت الجلسة" }),
    ).toBeInTheDocument();
  });

  test("requireRecentMfa skips challenge within 5 min and prompts step-up when stale", async () => {
    let currentTime = 1_700_000_000_000;
    const { adapter } = createFakeAdapter({
      hasSession: true,
      assurance: {
        currentLevel: "aal2",
        nextLevel: "aal2",
        lastTotpVerifiedAtMs: currentTime - 10 * 60 * 1000,
      },
      factors: [{ id: "f-verified", status: "verified" }],
      adminMe: {
        role: "OWNER_SUPERADMIN",
        permissions: ["AUDIT_READ"],
        aal: "aal2",
      },
      validTotpCode: "777888",
    });

    const results: boolean[] = [];
    function SensitiveActionProbe() {
      const { requireRecentMfa } = useAdminAuth();
      return (
        <button
          type="button"
          onClick={async () => {
            results.push(await requireRecentMfa());
          }}
        >
          تنفيذ إجراء حساس
        </button>
      );
    }

    render(
      <AdminAuthProvider adapter={adapter} now={() => currentTime}>
        <MemoryRouter initialEntries={["/sensitive"]}>
          <Routes>
            <Route element={<AuthGuard />}>
              <Route path="/sensitive" element={<SensitiveActionProbe />} />
            </Route>
          </Routes>
        </MemoryRouter>
      </AdminAuthProvider>,
    );

    const trigger = await screen.findByRole("button", {
      name: "تنفيذ إجراء حساس",
    });
    fireEvent.click(trigger);

    expect(
      await screen.findByRole("heading", {
        name: "إعادة تأكيد التحقق الثنائي",
      }),
    ).toBeInTheDocument();

    await userEvent.type(
      screen.getByLabelText("رمز التحقق (٦ أرقام)"),
      "777888",
    );
    await userEvent.click(screen.getByRole("button", { name: "تأكيد ومتابعة" }));

    await act(async () => {
      await Promise.resolve();
    });
    expect(results).toEqual([true]);

    // Second call within 5 minutes resolves immediately without modal
    currentTime += 60 * 1000;
    fireEvent.click(trigger);
    await act(async () => {
      await Promise.resolve();
    });
    expect(results).toEqual([true, true]);
  });
});
