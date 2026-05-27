# SessionManager Design System

Единая современная дизайн-система для браузерного расширения и Flutter мобильного приложения.

## 🎨 Визуальные характеристики

- **Тема**: Тёмная (Dark-first)
- **Стиль**: Современный с плавными переходами
- **Основной цвет**: Синий (`#2563EB`)
- **Углы скругления**: 8-12px
- **Тени**: Subtle depth shadows

## 📦 Цветовая палитра

### Primary Colors
- `--color-primary`: #2563EB (основной синий)
- `--color-primary-hover`: #1D4ED8 (при наведении)
- `--color-primary-active`: #1E40AF (активное состояние)
- `--color-primary-light`: #3B82F6 (светлый вариант)

### Status Colors
- `--color-success`: #16A34A (зелёный)
- `--color-warning`: #EA580C (оранжевый)
- `--color-error`: #DC2626 (красный)
- `--color-info`: #0EA5E9 (голубой)

### Background & Surface
- `--color-background`: #0F172A (очень тёмный фон)
- `--color-surface`: #1E293B (основной фон контента)
- `--color-surface-secondary`: #334155 (вторичный слой)
- `--color-surface-tertiary`: #475569 (третичный слой)

### Text Colors
- `--color-text-primary`: #F1F5F9 (основной текст)
- `--color-text-secondary`: #CBD5E1 (вторичный текст)
- `--color-text-tertiary`: #94A3B8 (третичный текст)
- `--color-text-muted`: #64748B (приглушённый текст)

## 🔤 Типография

### Font Stack
```css
-apple-system, BlinkMacSystemFont, "Segoe UI", "Helvetica Neue", Arial, sans-serif
```

### Font Sizes
- `--font-size-xs`: 11px (малый текст)
- `--font-size-sm`: 12px (маленький)
- `--font-size-base`: 14px (основной)
- `--font-size-lg`: 16px (большой)
- `--font-size-xl`: 18px (очень большой)
- `--font-size-2xl`: 20px (заголовок)

### Font Weights
- `--font-weight-regular`: 400
- `--font-weight-medium`: 500
- `--font-weight-semibold`: 600
- `--font-weight-bold`: 700

## 📏 Spacing (8px сетка)

```css
--space-xs: 4px
--space-sm: 8px
--space-md: 12px
--space-lg: 16px
--space-xl: 24px
--space-2xl: 32px
```

## 🎯 Компоненты

### Buttons

#### Primary Button
```html
<button class="btn">Action</button>
```

#### Secondary Button
```html
<button class="btn btn-secondary">Cancel</button>
```

#### Ghost Button
```html
<button class="btn btn-ghost">Link</button>
```

#### Small Button
```html
<button class="btn btn-sm">Small</button>
```

#### Full Width Button
```html
<button class="btn btn-full">Full Width</button>
```

### Cards & Panels

```html
<section class="panel">
  <h2>Card Title</h2>
  <p>Card content</p>
</section>

<section class="card">
  <h3>Another Card</h3>
  <p>With hover effects</p>
</section>
```

### Text Utilities

```html
<p class="text-primary">Primary text</p>
<p class="text-secondary">Secondary text</p>
<p class="text-tertiary">Tertiary text</p>
<p class="text-muted">Muted text</p>

<p class="text-center">Centered text</p>
<p class="text-right">Right-aligned text</p>
```

### Status Badges

```html
<p class="status status-success">Success</p>
<p class="status status-error">Error</p>
<p class="status status-warning">Warning</p>
<p class="status status-info">Info</p>
```

### Lists

```html
<ul class="list">
  <li class="list-item">
    <h4 class="list-item-title">Title</h4>
    <p class="list-item-meta">Meta information</p>
  </li>
</ul>
```

### Code Blocks

```html
<code>const x = 42;</code>
```

## ⚡ Transitions & Animations

All interactive elements use smooth transitions:
- `--transition-fast`: 150ms ease
- `--transition-base`: 200ms ease
- `--transition-slow`: 300ms ease

Respect `prefers-reduced-motion` for accessibility.

## 📱 Flutter Implementation

The Flutter theme is implemented in `mobile/session_manager/lib/core/theme/app_theme.dart`

### Using the Theme

```dart
import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';

void main() {
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: AppTheme.light(),
      // dark: AppTheme.dark(), // for future dark theme switcher
      home: HomeScreen(),
    );
  }
}
```

### Color References in Flutter

```dart
// Using Theme
final primaryColor = Theme.of(context).colorScheme.primary;
final textColor = Theme.of(context).textTheme.bodyMedium?.color;

// Or directly from color constants
final bgColor = Color(0xFF0F172A);
final surfaceColor = Color(0xFF1E293B);
```

## 🌐 Extension Implementation

The extension uses CSS variables defined in `design-tokens.css`.

### Importing Tokens

All HTML files should import the design tokens:

```html
<link rel="stylesheet" href="design-tokens.css">
```

Then use variables in your CSS:

```css
.my-element {
  background-color: var(--color-surface);
  color: var(--color-text-primary);
  border-radius: var(--radius-md);
  padding: var(--space-md);
  transition: all var(--transition-base);
}
```

## ♿ Accessibility

- All colors meet WCAG AA contrast requirements for dark background
- Focus states use 2px outline with primary color
- Respects `prefers-reduced-motion` preference
- Semantic HTML with proper heading hierarchy

## 🔄 Updating the Design System

When updating the design system:

1. **CSS Variables**: Update in `design-tokens.css`
2. **Flutter Theme**: Update in `app_theme.dart` color scheme
3. **HTML**: Re-import design-tokens.css or ensure classes are correct
4. **Testing**: Verify on both platforms and different screen sizes

## 📖 Files

- **Browser Extension**: `/extension/design-tokens.css`
- **Browser Extension**: `/extension/popup.css`
- **Browser Extension**: `/extension/*.html`
- **Flutter**: `/mobile/session_manager/lib/core/theme/app_theme.dart`

## 🎓 Best Practices

1. **Use CSS Variables**: Always use `var(--color-*)` instead of hardcoded colors
2. **Consistent Spacing**: Use spacing tokens (8px grid)
3. **Reusable Classes**: Use `.btn`, `.panel`, `.card` instead of custom styles
4. **Dark Theme**: All new features should follow dark theme conventions
5. **Typography**: Use semantic font size tokens
6. **Transitions**: Use predefined transition times for consistency

---

Last Updated: May 26, 2026
