import { render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { MemoryRouter } from "react-router-dom";
import { AppRoutes } from "./router";

const labels = [
  "نظرة عامة",
  "الحسابات",
  "السلامة",
  "المحتوى",
  "دعوات المؤسسين",
  "منح الاحتراف",
  "الخطط",
  "النظام والتدقيق",
];

test("renders the Arabic RTL shell with all P0 sections", async () => {
  render(
    <MemoryRouter initialEntries={["/"]}>
      <AppRoutes />
    </MemoryRouter>,
  );
  const navigation = screen.getByRole("navigation", { name: "التنقل الرئيسي" });
  expect(navigation.closest('[dir="rtl"]')).not.toBeNull();
  for (const label of labels)
    expect(
      within(navigation).getByRole("link", { name: label }),
    ).toBeInTheDocument();
  expect(within(navigation).getAllByRole("link")).toHaveLength(8);
  expect(
    within(navigation).queryByRole("link", {
      name: /الحملات|الشرائح|الرسائل المجدولة/,
    }),
  ).not.toBeInTheDocument();
  expect(screen.getByText("قريبًا")).toBeInTheDocument();
  await userEvent.click(
    within(navigation).getByRole("link", { name: "الحسابات" }),
  );
  expect(screen.getByRole("heading", { name: "الحسابات" })).toBeInTheDocument();
});
