# SessionManager Architecture

Проект разделён на два независимых направления:

- `mobile/session_manager` — Flutter-приложение.
- `extension` — фронтенд/ресурсы для браузерного расширения.
- `server` — локальный relay API для обмена данными между клиентами.

Правило: файлы, относящиеся к расширению браузера, не размещаются в `mobile/session_manager/lib/core`.
