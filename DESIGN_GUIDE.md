# 🎨 SessionManager Design System Guide

Быстрый старт с единой дизайн-системой SessionManager.

## 📋 Содержание

- [Веб (расширение)](#веб-расширение)
- [Мобиль (Flutter)](#мобиль-flutter)
- [Цветовая система](#цветовая-система)
- [Компоненты](#компоненты)
- [Быстрые ссылки](#быстрые-ссылки)

---

## 🌐 Веб (расширение)

### Подключение дизайн-системы

Добавьте в `<head>` любого HTML файла:

```html
<link rel="stylesheet" href="design-tokens.css">
```

### Используемые файлы

| Файл | Описание |
|------|---------|
| `extension/design-tokens.css` | Главный файл токенов (цвета, spacing, typography) |
| `extension/popup.css` | Специфичные стили для popup |
| `extension/*.html` | Уже обновленные HTML файлы |

### Примеры компонентов

#### Кнопки
```html
<!-- Primary button -->
<button class="btn">Сохранить</button>

<!-- Secondary button -->
<button class="btn btn-secondary">Отмена</button>

<!-- Small button -->
<button class="btn btn-sm">Удалить</button>

<!-- Full width -->
<button class="btn btn-full">Войти везде</button>

<!-- Disabled -->
<button class="btn" disabled>Загрузка...</button>
```

#### Карточки и панели
```html
<section class="panel">
  <h2>Информация</h2>
  <p>Содержание карточки</p>
</section>
```

#### Списки
```html
<ul class="list">
  <li class="list-item">
    <h4 class="list-item-title">example.com</h4>
    <p class="list-item-meta">username@example.com</p>
  </li>
</ul>
```

#### Текстовые утилиты
```html
<p class="text-primary">Основной текст</p>
<p class="text-secondary">Вторичный текст</p>
<p class="text-muted">Приглушённый текст</p>
<p class="text-center">По центру</p>
```

#### Статус-бейджи
```html
<p class="status status-success">✓ Успешно</p>
<p class="status status-error">✕ Ошибка</p>
<p class="status status-warning">! Внимание</p>
```

### CSS переменные (можно использовать в своём CSS)

```css
.my-element {
  /* Цвета */
  background-color: var(--color-surface);
  color: var(--color-text-primary);
  border-color: var(--color-border-default);

  /* Spacing */
  padding: var(--space-md);
  margin: var(--space-lg);
  gap: var(--space-sm);

  /* Typography */
  font-family: var(--font-family-base);
  font-size: var(--font-size-base);
  font-weight: var(--font-weight-semibold);

  /* Decoration */
  border-radius: var(--radius-md);
  box-shadow: var(--shadow-md);
  transition: all var(--transition-base);
}
```

---

## 📱 Мобиль (Flutter)

### Подключение темы

В `main.dart`:

```dart
import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Session Manager',
      theme: AppTheme.light(),
      home: const HomeScreen(),
    );
  }
}
```

### Файлы темы

| Файл | Описание |
|------|---------|
| `mobile/session_manager/lib/core/theme/app_theme.dart` | Полная Material 3 тема |

### Использование цветов в Flutter

```dart
// В виджете с контекстом
final primaryColor = Theme.of(context).colorScheme.primary;
final backgroundColor = Theme.of(context).colorScheme.background;
final textColor = Theme.of(context).textTheme.bodyMedium?.color;

// Или напрямую в стилях
Container(
  color: const Color(0xFF1E293B),  // surface color
  child: Text(
    'Hello',
    style: Theme.of(context).textTheme.headlineSmall,
  ),
)
```

### Компоненты Flutter

#### Кнопки
```dart
// Primary button
ElevatedButton(
  onPressed: () {},
  child: const Text('Action'),
)

// Secondary button
OutlinedButton(
  onPressed: () {},
  child: const Text('Cancel'),
)

// Text button
TextButton(
  onPressed: () {},
  child: const Text('Link'),
)
```

#### Карточки
```dart
Card(
  child: Padding(
    padding: const EdgeInsets.all(16.0),
    child: Column(
      children: [
        Text('Title', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text('Content', style: Theme.of(context).textTheme.bodyMedium),
      ],
    ),
  ),
)
```

---

## 🎨 Цветовая система

### Палитра

```
┌─────────────────────────────────────────────────────────┐
│                  DARK THEME PALETTE                     │
├─────────────────────────────────────────────────────────┤
│ Background    #0F172A (очень тёмный - страница)        │
│ Surface       #1E293B (контент - карточки, панели)     │
│ Surface Sec   #334155 (вторичный слой)                 │
│ Surface Tert  #475569 (третичный слой - hover)         │
│                                                          │
│ Primary       #2563EB (основной синий)                 │
│ Primary Hover #1D4ED8 (при наведении)                  │
│ Primary Active #1E40AF (нажато)                         │
│ Primary Light #3B82F6 (светлый вариант)                │
│                                                          │
│ Text Primary  #F1F5F9 (основной текст - белый)        │
│ Text Secondary #CBD5E1 (вторичный текст)              │
│ Text Tertiary #94A3B8 (третичный текст)                │
│ Text Muted    #64748B (приглушённый текст)            │
│                                                          │
│ Success       #16A34A (зелёный)                        │
│ Warning       #EA580C (оранжевый)                      │
│ Error         #DC2626 (красный)                        │
│ Info          #0EA5E9 (голубой)                        │
└─────────────────────────────────────────────────────────┘
```

### Контраст (WCAG AA)

Все цвета текста и фонов соответствуют стандартам доступности WCAG AA.

---

## 🎯 Компоненты

| Компонент | Веб (HTML/CSS) | Flutter | Статус |
|-----------|---|---|---|
| Кнопки | `.btn`, `.btn-secondary` | ElevatedButton, OutlinedButton | ✅ |
| Карточки | `.panel`, `.card` | Card, Container | ✅ |
| Списки | `.list`, `.list-item` | ListView, ListTile | ✅ |
| Текст | `.text-*` классы | TextTheme | ✅ |
| Статус | `.status .status-*` | Color constants | ✅ |
| Input | Базовые стили | InputDecoration | ✅ |

---

## 📐 Spacing и Typography

### Spacing (8px сетка)
```
xs   = 4px
sm   = 8px
md   = 12px
lg   = 16px
xl   = 24px
2xl  = 32px
```

### Font Sizes
```
xs    = 11px (тег, лейбл)
sm    = 12px (подпись, мета)
base  = 14px (основной текст)
lg    = 16px (большой текст)
xl    = 18px (подзаголовок)
2xl   = 20px (заголовок)
```

### Border Radius
```
sm   = 4px (маленькие элементы)
md   = 8px (кнопки, input)
lg   = 12px (карточки)
xl   = 16px (крупные элементы)
full = 9999px (округлые углы)
```

---

## 🔄 Обновление дизайна

### Если нужно изменить цвет:

1. **Веб**: Отредактируйте переменную в `design-tokens.css`
   ```css
   :root {
     --color-primary: #2563eb; /* здесь */
   }
   ```

2. **Flutter**: Обновите цвет в `app_theme.dart`
   ```dart
   static const Color _primaryColor = Color(0xFF2563EB);
   ```

3. **Тест**: Проверьте обновления на обеих платформах

### Лучшие практики

✅ **Делайте:**
- Используйте CSS переменные / Flutter цвета вместо hardcoded
- Следуйте 8px сетке для spacing
- Используйте готовые классы/компоненты

❌ **Не делайте:**
- Не hardcodируйте цвета (#fff, #000)
- Не используйте произвольные значения spacing
- Не создавайте собственные стили для стандартных компонентов

---

## 📚 Дополнительно

Полную документацию смотрите в:
- **Веб**: `extension/DESIGN_SYSTEM.md`
- **Общее**: `DESIGN_GUIDE.md` (этот файл)

---

## 🔗 Быстрые ссылки

- [Design Tokens CSS](extension/design-tokens.css)
- [Flutter Theme](mobile/session_manager/lib/core/theme/app_theme.dart)
- [Design System Doc](extension/DESIGN_SYSTEM.md)

---

**Last Updated**: May 26, 2026  
**Status**: ✅ Production Ready
