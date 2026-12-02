import assert from 'node:assert/strict';
import {mkdtemp} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import puppeteer from 'puppeteer-core';

const root = await mkdtemp(join(tmpdir(), 'window-label-'));
const active = new Set();

async function openWindow(profile, label) {
  const args = ['--window-size=1100,800', '--force-renderer-accessibility',
    '--no-first-run', '--no-default-browser-check', '-ShowHomeButton', '<true/>'];
  if (label) args.push('--ant-window-label=' + label);
  const browser = await puppeteer.launch({
    executablePath: process.env.CHROMIUM_BIN, headless: false, defaultViewport: null,
    userDataDir: join(root, profile), args: [...args, 'about:blank'],
  });
  active.add(browser);
  return browser;
}

async function closeWindow(browser) {
  await browser.close();
  active.delete(browser);
}

async function toolbar(browser) {
  const [page] = await browser.pages();
  await page.goto('chrome://accessibility/');
  const show = '#browsers [id$="-showOrRefreshTree"]';
  await page.waitForSelector(show);
  await page.$eval('#filter-allow', input => { input.value = '*'; });
  await page.$eval('#filter-deny', input => { input.value = ''; });
  await page.click(show);
  const tree = '#browsers pre[id$="-tree"]';
  await page.waitForFunction(selector => document.querySelector(selector)?.textContent?.includes('HomeButton'), {}, tree);
  const lines = await page.$eval(tree, pre => Array.from(pre.children, row => row.textContent));
  return lines.filter(line => /class_name=(HomeButton|LocationBarView|Label)\b/.test(line));
}

function bounds(line) {
  assert.ok(line, 'Native toolbar control is missing');
  const match = line.match(/\((-?[\d.]+),\s*(-?[\d.]+)\)-\(([\d.]+),\s*([\d.]+)\)/);
  assert.ok(match, line);
  return {x: Number(match[1]), width: Number(match[3])};
}

function check(lines, label, hidden) {
  const home = bounds(lines.find(line => line.includes('class_name=HomeButton ')));
  const address = bounds(lines.find(line => line.includes('class_name=LocationBarView ')));
  assert.ok(home.width > 0 && address.width > home.width && home.x + home.width <= address.x,
    'Unexpected native toolbar geometry: ' + JSON.stringify({home, address}));
  const item = lines.find(line => line.includes('class_name=Label ') && line.includes('name=' + label + ' '));
  if (hidden) {
    assert.equal(item, undefined, 'Hidden profile label is still in the toolbar');
  } else {
    const rect = bounds(item);
    assert.ok(rect.width > 0 && home.x + home.width <= rect.x && rect.x + rect.width <= address.x,
      JSON.stringify({home, label: rect, address}));
  }
  console.log(JSON.stringify({label, hidden, home, address, labelBounds: item && bounds(item)}));
  return address.x - home.x - home.width;
}

try {
  const a = await openWindow('a', '资讯 A');
  if (process.env.REFERENCE_CORE === 'true') {
    check(await toolbar(a), '资讯 A', true);
  } else {
    const b = await openWindow('b', '工作 B');
    const gap = check(await toolbar(a), '资讯 A', false);
    check(await toolbar(b), '工作 B', false);
    await closeWindow(a);
    const hidden = await openWindow('a', '');
    assert.ok(check(await toolbar(hidden), '资讯 A', true) < gap, 'Hiding the label must return space to the address bar');
    check(await toolbar(b), '工作 B', false);
  }
} finally {
  await Promise.allSettled([...active].map(closeWindow));
}
