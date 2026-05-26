const input = document.getElementById("relayBaseUrl");
const status = document.getElementById("status");
const LOCAL_RELAY_INFO_URL = "http://127.0.0.1:8081/api/relay-info";

function normalizeUrl(value) {
  const trimmed = String(value || "").trim();
  if (!/^https?:\/\//i.test(trimmed)) return null;
  try {
    const parsed = new URL(trimmed);
    return parsed.origin;
  } catch (error) {
    return null;
  }
}

chrome.storage.local.get(["relayBaseUrl"], (result) => {
  input.value = result.relayBaseUrl || "http://127.0.0.1:8081";
});

async function detectRelayBaseUrl() {
  const response = await fetch(LOCAL_RELAY_INFO_URL, {
    method: "GET",
    headers: { Accept: "application/json" },
  });
  if (!response.ok) throw new Error(`HTTP ${response.status}`);
  const info = await response.json();
  const normalized = normalizeUrl(info.relayBaseUrl);
  if (!normalized) throw new Error("relay-info вернул некорректный URL");
  return normalized;
}

document.getElementById("saveBtn").addEventListener("click", () => {
  const normalized = normalizeUrl(input.value);
  if (!normalized) {
    status.textContent = "Ошибка: нужен корректный URL в формате http(s)://host:port";
    status.style.color = "#b91c1c";
    return;
  }

  chrome.storage.local.set({ relayBaseUrl: normalized }, () => {
    status.textContent = `Сохранено: ${normalized}`;
    status.style.color = "#166534";
  });
});

document.getElementById("autoBtn").addEventListener("click", async () => {
  try {
    const detected = await detectRelayBaseUrl();
    input.value = detected;
    chrome.storage.local.set({ relayBaseUrl: detected }, () => {
      status.textContent = `Автоматически найдено: ${detected}`;
      status.style.color = "#166534";
    });
  } catch (error) {
    status.textContent = `Не удалось определить автоматически: ${error.message}`;
    status.style.color = "#b91c1c";
  }
});
