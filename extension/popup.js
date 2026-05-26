const DEFAULT_RELAY_BASE = "http://127.0.0.1:8081";
const LOCAL_RELAY_INFO_URL = "http://127.0.0.1:8081/api/relay-info";
const REQUEST_PATH = "/request";
const GET_PATH = "/get";

let relayBaseUrl = DEFAULT_RELAY_BASE;
let sessionId = "";
let credentials = [];
let refreshInProgress = false;
let loginInProgress = false;
let lastLoginAllSignature = "";

const statusText = document.getElementById("statusText");
const relayLabel = document.getElementById("relayLabel");
const sessionLabel = document.getElementById("sessionLabel");
const qrcodeImg = document.getElementById("qrcodeImg");
const qrUrl = document.getElementById("qrUrl");
const credentialsList = document.getElementById("credentialsList");
const loginAllBtn = document.getElementById("loginAllBtn");

function newSessionId() {
  return `session_${Math.random().toString(36).slice(2, 10)}_${Date.now()}`;
}

function isValidSiteUrl(value) {
  return /^https?:\/\//i.test(String(value || "").trim());
}

function setStatus(text, ok = true) {
  statusText.textContent = text;
  statusText.style.color = ok ? "#166534" : "#b91c1c";
}

function getSessionUrl() {
  return `${relayBaseUrl}${REQUEST_PATH}?session=${encodeURIComponent(sessionId)}`;
}

function renderQr() {
  const sessionUrl = getSessionUrl();
  const imgUrl = `${relayBaseUrl}/api/qr.png?data=${encodeURIComponent(sessionUrl)}`;
  qrcodeImg.src = imgUrl;
  qrUrl.textContent = sessionUrl;
  relayLabel.textContent = relayBaseUrl;
  sessionLabel.textContent = sessionId;
}

async function detectRelayBaseUrl(savedRelayBaseUrl) {
  try {
    const info = await fetchJson(LOCAL_RELAY_INFO_URL, 2000);
    if (info?.relayBaseUrl && /^https?:\/\//i.test(info.relayBaseUrl)) {
      return String(info.relayBaseUrl);
    }
  } catch (error) {
    // Node relay may be stopped; use the saved/manual value below.
  }
  return savedRelayBaseUrl || DEFAULT_RELAY_BASE;
}

async function fetchJson(url, timeoutMs = 5000) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const response = await fetch(url, {
      method: "GET",
      headers: { Accept: "application/json" },
      signal: controller.signal
    });
    if (!response.ok) {
      throw new Error(`HTTP ${response.status}`);
    }
    return await response.json();
  } finally {
    clearTimeout(timer);
  }
}

function escapeHtml(value) {
  return String(value || "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/\"/g, "&quot;");
}

function renderList() {
  loginAllBtn.disabled = credentials.filter((item) => item.serviceName || isValidSiteUrl(item.url)).length === 0;

  if (credentials.length === 0) {
    credentialsList.innerHTML = "<p class='meta'>Пока нет данных для этой сессии.</p>";
    return;
  }

  credentialsList.innerHTML = credentials
    .map((item, index) => {
      const safeUrl = escapeHtml(item.url || "");
      const safeServiceName = escapeHtml(item.serviceName || "");
      const safeLogin = escapeHtml(item.login || "");
      return `
        <article class="item">
          <p class="item-title">${safeServiceName || safeUrl || "Сервис не указан"}</p>
          ${safeServiceName ? `<p class="meta">${safeUrl}</p>` : ""}
          <p class="meta">Логин: <code>${safeLogin}</code></p>
          ${(item.serviceName || isValidSiteUrl(item.url)) ? "" : "<p class='meta error'>Нужен сервис или URL в формате https://site.com</p>"}
          <div class="row">
            <button data-act="copy-login" data-i="${index}">Копировать логин</button>
            <button data-act="copy-pass" data-i="${index}">Копировать пароль</button>
          </div>
          <div class="row">
            <button data-act="open-url" data-i="${index}">Открыть URL</button>
            <button data-act="autofill" data-i="${index}">Автозаполнить вкладку</button>
          </div>
          <div class="row">
            <button data-act="open-fill" data-i="${index}">Открыть и войти</button>
          </div>
        </article>
      `;
    })
    .join("");
}

function dedupeCredentials(items) {
  const seen = new Set();
  const result = [];
  for (const item of items) {
    const key = `${String(item.serviceName || "").trim().toLowerCase()}\n${String(item.url || "").trim().toLowerCase()}\n${String(item.login || "").trim().toLowerCase()}`;
    if (seen.has(key)) continue;
    seen.add(key);
    result.push(item);
  }
  return result;
}

async function refreshFromRelay() {
  if (refreshInProgress) return;
  refreshInProgress = true;
  try {
    const ping = await fetchJson(`${relayBaseUrl}${REQUEST_PATH}`);
    if (!ping || ping.status !== "ok") {
      throw new Error("relay-bad-response");
    }

    const data = await fetchJson(`${relayBaseUrl}${GET_PATH}?session=${encodeURIComponent(sessionId)}`);
    const nextCredentials = Array.isArray(data)
      ? data.filter((x) => x && x.login && x.password).map((x) => ({
          serviceName: String(x.serviceName || x.service_name || ""),
          url: String(x.url || ""),
          login: String(x.login),
          password: String(x.password)
        }))
      : [];
    credentials = dedupeCredentials(nextCredentials);

    renderList();
    setStatus(`Relay на связи. Записей: ${credentials.length}`, true);
  } catch (error) {
    setStatus(`Ошибка связи с relay: ${error.message}`, false);
  } finally {
    refreshInProgress = false;
  }
}

async function copyText(value) {
  await navigator.clipboard.writeText(value);
  setStatus("Скопировано в буфер обмена", true);
}

function openUrl(value) {
  chrome.runtime.sendMessage({ type: "OPEN_URL", url: value }, (response) => {
    if (!response?.ok) {
      setStatus("Не удалось открыть URL", false);
    }
  });
}

function autofillActiveTab(item) {
  chrome.tabs.query({ active: true, currentWindow: true }, (tabs) => {
    const tab = tabs[0];
    if (!tab?.id) {
      setStatus("Активная вкладка не найдена", false);
      return;
    }

    chrome.tabs.sendMessage(
      tab.id,
      { type: "FILL_CREDENTIALS", payload: { login: item.login, password: item.password } },
      (response) => {
        if (chrome.runtime.lastError) {
          setStatus("Не удалось отправить данные на страницу", false);
          return;
        }

        if (!response?.ok) {
          setStatus("Поля логина/пароля не найдены на странице", false);
          return;
        }

        setStatus("Поля заполнены на активной вкладке", true);
      }
    );
  });
}

function openAndFill(item) {
  return new Promise((resolve) => {
    chrome.runtime.sendMessage(
      {
        type: "OPEN_AND_FILL",
        payload: {
          url: item.url,
          serviceName: item.serviceName,
          login: item.login,
          password: item.password,
          autoSubmit: false
        }
      },
      (response) => {
        if (chrome.runtime.lastError) {
          resolve({ ok: false, error: chrome.runtime.lastError.message });
          return;
        }
        resolve(response || { ok: false, error: "empty-response" });
      }
    );
  });
}

async function loginAll() {
  if (credentials.length === 0 || loginInProgress) return;
  const ready = dedupeCredentials(credentials.filter((item) => item.serviceName || isValidSiteUrl(item.url)));
  if (ready.length === 0) {
    setStatus("Нет записей с названием сервиса или валидным URL. Отправьте данные заново.", false);
    return;
  }
  const signature = ready
    .map((item) => `${item.serviceName}\n${item.url}\n${item.login}`)
    .join("\n---\n");
  const now = Date.now();
  if (signature === lastLoginAllSignature && now - Number(loginAllBtn.dataset.lastClickAt || 0) < 3000) {
    setStatus("Повторный запуск уже выполняется, подождите пару секунд.", false);
    return;
  }
  lastLoginAllSignature = signature;
  loginAllBtn.dataset.lastClickAt = String(now);

  loginInProgress = true;
  loginAllBtn.disabled = true;
  setStatus(`Ищу страницы входа: 0/${ready.length}`, true);

  try {
    let okCount = 0;
    for (let i = 0; i < ready.length; i += 1) {
      const item = ready[i];
      const response = await openAndFill(item);
      if (response?.ok) okCount += 1;
      const suffix = response?.ok ? "" : ` (${response?.error || "unknown"})`;
      setStatus(`Ищу страницы входа: ${i + 1}/${ready.length}. Запущено: ${okCount}${suffix}`, response?.ok !== false);
    }

    setStatus(`Готово. Открыто вкладок для заполнения: ${okCount}/${ready.length}`, okCount > 0);
  } finally {
    loginInProgress = false;
    loginAllBtn.disabled = credentials.filter((item) => item.serviceName || isValidSiteUrl(item.url)).length === 0;
  }
}

credentialsList.addEventListener("click", async (event) => {
  const button = event.target.closest("button");
  if (!button) return;

  const index = Number(button.dataset.i);
  const action = button.dataset.act;
  const item = credentials[index];
  if (!item) return;

  try {
    if (action === "copy-login") await copyText(item.login);
    if (action === "copy-pass") await copyText(item.password);
    if (action === "open-url") openUrl(item.url);
    if (action === "autofill") autofillActiveTab(item);
    if (action === "open-fill") {
      if (!item.serviceName && !isValidSiteUrl(item.url)) {
        setStatus("У этой записи нет сервиса или валидного URL вида https://site.com", false);
        return;
      }
      const response = await openAndFill(item);
      setStatus(response?.ok ? "Вкладка открыта, ищу страницу входа и заполняю поля" : `Не удалось открыть: ${response?.error || "unknown"}`, Boolean(response?.ok));
    }
  } catch (error) {
    setStatus("Операция не выполнена", false);
  }
});

document.getElementById("refreshBtn").addEventListener("click", () => {
  refreshFromRelay();
});

loginAllBtn.addEventListener("click", () => {
  loginAll();
});

document.getElementById("newSessionBtn").addEventListener("click", () => {
  sessionId = newSessionId();
  credentials = [];
  lastLoginAllSignature = "";
  chrome.storage.local.set({ sessionId }, () => {
    renderQr();
    renderList();
    setStatus("Создана новая сессия", true);
  });
});

chrome.storage.local.get(["relayBaseUrl", "sessionId"], async (result) => {
  relayBaseUrl = await detectRelayBaseUrl(result.relayBaseUrl);
  if (relayBaseUrl !== result.relayBaseUrl) {
    chrome.storage.local.set({ relayBaseUrl });
  }
  sessionId = result.sessionId || newSessionId();
  if (!result.sessionId) {
    chrome.storage.local.set({ sessionId });
  }
  renderQr();
  await refreshFromRelay();
  setInterval(refreshFromRelay, 2000);
});
