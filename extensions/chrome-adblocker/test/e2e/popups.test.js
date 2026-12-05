// Pop-ups, in a real Chromium with the small list of test/e2e/lists: a
// tab a page opens to an address the list names as a pop-up is closed,
// however it gets there, and every other tab is left alone; and a page's
// own tab it sends to one as it opens another is put back on the page.

import assert from 'node:assert/strict';
import { join } from 'node:path';
import { after, before, test } from 'node:test';
import { build } from '../../tools/build.js';
import { complaints, htmlAttribute, launch, open, root, startServer, until } from './harness.js';

let server;
let browser;

before(async () => {
  const out = join(root, 'build-test');
  build({ lists: join(root, 'test', 'e2e', 'lists'), out, quiet: true });
  server = await startServer();
  browser = await launch(out);
});

after(async () => {
  await browser?.close();
  await server?.close();
});

/** Every tab as the extension sees it: [{ url, status }]. */
const tabs = () => browser.worker.evaluate(async () => (await chrome.tabs.query({})).map((tab) => ({ url: tab.pendingUrl || tab.url || '', status: tab.status })));

/** How many tabs have been opened since the worker was last asked to count them. */
async function counting() {
  await browser.worker.evaluate(() => {
    if (globalThis.madeTabs === undefined) chrome.tabs.onCreated.addListener(() => globalThis.madeTabs++);
    globalThis.madeTabs = 0;
  });
  return () => browser.worker.evaluate(() => globalThis.madeTabs);
}

/**
 * Opens a page of `host` holding `body`, does `act` on it, and says what
 * became of the tab that opened: { closed } or { kept: its address }.
 * A tab counts as kept once it has loaded a page of the web and is still
 * there `grace` milliseconds later: closing, where it happens, happens
 * before the page shows, however slow the machine.
 */
async function opening(host, body, act, { grace = 500 } = {}) {
  server.page(host, '/', `<!doctype html><title>${host}</title><body>${body}</body>`);
  const { page } = await open(browser.context, server.url(host));
  const before = (await tabs()).length;
  const made = await counting();
  await act(page);
  await until(async () => (await made()) >= 1, 'a tab to be opened');
  const closed = await until(async () => {
    const now = await tabs();
    if (now.length === before) return 'closed';
    return now.length > before && now.every((tab) => tab.status === 'complete') && now.at(-1).url.startsWith('http') ? 'loaded' : null;
  }, 'the opened tab to be closed or to load');
  let kept = null;
  if (closed === 'loaded') {
    await page.waitForTimeout(grace);
    if ((await tabs()).length > before) {
      const extra = browser.context.pages().filter((other) => other !== page && !other.url().startsWith('chrome-extension://'));
      kept = extra.map((other) => other.url()).at(-1) ?? null;
      for (const other of extra) await other.close();
    }
  }
  await page.close();
  return kept === null ? { closed: true } : { kept };
}

const link = (url) => `<a id="go" target="_blank" href="${htmlAttribute(url)}">a link that opens a tab</a>`;
// Pressed from inside the page, and not waited on: Playwright's own click
// waits for the tab it opens, and can wait for ever on one closed at once.
const click = (page) => page.evaluate(() => void setTimeout(() => document.getElementById('go').click(), 0));

test('a tab opened straight to a pop-up address is closed; one opened to any other is left', async () => {
  assert.deepEqual(await opening('news.test', link(server.url('popup-only.test', '/landing')), click), { closed: true });
  assert.deepEqual(await opening('news.test', link(server.url('cdn.popup-only.test', '/landing')), click), { closed: true }, 'a subdomain with its host');
  assert.deepEqual(await opening('news.test', link(server.url('plain.test', '/article')), click), { kept: server.url('plain.test', '/article') });
});

test('a window opened by script is closed too: straight there, opened empty and sent there, or by way of another page', async () => {
  const target = server.url('popup-only.test', '/landing');
  const button = (url, openBlank = false) => {
    const action = openBlank ? "const made = window.open('about:blank'); setTimeout(() => { made.location = this.dataset.url; }, 150)" : 'window.open(this.dataset.url)';
    return `<button id="go" data-url="${htmlAttribute(url)}" onclick="${action}">open</button>`;
  };
  assert.deepEqual(await opening('news.test', button(target), click), { closed: true });
  assert.deepEqual(await opening('news.test', button(target, true), click), { closed: true }, 'opened empty, then sent there');
  // By way of a page that sends it on once it has loaded.
  server.page('plain.test', '/out', `<!doctype html><body data-url="${htmlAttribute(target)}"><script>setTimeout(() => { location.href = document.body.dataset.url; }, 100);</script></body>`);
  assert.deepEqual(await opening('news.test', button(server.url('plain.test', '/out')), click, { grace: 3000 }), { closed: true }, 'by way of another page');
});

test('a pop-up filter is for the pages it names, of other sites where it says so, and an exception takes it back', async () => {
  const zoned = server.url('anything.test', '/pop.php?zone=7');
  assert.deepEqual(await opening('news.test', link(zoned), click), { closed: true }, 'domain=news.test, from news.test');
  assert.deepEqual(await opening('other.test', link(zoned), click), { kept: zoned }, 'and not from another site');
  const account = server.url('popup-only.test', '/account/');
  assert.deepEqual(await opening('news.test', link(account), click), { kept: account }, 'an exception for some of a host\'s addresses');
  const third = server.url('popthird.test', '/landing');
  assert.deepEqual(await opening('news.test', link(third), click), { closed: true }, 'third-party, from another site');
  assert.deepEqual(await opening('www.popthird.test', link(third), click), { kept: third }, 'and not from its own');
});

test('nothing is closed for a site let through, with the switch off, or while paused', async () => {
  const target = server.url('popup-only.test', '/landing');
  await browser.ask({ type: 'site:set', site: 'news.test', allowed: true });
  assert.deepEqual(await opening('news.test', link(target), click), { kept: target }, 'the page that opened it is let through');
  await browser.ask({ type: 'site:set', site: 'news.test', allowed: false });

  await browser.ask({ type: 'settings:set', patch: { popups: false } });
  assert.deepEqual(await opening('news.test', link(target), click), { kept: target }, 'the switch is off');
  await browser.ask({ type: 'settings:set', patch: { popups: true } });

  await browser.ask({ type: 'settings:set', patch: { paused: true } });
  assert.deepEqual(await opening('news.test', link(target), click), { kept: target }, 'paused');
  await browser.ask({ type: 'settings:set', patch: { paused: false } });

  assert.deepEqual(await opening('news.test', link(target), click), { closed: true }, 'and closed again after all that');
});

test('a tab the person opens for themselves is theirs, whatever its address', async () => {
  // No page opened it.
  const page = await browser.context.newPage();
  await page.goto(server.url('popup-only.test', '/landing'));
  await page.waitForTimeout(400);
  assert.equal(page.isClosed(), false);
  assert.equal(await page.title(), 'popup-only.test');
  await page.close();

  // One a page opened, in which the person then goes somewhere by the address bar.
  server.page('news.test', '/', `<!doctype html><body>${link(server.url('plain.test', '/article'))}</body>`);
  const { page: opener } = await open(browser.context, server.url('news.test'));
  const [made] = await Promise.all([browser.context.waitForEvent('page'), opener.click('#go')]);
  await made.waitForLoadState();
  await made.goto(server.url('popup-only.test', '/landing'));
  await made.waitForTimeout(400);
  assert.equal(made.isClosed(), false, 'gone to by hand, it is left');
  await made.close();

  // And one in which they press a link, having had the time to read what it showed.
  server.page('plain.test', '/article', `<!doctype html><title>Article</title><body><a id="on" href="${server.url('popup-only.test', '/landing')}">a link</a></body>`);
  const [again] = await Promise.all([browser.context.waitForEvent('page'), opener.click('#go')]);
  await again.waitForLoadState();
  await again.waitForTimeout(2300);
  await again.click('#on');
  await again.waitForURL('**/landing');
  await again.waitForTimeout(400);
  assert.equal(again.isClosed(), false, 'a link pressed in it is the person\'s doing');
  await again.close();
  await opener.close();
});

test('a page that opens a tab and sends its own to a pop-up address has its own tab put back on it', async () => {
  const article = server.url('plain.test', '/read');
  const ad = server.url('popup-only.test', '/under');
  // As a tab-under does: what was asked for opened in a new tab, and the
  // page's own tab sent to an ad a moment after.
  const sending = (to) => `<a id="go" target="_blank" href="${htmlAttribute(article)}" data-url="${htmlAttribute(to)}" onclick="setTimeout(() => { location.href = this.dataset.url; }, 50)">read on</a>`;
  server.page('news.test', '/under', `<!doctype html><title>under</title><body>${sending(ad)}</body>`);
  const under = server.url('news.test', '/under');
  const { page } = await open(browser.context, under);
  const made = browser.context.waitForEvent('page');
  await click(page);
  const opened = await made;
  await until(() => server.reached('popup-only.test', '/under'), 'the page to send its own tab to the ad');
  await until(async () => page.url() === under && !(await tabs()).some((tab) => tab.url.startsWith(ad)), 'its own tab, put back on the page');
  await opened.waitForLoadState();
  assert.equal(opened.url(), article, 'what was asked for, kept in its new tab');
  assert.equal(await page.title(), 'under');
  await opened.close();

  // One that sends its own tab anywhere else is left where it went.
  const next = server.url('plain.test', '/next');
  server.page('news.test', '/onward', `<!doctype html><title>onward</title><body>${sending(next)}</body>`);
  const { page: onward } = await open(browser.context, server.url('news.test', '/onward'));
  const other = browser.context.waitForEvent('page');
  await click(onward);
  const second = await other;
  await onward.waitForURL(next);
  await onward.waitForTimeout(500);
  assert.equal(onward.url(), next, 'left where its page sent it');
  await second.close();
  await onward.close();
  await page.close();
});

test('with a list switched off its pop-ups are no longer closed', async () => {
  const target = server.url('popup-only.test', '/landing');
  await browser.ask({ type: 'ruleset:set', id: 'easylist', enabled: false });
  assert.deepEqual(await opening('news.test', link(target), click), { kept: target });
  await browser.ask({ type: 'ruleset:set', id: 'easylist', enabled: true });
  assert.deepEqual(await opening('news.test', link(target), click), { closed: true });
});

test('after all of that, Chromium holds nothing against the extension', async (t) => {
  const held = await complaints(browser);
  if (!held) return t.skip('this Chromium has no extensions page to ask');
  assert.deepEqual(held, { state: 'ENABLED', warnings: [], manifest: [], errors: [] });
});
