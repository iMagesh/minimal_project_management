import { type APIRequestContext, type Browser, type Page, type Response } from '@playwright/test';

const SEEDED_PROJECTS = new Set(['Beacon Redesign', 'DevPortal Sandbox', 'TurboTable OSS']);

export type ProjectFormOpts = {
  name: string;
  type?: string;
  hours?: string;
  uncheckCreator?: boolean;
};

const CREATE_URL = (url: string) => new URL(url).pathname === '/projects';

export function trackErrors(page: Page): string[] {
  const errors: string[] = [];
  page.on('console', (m) => {
    if (m.type() === 'error' && !/status of (409|422)\b/.test(m.text())) {
      errors.push(m.text());
    }
  });
  page.on('pageerror', (e) => errors.push(String(e)));
  return errors;
}

export async function fillProjectForm(page: Page, opts: ProjectFormOpts): Promise<void> {
  await page.goto('/projects/new');
  await page.getByLabel(/project name|^name$/i).fill(opts.name);
  if (opts.type !== undefined) await page.getByLabel(/project type|type/i).selectOption(opts.type);
  if (opts.hours !== undefined) await page.getByLabel(/estimated time/i).fill(opts.hours);
  if (opts.uncheckCreator) {
    const box = page.locator('input[type="checkbox"][name*="member"]:checked').first();
    if (await box.count()) await box.uncheck();
  }
}

export async function submitProject(
  page: Page,
): Promise<{ payload: string | null; res: Response }> {
  const [req, res] = await Promise.all([
    page.waitForRequest((r) => CREATE_URL(r.url()) && r.method() === 'POST'),
    page.waitForResponse((r) => CREATE_URL(r.url()) && r.request().method() === 'POST'),
    page.getByRole('button', { name: /create project|save|submit/i }).click(),
  ]);

  if ([201, 302, 303].includes(res.status())) {
    await page.waitForURL(/\/projects\/\d+$/);
  } else {
    await res.finished().catch(() => null);
  }

  return { payload: req.postData(), res };
}

export async function postProject(
  page: Page,
  opts: ProjectFormOpts,
): Promise<{ payload: string | null; res: Response }> {
  await fillProjectForm(page, opts);
  return submitProject(page);
}

export async function racePostProject(
  browser: Browser,
  opts: ProjectFormOpts,
): Promise<{ resA: Response; resB: Response; errors: string[] }> {
  const ctxA = await browser.newContext();
  const ctxB = await browser.newContext();
  try {
    const [pA, pB] = await Promise.all([ctxA.newPage(), ctxB.newPage()]);
    const errorsA = trackErrors(pA);
    const errorsB = trackErrors(pB);

    await Promise.all([fillProjectForm(pA, opts), fillProjectForm(pB, opts)]);
    const [{ res: resA }, { res: resB }] = await Promise.all([
      submitProject(pA),
      submitProject(pB),
    ]);

    return { resA, resB, errors: [...errorsA, ...errorsB] };
  } finally {
    await Promise.all([ctxA.close(), ctxB.close()]);
  }
}

export async function countPersistedProjects(
  page: Page,
  name: string | RegExp,
  opts?: { caseInsensitive?: boolean },
): Promise<number> {
  await page.goto('/projects');
  await page.reload();
  const linkOpts =
    typeof name !== 'string'
      ? { name }
      : opts?.caseInsensitive
        ? { name: new RegExp(`^${name.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') }
        : { name, exact: true };
  return page.getByTestId('projects-table').getByRole('link', linkOpts).count();
}

export async function clearTestProjects(request: APIRequestContext): Promise<void> {
  const res = await request.get('/projects.json');
  if (!res.ok()) return;
  const projects = (await res.json()) as Array<{ id: number; name: string }>;
  await Promise.all(
    projects
      .filter((p) => !SEEDED_PROJECTS.has(p.name))
      .map((p) => request.delete(`/projects/${p.id}.json`)),
  );
}
