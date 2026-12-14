import { expect, it } from 'vitest'
import { cn } from './utils'

it('joins class names and skips false values', () => {
  expect(cn('flex', false && 'hidden', 'gap-2')).toBe('flex gap-2')
})
