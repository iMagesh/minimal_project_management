import { test, expect } from "@playwright/test";
import {
  clearTestProjects,
  countPersistedProjects,
  postProject,
  racePostProject,
  trackErrors,
} from "./helpers/projectForm";

test.describe("New Project Contracts", () => {
  test.beforeAll(({ request }) => clearTestProjects(request));

  test("Create new project", async ({ page }) => {
    const errors = trackErrors(page);
    const id = Date.now();
    const uniqName = `Apollo-${id}`;

    const req1 = await postProject(page, {
      name: uniqName,
      type: "client_billable",
      hours: "10",
    });
    expect([200, 201, 302, 303]).toContain(req1.res.status());

    expect(errors).toEqual([]);
  });

});
