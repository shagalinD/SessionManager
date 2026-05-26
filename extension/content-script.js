const LOGIN_SELECTORS = [
  "input[type='email']",
  "input[autocomplete='username']",
  "input[autocomplete='email']",
  "input[name*='email' i]",
  "input[name*='login' i]",
  "input[name*='user' i]",
  "input[id*='email' i]",
  "input[id*='login' i]",
  "input[id*='user' i]",
  "input[placeholder*='email' i]",
  "input[placeholder*='login' i]",
  "input[placeholder*='user' i]",
  "input[type='text']"
];

const PASSWORD_SELECTORS = [
  "input[type='password']",
  "input[autocomplete='current-password']",
  "input[name*='pass' i]",
  "input[id*='pass' i]",
  "input[placeholder*='password' i]"
];

const USERNAME_HINTS = [
  "email",
  "e-mail",
  "login",
  "username",
  "user",
  "phone",
  "телефон",
  "почта",
  "логин"
];

const PASSWORD_HINTS = [
  "password",
  "pass",
  "пароль"
];

const LOGIN_LINK_WORDS = [
  "login",
  "log in",
  "signin",
  "sign in",
  "sign-in",
  "auth",
  "account",
  "войти",
  "вход",
  "личный кабинет",
  "кабинет"
];

const SIGNED_IN_WORDS = [
  "logout",
  "log out",
  "sign out",
  "signout",
  "profile",
  "account",
  "dashboard",
  "settings",
  "my account",
  "выйти",
  "профиль",
  "аккаунт",
  "настройки",
  "личный кабинет"
];

const PASSWORD_LOGIN_WORDS = [
  "password",
  "with password",
  "use password",
  "another way",
  "other way",
  "another method",
  "по паролю",
  "пароль",
  "другой способ",
  "другим способом",
  "подтвердить другим способом",
  "войти другим способом",
  "email",
  "почта",
  "телефон"
];

const QR_HINTS = [
  "qr",
  "qr-code",
  "qrcode",
  "scan",
  "скан",
  "отскан",
  "код",
  "qr-код",
  "qr код"
];

const LOGIN_BUTTON_WORDS = [
  "login",
  "log in",
  "sign in",
  "signin",
  "войти",
  "вход",
  "личный кабинет",
  "кабинет"
];

function isVisible(node) {
  if (!node || node.disabled || node.readOnly) return false;
  const rect = node.getBoundingClientRect();
  const style = window.getComputedStyle(node);
  return rect.width > 0 &&
    rect.height > 0 &&
    style.visibility !== "hidden" &&
    style.display !== "none";
}

function pickField(selectors) {
  for (const selector of selectors) {
    const nodes = Array.from(document.querySelectorAll(selector));
    const node = nodes.find(isVisible);
    if (node) return node;
  }
  return null;
}

function normalizeText(value) {
  return String(value || "").replace(/\s+/g, " ").trim().toLowerCase();
}

function fieldText(field) {
  const labels = [];
  if (field.id) {
    labels.push(...Array.from(document.querySelectorAll(`label[for='${CSS.escape(field.id)}']`)));
  }
  const wrappingLabel = field.closest("label");
  if (wrappingLabel) labels.push(wrappingLabel);

  return normalizeText([
    field.id,
    field.name,
    field.type,
    field.autocomplete,
    field.placeholder,
    field.getAttribute("aria-label"),
    field.getAttribute("data-testid"),
    ...labels.map((label) => label.innerText),
  ].join(" "));
}

function collectPageDetails() {
  const fields = Array.from(document.querySelectorAll("input, textarea"))
    .filter(isVisible)
    .map((element, index) => {
      const text = fieldText(element);
      const form = element.closest("form");
      const type = normalizeText(element.type || element.tagName);
      return {
        element,
        index,
        form,
        text,
        type,
        isPassword: type === "password" || PASSWORD_HINTS.some((hint) => text.includes(hint)),
        isUsernameLike:
          ["email", "text", "tel", "search", ""].includes(type) ||
          USERNAME_HINTS.some((hint) => text.includes(hint)),
        usernameScore: USERNAME_HINTS.reduce(
          (score, hint) => score + (text.includes(hint) ? 10 : 0),
          0
        ),
      };
    });

  return {
    url: window.location.href,
    forms: Array.from(document.querySelectorAll("form")),
    fields,
  };
}

function pickLoginTargetsFromDetails(details) {
  const passwordFields = details.fields.filter((field) => field.isPassword);
  const usernameFields = details.fields.filter((field) => field.isUsernameLike && !field.isPassword);

  if (passwordFields.length === 0) {
    const usernameOnly = usernameFields.sort((a, b) => b.usernameScore - a.usernameScore)[0];
    return {
      usernameField: usernameOnly?.element || null,
      passwordField: null,
      reason: usernameOnly ? "username-only" : "no-fields",
    };
  }

  const passwordField = passwordFields[0];
  const sameFormCandidates = usernameFields.filter((field) =>
    passwordField.form ? field.form === passwordField.form : true
  );
  const beforePassword = sameFormCandidates
    .filter((field) => field.index < passwordField.index)
    .sort((a, b) => {
      const distanceA = passwordField.index - a.index;
      const distanceB = passwordField.index - b.index;
      return (b.usernameScore - a.usernameScore) || (distanceA - distanceB);
    });
  const afterFallback = sameFormCandidates
    .filter((field) => field.index > passwordField.index)
    .sort((a, b) => a.index - b.index);

  return {
    usernameField: beforePassword[0]?.element || afterFallback[0]?.element || null,
    passwordField: passwordField.element,
    reason: "password-nearby-username",
  };
}

function setNativeValue(field, value) {
  const prototype = Object.getPrototypeOf(field);
  const descriptor = Object.getOwnPropertyDescriptor(prototype, "value");
  if (descriptor?.set) {
    descriptor.set.call(field, value);
  } else {
    field.value = value;
  }
  field.dispatchEvent(new Event("input", { bubbles: true }));
  field.dispatchEvent(new Event("change", { bubbles: true }));
}

function wait(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

function waitForFields({ needPassword = true, timeoutMs = 15000 } = {}) {
  return new Promise((resolve) => {
    const startedAt = Date.now();
    let observer = null;
    let timer = null;

    function check() {
      const loginField = pickField(LOGIN_SELECTORS);
      const passField = pickField(PASSWORD_SELECTORS);
      if (loginField && (!needPassword || passField)) {
        cleanup();
        resolve({ loginField, passField });
        return;
      }
      if (Date.now() - startedAt >= timeoutMs) {
        cleanup();
        resolve({ loginField, passField });
      }
    }

    function cleanup() {
      if (observer) observer.disconnect();
      if (timer) clearInterval(timer);
    }

    observer = new MutationObserver(check);
    observer.observe(document.documentElement, {
      childList: true,
      subtree: true,
      attributes: true,
      attributeFilter: ["style", "class", "disabled", "hidden"],
    });
    timer = setInterval(check, 250);
    check();
  });
}

function buttonText(button) {
  return String(button?.innerText || button?.value || button?.ariaLabel || "").trim().toLowerCase();
}

function clickPasswordLoginOption() {
  const candidates = Array.from(document.querySelectorAll(
    "button, a[href], input[type='button'], input[type='submit'], [role='button']"
  ));
  const target = candidates.find((node) => {
    if (!isVisible(node)) return false;
    const href = node.getAttribute?.("href") || "";
    const text = normalizeText(`${buttonText(node)} ${href}`);
    if (/qr|qrcode|код/i.test(text) && !/парол|password|друг/i.test(text)) {
      return false;
    }
    return PASSWORD_LOGIN_WORDS.some((word) => text.includes(word));
  });

  if (!target) return false;
  target.click();
  return true;
}

function pageText() {
  return normalizeText(document.body?.innerText || "");
}

function looksLikeQrLogin() {
  const text = pageText();
  const hasQrText = QR_HINTS.some((hint) => text.includes(hint));
  const hasQrImage = Boolean(document.querySelector(
    "canvas, svg, img[src*='qr' i], img[alt*='qr' i], img[class*='qr' i], [class*='qr' i], [id*='qr' i]"
  ));
  return hasQrText || hasQrImage;
}

function clickLoginEntryPoint() {
  if (hasLoginFields()) return false;
  const candidates = Array.from(document.querySelectorAll(
    "a[href], button, input[type='button'], input[type='submit'], [role='button']"
  ));
  const target = candidates.find((node) => {
    if (!isVisible(node)) return false;
    const href = node.getAttribute?.("href") || "";
    const text = normalizeText(`${buttonText(node)} ${href}`);
    if (/logout|signout|sign-out|register|signup|sign-up|join/i.test(text)) {
      return false;
    }
    return LOGIN_BUTTON_WORDS.some((word) => text.includes(word));
  });

  if (!target) return false;
  target.click();
  return true;
}

async function prepareLoginForm() {
  if (hasLoginFields()) return { clickedLogin: false, switchedFromQr: false };

  const clickedLogin = clickLoginEntryPoint();
  if (clickedLogin) {
    await wait(900);
  }

  let switchedFromQr = false;
  for (let attempt = 0; attempt < 4; attempt += 1) {
    if (pickField(PASSWORD_SELECTORS)) break;
    if (looksLikeQrLogin()) {
      const clickedPasswordOption = clickPasswordLoginOption();
      if (clickedPasswordOption) {
        switchedFromQr = true;
        await wait(900);
      } else {
        break;
      }
    } else {
      const clickedPasswordOption = clickPasswordLoginOption();
      if (!clickedPasswordOption) break;
      switchedFromQr = true;
      await wait(900);
    }
  }

  return { clickedLogin, switchedFromQr };
}

function findActionButton(anchorField, kind = "submit") {
  const form = anchorField?.closest("form");
  if (form) {
    const candidates = Array.from(form.querySelectorAll(
      "button[type='submit'], input[type='submit'], button:not([type]), [role='button']"
    ));
    const button = candidates.find(isVisible);
    if (button && !button.disabled) return button;
  }

  const submitSelectors = [
    "button[type='submit']",
    "input[type='submit']",
    "button[name*='login' i]",
    "button[id*='login' i]",
    "button[class*='login' i]",
    "button[name*='sign' i]",
    "button[id*='sign' i]",
    "button[class*='sign' i]"
  ];
  const nextSelectors = [
    "button[name*='next' i]",
    "button[id*='next' i]",
    "button[class*='next' i]",
    "button[name*='continue' i]",
    "button[id*='continue' i]",
    "button[class*='continue' i]"
  ];

  const selectorButton = pickField(kind === "next" ? nextSelectors : submitSelectors);
  if (selectorButton) return selectorButton;

  const words = kind === "next"
    ? ["next", "continue", "далее", "продолжить"]
    : ["log in", "login", "sign in", "войти"];
  return Array.from(document.querySelectorAll("button, input[type='button'], input[type='submit'], [role='button']"))
    .find((button) => isVisible(button) && words.some((word) => buttonText(button).includes(word))) || null;
}

function clickAction(anchorField, kind) {
  const button = findActionButton(anchorField, kind);
  if (button) {
    button.click();
    return true;
  }

  const form = anchorField?.closest("form");
  if (form?.requestSubmit) {
    form.requestSubmit();
    return true;
  }
  if (form?.submit) {
    form.submit();
    return true;
  }
  return false;
}

function hasLoginFields() {
  return Boolean(pickField(LOGIN_SELECTORS) || pickField(PASSWORD_SELECTORS));
}

function looksSignedIn() {
  if (pickField(PASSWORD_SELECTORS)) return false;
  const candidates = Array.from(document.querySelectorAll("a[href], button, [role='button'], nav, header"));
  const text = normalizeText(candidates.map((node) => {
    const href = node.getAttribute?.("href") || "";
    return `${node.innerText || node.value || node.ariaLabel || ""} ${href}`;
  }).join(" "));
  return SIGNED_IN_WORDS.some((word) => text.includes(word));
}

function scoreLoginUrl(url, text) {
  const haystack = `${url} ${text}`.toLowerCase();
  let score = 0;
  for (const word of LOGIN_LINK_WORDS) {
    if (haystack.includes(word)) score += 10;
  }
  if (/\/(login|signin|sign-in|auth|account)(\/|$|\?)/i.test(url)) score += 20;
  if (/logout|signout|sign-out|register|signup|sign-up|join/i.test(haystack)) score -= 30;
  return score;
}

function findLoginTarget() {
  if (hasLoginFields()) {
    return { ok: true, url: window.location.href, source: "current-page" };
  }
  if (looksSignedIn()) {
    return { ok: false, alreadySignedIn: true, error: "already-signed-in" };
  }

  const candidates = Array.from(document.querySelectorAll("a[href], button, [role='button']"))
    .map((node) => {
      const href = node.getAttribute("href");
      const text = buttonText(node);
      let url = "";
      if (href) {
        try {
          url = new URL(href, window.location.href).href;
        } catch (error) {
          url = "";
        }
      }
      return { node, url, text, score: scoreLoginUrl(url, text) };
    })
    .filter((item) => item.score > 0 && (!item.url || /^https?:\/\//i.test(item.url)))
    .sort((a, b) => b.score - a.score);

  const linkCandidate = candidates.find((item) => item.url);
  if (linkCandidate) {
    return {
      ok: true,
      url: linkCandidate.url,
      source: "page-link",
      text: linkCandidate.text,
    };
  }

  return { ok: false, error: "login-link-not-found" };
}

async function fillCredentials({ login, password, autoSubmit }) {
  const preparation = await prepareLoginForm();

  await waitForFields({ needPassword: false, timeoutMs: 15000 });
  const details = collectPageDetails();
  const targets = pickLoginTargetsFromDetails(details);
  const loginField = targets.usernameField;
  const passField = targets.passwordField;

  if (loginField) {
    loginField.focus();
    setNativeValue(loginField, login || "");
  }

  if (!passField) {
    return {
      ok: Boolean(loginField),
      error: loginField ? "password-field-not-found" : "fields-not-found",
      filledUsername: Boolean(loginField),
      filledPassword: false,
      reason: targets.reason,
      qrDetected: looksLikeQrLogin(),
      ...preparation,
    };
  }

  passField.focus();
  setNativeValue(passField, password || "");

  const submitted = autoSubmit ? clickAction(passField, "submit") : false;
  return {
    ok: true,
    submitted,
    filledUsername: Boolean(loginField),
    filledPassword: true,
    reason: targets.reason,
    qrDetected: false,
    ...preparation,
  };
}

chrome.runtime.onMessage.addListener((message, sender, sendResponse) => {
  if (message?.type === "FIND_LOGIN_TARGET") {
    sendResponse(findLoginTarget());
    return;
  }

  if (message?.type !== "FILL_CREDENTIALS") return;

  const { login, password, autoSubmit = false } = message.payload || {};

  fillCredentials({ login, password, autoSubmit })
    .then(sendResponse)
    .catch((error) => sendResponse({ ok: false, error: String(error?.message || error) }));
  return true;
});
