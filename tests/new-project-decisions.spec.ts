import { test, expect, type Page, type TestInfo } from '@playwright/test';

type ProjectType = 'client_billable' | 'internal_sandbox' | 'open_source';

interface NewProjectInput {
  name: string;
  projectType?: ProjectType | '';
  estimatedTime?: string;
  membersToCheck?: string[];
  membersToUncheck?: string[];
}

interface CapturedBrowserErrors {
  consoleErrors: string[];
  pageErrors: string[];
}

/**
 * Attaches console.error and uncaught pageerror listeners to a Page so
 * browser runtime errors are surfaced cleanly in test assertions.
 */
function attachErrorCapture(page: Page): CapturedBrowserErrors {
  const errors: CapturedBrowserErrors = {
    consoleErrors: [],
    pageErrors: [],
  };

  page.on('console', (msg) => {
    if (msg.type() === 'error') {
      errors.consoleErrors.push(msg.text());
    }
  });

  page.on('pageerror', (err) => {
    errors.pageErrors.push(err.message);
  });

  return errors;
}

/**
 * Generates a unique project name per browser/project run so parallel
 * Chromium, Firefox, and WebKit runs do not collide on shared dev SQLite rows.
 */
function scopedName(base: string, testInfo: TestInfo): string {
  const suffix = `${testInfo.project.name}-${Date.now()}-${Math.floor(Math.random() * 1000)}`;
  return `${base}-${suffix}`;
}

/**
 * Navigates to /projects/new and fills the New Project form controls.
 */
async function fillNewProjectForm(page: Page, input: NewProjectInput): Promise<void> {
  await page.goto('/projects/new');
  await expect(page.getByTestId('project-form')).toBeVisible();

  await page.getByLabel('Project Name').fill(input.name);

  if (input.membersToUncheck) {
    for (const memberName of input.membersToUncheck) {
      await page.getByLabel(memberName, { exact: false }).uncheck();
    }
  }

  if (input.membersToCheck) {
    for (const memberName of input.membersToCheck) {
      await page.getByLabel(memberName, { exact: false }).check();
    }
  }

  if (input.projectType !== undefined) {
    await page.getByLabel('Project Type').selectOption(input.projectType);
  }

  if (input.estimatedTime !== undefined) {
    await page.getByLabel('Estimated Time (hours)').fill(input.estimatedTime);
  }
}

/**
 * Submits the New Project form, captures the POST /projects HTTP response,
 * and waits for Turbo navigation or inline validation errors to settle.
 */
async function submitNewProjectForm(page: Page) {
  const responsePromise = page.waitForResponse(
    (res) => res.url().endsWith('/projects') && res.request().method() === 'POST',
  );
  await page.getByRole('button', { name: 'Create Project' }).click();
  const response = await responsePromise;

  if ([201, 302, 303].includes(response.status())) {
    await page.waitForURL(/\/projects\/\d+$/);
  } else {
    await expect(page.getByTestId('form-errors')).toBeVisible();
  }

  return response;
}

/**
 * Deletes a created project via JSON API if a show URL (/projects/:id) was reached.
 */
async function cleanupProjectByUrl(page: Page, url: string): Promise<void> {
  const match = url.match(/\/projects\/(\d+)$/);
  if (match) {
    await page.request.delete(`/projects/${match[1]}.json`);
  }
}

test.describe('New Project contract & decision harness', () => {
  test('creates a valid project via form submit and persists across page.reload()', async ({
    page,
  }, testInfo) => {
    const errors = attachErrorCapture(page);
    const projectName = scopedName('ApolloBaseline', testInfo);

    await fillNewProjectForm(page, {
      name: projectName,
      membersToCheck: ['Devon Brooks'],
      projectType: 'client_billable',
      estimatedTime: '24',
    });

    const response = await submitNewProjectForm(page);
    expect([201, 302, 303]).toContain(response.status());

    const createdUrl = page.url();

    try {
      await page.reload();
      await expect(page.getByRole('heading', { name: projectName })).toBeVisible();
      await expect(page.getByTestId('project-type')).toHaveText('client_billable');
      await expect(page.getByTestId('project-members')).toContainText('Maya Lin');
      await expect(page.getByTestId('project-members')).toContainText('Devon Brooks');
      expect(errors.pageErrors).toEqual([]);
    } finally {
      await cleanupProjectByUrl(page, createdUrl);
    }
  });

  test('returns 422 on invalid fields and 409 on sequential exact duplicate name', async ({
    page,
  }, testInfo) => {
    const errors = attachErrorCapture(page);
    const projectName = scopedName('ApolloExact', testInfo);

    // 1. Blank form fields -> 422 Unprocessable Content with visible DOM errors
    await fillNewProjectForm(page, {
      name: '',
      projectType: '',
      estimatedTime: '',
    });
    const invalidResponse = await submitNewProjectForm(page);
    expect(invalidResponse.status()).toBe(422);
    await expect(page.getByTestId('form-errors')).toContainText("Name can't be blank");

    // 2. Create valid project -> 302 redirect
    await fillNewProjectForm(page, {
      name: projectName,
      projectType: 'client_billable',
      estimatedTime: '10',
    });
    const createdResponse = await submitNewProjectForm(page);
    expect([201, 302, 303]).toContain(createdResponse.status());
    const createdUrl = page.url();

    try {
      // 3. Exact duplicate sequential submit -> 409 Conflict with visible DOM errors
      await fillNewProjectForm(page, {
        name: projectName,
        projectType: 'client_billable',
        estimatedTime: '10',
      });
      const duplicateResponse = await submitNewProjectForm(page);
      expect(duplicateResponse.status()).toBe(409);
      await expect(page.getByTestId('form-errors')).toContainText('Name has already been taken');
      expect(errors.pageErrors).toEqual([]);
    } finally {
      await cleanupProjectByUrl(page, createdUrl);
    }
  });

  test('observes case-variant project names ("Apollo" vs "apollo") and lookup ambiguity', async ({
    page,
  }, testInfo) => {
    const errors = attachErrorCapture(page);
    const base = scopedName('Apollo', testInfo);
    const upperName = base;
    const lowerName = base.toLowerCase();
    const createdUrls: string[] = [];

    try {
      // 1. Create "Apollo-..."
      await fillNewProjectForm(page, {
        name: upperName,
        projectType: 'client_billable',
        estimatedTime: '12',
      });
      const firstResponse = await submitNewProjectForm(page);
      expect([201, 302, 303]).toContain(firstResponse.status());
      createdUrls.push(page.url());

      // 2. Attempt case-variant "apollo-..."
      await fillNewProjectForm(page, {
        name: lowerName,
        projectType: 'client_billable',
        estimatedTime: '12',
      });
      const secondResponse = await submitNewProjectForm(page);

      // TODO(decision): Lock in PO contract once Q1 in specs/new-project-validation.md is resolved:
      // - Currently returns 302/201 because Rails uniqueness is case-sensitive.
      // - Update to expect(secondResponse.status()).toBe(409) (or 422) and inline error text if case-insensitive uniqueness is chosen.
      const secondStatus = secondResponse.status();
      if ([201, 302, 303].includes(secondStatus)) {
        createdUrls.push(page.url());

        // Observe downstream lookup collision when both variants exist
        await page.goto('/projects');
        await page.getByLabel('Lookup project by name').fill(lowerName);
        await Promise.all([
          page.waitForURL(/\/projects\?lookup_name=/),
          page.getByRole('button', { name: 'Lookup' }).click(),
        ]);
        await expect(page.getByTestId('flash-alert')).toContainText('Ambiguous lookup');
        await page.reload();
        await expect(page.getByTestId('projects-table')).toContainText(upperName);
      }

      expect(errors.pageErrors).toEqual([]);
    } finally {
      for (const url of createdUrls) {
        await cleanupProjectByUrl(page, url);
      }
    }
  });

  test('fires concurrent POST /projects across parallel browser contexts', async ({
    browser,
  }, testInfo) => {
    const contextA = await browser.newContext();
    const contextB = await browser.newContext();
    const pageA = await contextA.newPage();
    const pageB = await contextB.newPage();

    const errorsA = attachErrorCapture(pageA);
    const errorsB = attachErrorCapture(pageB);
    const raceName = scopedName('ConcurrentApollo', testInfo);

    try {
      await Promise.all([
        fillNewProjectForm(pageA, {
          name: raceName,
          projectType: 'internal_sandbox',
          estimatedTime: '8',
        }),
        fillNewProjectForm(pageB, {
          name: raceName,
          projectType: 'internal_sandbox',
          estimatedTime: '8',
        }),
      ]);

      // Fire both form submissions concurrently and wait for each page to settle
      const [resA, resB] = await Promise.all([
        submitNewProjectForm(pageA),
        submitNewProjectForm(pageB),
      ]);

      const statuses = [resA.status(), resB.status()].sort();

      // TODO(decision): Lock in concurrency contract once Q2 in specs/new-project-validation.md is resolved:
      // - Without a DB unique index, both requests may return 302/201 and create duplicate records.
      // - Once DB unique index + rescue RecordNotUnique is added, assert one succeeds (302/201) and one conflicts (409/422).
      expect(statuses.length).toBe(2);

      // Inspect persisted state via JSON API after reload
      await pageA.goto('/projects');
      await pageA.reload();
      const listRes = await pageA.request.get('/projects.json');
      expect(listRes.ok()).toBeTruthy();
      const projects = (await listRes.json()) as Array<{ id: number; name: string }>;
      const matching = projects.filter((p) => p.name === raceName);
      expect(matching.length).toBeGreaterThanOrEqual(1);

      expect(errorsA.pageErrors).toEqual([]);
      expect(errorsB.pageErrors).toEqual([]);
    } finally {
      const listRes = await pageA.request.get('/projects.json').catch(() => null);
      if (listRes && listRes.ok()) {
        const projects = (await listRes.json()) as Array<{ id: number; name: string }>;
        for (const p of projects.filter((item) => item.name === raceName)) {
          await pageA.request.delete(`/projects/${p.id}.json`);
        }
      }
      await contextA.close();
      await contextB.close();
    }
  });

  test('observes creator membership when creator checkbox is unchecked', async ({
    page,
  }, testInfo) => {
    const errors = attachErrorCapture(page);
    const projectName = scopedName('UncheckedCreator', testInfo);

    await fillNewProjectForm(page, {
      name: projectName,
      membersToUncheck: ['Maya Lin'],
      membersToCheck: ['Priya Nair'],
      projectType: 'open_source',
      estimatedTime: '15',
    });

    const response = await submitNewProjectForm(page);
    expect([201, 302, 303]).toContain(response.status());
    const createdUrl = page.url();

    try {
      await page.reload();

      // TODO(decision): Lock in creator membership rule once Q3 in specs/new-project-validation.md is resolved:
      // - Currently Maya Lin remains project.creator while omitted from project.members ("Creator in members: No").
      // - Update to assert either forced creator membership ("Yes") or 422 validation error if disallowed.
      await expect(page.getByTestId('creator-membership-status')).toContainText('Creator in members:');
      await expect(page.getByTestId('project-members')).toContainText('Priya Nair');

      expect(errors.pageErrors).toEqual([]);
    } finally {
      await cleanupProjectByUrl(page, createdUrl);
    }
  });
});
