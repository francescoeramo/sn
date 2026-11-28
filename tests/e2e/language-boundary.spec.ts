import { test, expect } from '@playwright/test';

test('sicurezza: il caricamento e il composer non tentano eval sotto CSP', async ({ page }) => {
  const cdp = await page.context().newCDPSession(page);
  const violations: string[] = [];
  await cdp.send('Audits.enable');
  cdp.on('Audits.issueAdded', ({ issue }) => {
    if (issue.code === 'ContentSecurityPolicyIssue') violations.push(JSON.stringify(issue.details));
  });
  await page.goto('/demo');
  await page.getByRole('heading', { name: 'Home.', exact: true }).waitFor();
  await page
    .getByRole('button', { name: 'Crea un post', exact: true })
    .filter({ visible: true })
    .click();
  await expect(page.getByRole('dialog')).toBeVisible();
  await page.evaluate(
    () => new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve))),
  );
  expect(violations).toEqual([]);
});

test('lingua: preserva i contenuti personali aggiunti e aggiornati in inglese', async ({
  page,
}) => {
  await page.addInitScript(() => localStorage.setItem('sn-language', 'en'));
  await page.goto('/demo');
  await expect(page.getByRole('heading', { name: 'Home.' })).toBeVisible();
  await page.evaluate(() => {
    const content = document.createElement('p');
    content.dataset.userCopy = '';
    content.id = 'language-boundary-fixture';
    content.textContent = 'Esplora';
    document.querySelector('main')!.append(content);
  });
  const content = page.locator('#language-boundary-fixture');
  await expect(content).toHaveText('Esplora');
  await page.evaluate(() => {
    document.querySelector('#language-boundary-fixture')!.firstChild!.nodeValue = 'Notifiche';
  });
  // Wait for the translation observer's mutation delivery, including its own writes.
  await page.evaluate(
    () => new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve))),
  );
  await expect(content).toHaveText('Notifiche');
  await page.evaluate(() => {
    const child = document.createElement('span');
    child.textContent = 'Collaborazioni';
    child.setAttribute('title', 'Notifiche');
    document.querySelector('#language-boundary-fixture')!.append(child);
  });
  await expect(content.locator('span')).toHaveText('Collaborazioni');
  await expect(content.locator('span')).toHaveAttribute('title', 'Notifiche');
  await page.evaluate(() => {
    document.querySelector('#language-boundary-fixture span')!.setAttribute('title', 'Esplora');
  });
  await page.evaluate(
    () => new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve))),
  );
  await expect(content.locator('span')).toHaveAttribute('title', 'Esplora');
});
