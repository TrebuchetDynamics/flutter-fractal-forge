import { expect, test } from 'playwright/test';

test('Web Rust probe and Mandelbrot mini-copy dive', async ({ page }, testInfo) => {
  test.setTimeout(75_000);
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  page.on('console', message => {
    if (message.type() === 'error') errors.push(message.text());
  });
  page.on('requestfailed', request => {
    errors.push(`${request.url()}: ${request.failure()?.errorText}`);
  });

  const bridgeResponse = name => page.waitForResponse(response =>
    new URL(response.url()).pathname.endsWith(`/pkg/${name}`));
  const [script, wasm, probe] = await Promise.all([
    bridgeResponse('fractal_bridge.js'),
    bridgeResponse('fractal_bridge_bg.wasm'),
    page.waitForEvent('console', {
      predicate: message => message.text().startsWith('Rust engine snapshot probe'),
    }),
    page.goto('/?type=mandelbrot'),
  ]);
  expect(script.ok()).toBe(true);
  expect(wasm.ok()).toBe(true);
  expect(wasm.headers()['content-type']).toBe('application/wasm');
  expect(probe.text()).toMatch(/version: \d+\.\d+\.\d+/);
  expect(await page.evaluate(() => crossOriginIsolated)).toBe(true);

  // Flutter places the accessibility activator outside the viewport.
  await page.locator('flt-semantics-placeholder').evaluate(node => node.click());
  await expect(page.getByRole('button', { name: /Mandelbrot\. Show formula/ })).toBeVisible();
  await page.getByRole('button', { name: 'Tools', exact: true }).click();
  await page.getByRole('button', { name: 'Exploration settings', exact: true }).click();
  const miniCopy = page.getByRole('switch', { name: 'Dive to a mini copy' });
  await expect(miniCopy).not.toBeChecked();
  // Use the keyboard; Flutter's modal semantics overlay covers the switch hit target.
  await miniCopy.press('Space');
  await expect(miniCopy).toBeChecked();
  await page.screenshot({ path: testInfo.outputPath('mini-copy-settings.png') });
  await page.getByRole('button', { name: 'Play', exact: true }).press('Enter');

  // A fresh Mandelbrot view reaches the first (period-three airplane) nucleus.
  await expect.poll(() => page.evaluate(() => {
    const saved = localStorage.getItem('flutter.viewer_session_v1');
    if (!saved) return false;
    const { moduleId, view: { pan, zoom } } = JSON.parse(JSON.parse(saved));
    return moduleId === 'mandelbrot' && zoom > 2 &&
      Math.abs(pan[0] + 1.7548776662466927) < 1e-5 && Math.abs(pan[1]) < 1e-5;
  }), { timeout: 45_000 }).toBe(true);
  expect(errors).toEqual([]);
});
