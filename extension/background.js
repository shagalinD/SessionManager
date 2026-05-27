chrome.runtime.onInstalled.addListener(() => {
  chrome.storage.local.get(["relayBaseUrl"], (result) => {
    if (!result.relayBaseUrl) {
      chrome.storage.local.set({ relayBaseUrl: "http://10.192.208.67:8081" });
    }
  });
});

const FILL_RETRY_COUNT = 12;
const FILL_RETRY_DELAY_MS = 500;
const OPEN_DEDUPE_WINDOW_MS = 5000;
const recentOpenRequests = new Map();
const KNOWN_LOGIN_URLS_BY_HOST = {
  "github.com": "https://github.com/login",
  "gitlab.com": "https://gitlab.com/users/sign_in",
  "bitbucket.org": "https://bitbucket.org/account/signin/",
  "trello.com": "https://trello.com/login",
  "slack.com": "https://slack.com/signin",
  "notion.so": "https://www.notion.so/login",
  "figma.com": "https://www.figma.com/login",
  "dropbox.com": "https://www.dropbox.com/login",
  "atlassian.com": "https://id.atlassian.com/login",
};
const KNOWN_LOGIN_URLS_BY_SERVICE = {
  "github": "https://github.com/login",
  "gitlab": "https://gitlab.com/users/sign_in",
  "bitbucket": "https://bitbucket.org/account/signin/",
  "google": "https://accounts.google.com",
  "microsoft": "https://login.microsoftonline.com",
  "apple id": "https://appleid.apple.com/sign-in",
  "yandex": "https://passport.yandex.ru/pwl-yandex/auth/add?retpath=https%3A%2F%2Fid.yandex.ru%2F&noreturn=1&cause=auth",
  "vk": "https://id.vk.com/auth",
  "telegram": "https://web.telegram.org",
  "slack": "https://slack.com/signin",
  "notion": "https://www.notion.so/login",
  "figma": "https://www.figma.com/login",
  "trello": "https://trello.com/login",
  "atlassian": "https://id.atlassian.com/login",
  "jira": "https://id.atlassian.com/login",
  "dropbox": "https://www.dropbox.com/login",
  "cloudflare": "https://dash.cloudflare.com/login",
  "aws": "https://signin.aws.amazon.com",
  "openai": "https://platform.openai.com/login",
  "chatgpt": "https://chatgpt.com/auth/login",
  "linear": "https://linear.app/login",
};
const LOGIN_PATH_CANDIDATES = [
  "/login",
  "/log-in",
  "/signin",
  "/sign-in",
  "/auth",
  "/auth/login",
  "/account",
  "/account/login",
  "/accounts/login",
  "/user/login",
  "/users/sign_in",
  "/session/new",
  "/sessions/new",
  "/oauth/login",
  "/id/login",
];

function delay(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

function sendMessageToTab(tabId, message) {
  return new Promise((resolve) => {
    chrome.tabs.sendMessage(tabId, message, (response) => {
      if (chrome.runtime.lastError) {
        resolve({ ok: false, error: chrome.runtime.lastError.message });
        return;
      }
      resolve(response || { ok: false, error: "empty-response" });
    });
  });
}

function createTab(url) {
  return new Promise((resolve) => {
    chrome.tabs.create({ url, active: false }, (tab) => {
      if (chrome.runtime.lastError) {
        resolve({ ok: false, error: chrome.runtime.lastError.message });
        return;
      }
      resolve({ ok: true, tab });
    });
  });
}

function updateTab(tabId, url) {
  return new Promise((resolve) => {
    chrome.tabs.update(tabId, { url }, (tab) => {
      if (chrome.runtime.lastError) {
        resolve({ ok: false, error: chrome.runtime.lastError.message });
        return;
      }
      resolve({ ok: true, tab });
    });
  });
}

function normalizeServiceName(value) {
  return String(value || "").trim().toLowerCase();
}

function knownLoginUrl({ url, serviceName }) {
  const byService = KNOWN_LOGIN_URLS_BY_SERVICE[normalizeServiceName(serviceName)];
  if (byService) return byService;
  try {
    const parsed = new URL(url);
    const host = parsed.hostname.replace(/^www\./, "");
    return KNOWN_LOGIN_URLS_BY_HOST[host] || null;
  } catch (error) {
    return null;
  }
}

function candidateLoginUrls(url) {
  try {
    const parsed = new URL(url);
    const current = parsed.href.replace(/\/$/, "");
    const origin = parsed.origin;
    const candidates = LOGIN_PATH_CANDIDATES.map((path) => `${origin}${path}`);
    return Array.from(new Set(candidates)).filter((candidate) => candidate.replace(/\/$/, "") !== current);
  } catch (error) {
    return [];
  }
}

function didFillPassword(result) {
  return Boolean(result?.ok && result?.filledPassword);
}

async function fillTabWithRetries(tabId, payload) {
  let lastResponse = { ok: false, error: "not-started" };
  for (let attempt = 0; attempt < FILL_RETRY_COUNT; attempt += 1) {
    lastResponse = await sendMessageToTab(tabId, {
      type: "FILL_CREDENTIALS",
      payload,
    });
    if (lastResponse?.ok) return lastResponse;
    await delay(FILL_RETRY_DELAY_MS);
  }
  return lastResponse;
}

async function findLoginTargetWithRetries(tabId) {
  let lastResponse = { ok: false, error: "not-started" };
  for (let attempt = 0; attempt < 8; attempt += 1) {
    lastResponse = await sendMessageToTab(tabId, { type: "FIND_LOGIN_TARGET" });
    if (lastResponse?.ok) return lastResponse;
    await delay(400);
  }
  return lastResponse;
}

async function collectPageDetails(tabId) {
  return sendMessageToTab(tabId, { type: "COLLECT_PAGE_DETAILS" });
}

function waitForTabComplete(tabId) {
  return new Promise((resolve) => {
    let settled = false;
    let timeout = null;

    function finish(response) {
      if (settled) return;
      settled = true;
      if (timeout) clearTimeout(timeout);
      chrome.tabs.onUpdated.removeListener(listener);
      resolve(response);
    }

    function listener(updatedTabId, changeInfo) {
      if (updatedTabId !== tabId || changeInfo.status !== "complete") return;
      finish({ ok: true });
    }

    chrome.tabs.get(tabId, (tab) => {
      if (!chrome.runtime.lastError && tab?.status === "complete") {
        finish({ ok: true });
      }
    });

    timeout = setTimeout(() => {
      finish({ ok: false, error: "tab-load-timeout" });
    }, 30000);

    chrome.tabs.onUpdated.addListener(listener);
  });
}

async function openAndFill({ url, login, password, autoSubmit = true }) {
  const cleanUrl = String(url || "").trim();
  if (!/^https?:\/\//i.test(cleanUrl)) {
    return { ok: false, error: "invalid-url" };
  }

  console.log("[SessionManager] opening tab", cleanUrl);

  const created = await createTab(cleanUrl);
  if (!created.ok) return created;
  const tab = created.tab;
  if (!tab?.id) return { ok: false, error: "tab-not-created" };

  await waitForTabComplete(tab.id);
  const fillResult = await fillTabWithRetries(tab.id, {
    login,
    password,
    autoSubmit,
  });

  return {
    ok: Boolean(fillResult?.ok),
    tabId: tab.id,
    url: cleanUrl,
    error: fillResult?.error,
    submitted: Boolean(fillResult?.submitted),
  };
}

async function openAndFillDetached(payload) {
  const cleanUrl = String(payload?.url || "").trim();
  const startUrl = knownLoginUrl({
    url: cleanUrl,
    serviceName: payload?.serviceName,
  }) || cleanUrl;
  if (!/^https?:\/\//i.test(startUrl)) {
    return { ok: false, error: "invalid-url" };
  }

  const dedupeKey = `${String(payload?.serviceName || "").trim().toLowerCase()}\n${startUrl.toLowerCase()}\n${String(payload?.login || "").trim().toLowerCase()}`;
  const now = Date.now();
  const previousOpenAt = recentOpenRequests.get(dedupeKey) || 0;
  if (now - previousOpenAt < OPEN_DEDUPE_WINDOW_MS) {
    return { ok: true, url: startUrl, status: "duplicate-skipped" };
  }
  recentOpenRequests.set(dedupeKey, now);

  console.log("[SessionManager] opening tab", startUrl);

  const created = await createTab(startUrl);
  if (!created.ok) return created;
  const tab = created.tab;
  if (!tab?.id) return { ok: false, error: "tab-not-created" };

  waitForTabComplete(tab.id)
    .then(async () => {
      const initialDetails = await collectPageDetails(tab.id);
      console.log("[SessionManager] page details", {
        tabId: tab.id,
        url: startUrl,
        details: initialDetails,
      });

      const firstLoginTarget = await findLoginTargetWithRetries(tab.id);
      if (firstLoginTarget?.alreadySignedIn) {
        return {
          ok: true,
          alreadySignedIn: true,
          loginUrl: startUrl,
          source: "signed-in-detected",
        };
      }

      let fillResult = await fillTabWithRetries(tab.id, {
        login: payload.login,
        password: payload.password,
        autoSubmit: false,
      });
      if (didFillPassword(fillResult)) {
        return { ...fillResult, loginUrl: startUrl, source: "current-page" };
      }

      const loginTarget = await findLoginTargetWithRetries(tab.id);
      if (loginTarget?.alreadySignedIn) {
        return {
          ok: true,
          alreadySignedIn: true,
          loginUrl: startUrl,
          source: "signed-in-detected",
        };
      }
      let targetUrl = loginTarget?.url;
      if (!targetUrl || targetUrl === startUrl) {
        targetUrl = knownLoginUrl({
          url: cleanUrl,
          serviceName: payload?.serviceName,
        });
      }

      if (targetUrl && targetUrl !== startUrl) {
        const updated = await updateTab(tab.id, targetUrl);
        if (!updated.ok) return updated;
        await waitForTabComplete(tab.id);
        fillResult = await fillTabWithRetries(tab.id, {
          login: payload.login,
          password: payload.password,
          autoSubmit: false,
        });
        if (didFillPassword(fillResult)) {
          return {
            ...fillResult,
            loginUrl: targetUrl,
            source: loginTarget?.source || "known-login-url",
          };
        }
      }

      for (const candidateUrl of candidateLoginUrls(cleanUrl || startUrl)) {
        const updated = await updateTab(tab.id, candidateUrl);
        if (!updated.ok) continue;
        await waitForTabComplete(tab.id);

        const candidateTarget = await findLoginTargetWithRetries(tab.id);
        if (candidateTarget?.alreadySignedIn) {
          return {
            ok: true,
            alreadySignedIn: true,
            loginUrl: candidateUrl,
            source: "signed-in-detected",
          };
        }

        fillResult = await fillTabWithRetries(tab.id, {
          login: payload.login,
          password: payload.password,
          autoSubmit: false,
        });
        if (didFillPassword(fillResult)) {
          return {
            ...fillResult,
            loginUrl: candidateUrl,
            source: "keyword-path",
          };
        }
      }

      return {
        ...fillResult,
        ok: false,
        error: fillResult?.error || "login-form-not-found",
        triedKeywordPaths: true,
      };
    })
    .then((result) => {
      console.log("[SessionManager] fill result", {
        tabId: tab.id,
        url: startUrl,
        result,
      });
    })
    .catch((error) => {
      console.warn("[SessionManager] fill failed", {
        tabId: tab.id,
        url: startUrl,
        error: String(error?.message || error),
      });
    });

  return { ok: true, tabId: tab.id, url: startUrl, status: "opened" };
}

chrome.runtime.onMessage.addListener((message, sender, sendResponse) => {
  if (message?.type === "OPEN_URL") {
    const url = String(message.url || "").trim();
    if (!/^https?:\/\//i.test(url)) {
      sendResponse({ ok: false, error: "invalid-url" });
      return true;
    }

    chrome.tabs.create({ url }, () => {
      if (chrome.runtime.lastError) {
        sendResponse({ ok: false, error: chrome.runtime.lastError.message });
      } else {
        sendResponse({ ok: true });
      }
    });

    return true;
  }

  if (message?.type === "OPEN_AND_FILL") {
    openAndFillDetached(message.payload || {})
      .then((response) => sendResponse(response))
      .catch((error) => sendResponse({ ok: false, error: String(error?.message || error) }));
    return true;
  }

  return false;
});
