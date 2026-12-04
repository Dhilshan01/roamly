import { z } from 'zod';

// Field schemas shared by several resources
const isoDate = z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'Use the format YYYY-MM-DD');
const currency = z.string().trim().length(3, 'Use a 3-letter currency code, e.g. LKR').transform((s) => s.toUpperCase());
const lat = z.number().min(-90).max(90).nullable().optional();
const lng = z.number().min(-180).max(180).nullable().optional();
const optionalText = (max) => z.string().trim().max(max).nullable().optional();
const optionalUuid = z.string().uuid().nullable().optional();

export const EXPENSE_CATEGORIES = ['food', 'transport', 'accommodation', 'activities', 'shopping', 'other'];
export const PACKING_CATEGORIES = ['clothes', 'toiletries', 'electronics', 'documents', 'health', 'other'];
export const MOODS = ['amazing', 'good', 'okay', 'tired', 'bad'];

// The keys of each schema are also the writable columns of its table (see resources.config.js).
// The end_date >= start_date rule is enforced by a CHECK constraint in the database,
// because a zod .refine() can't be combined with .partial() for updates.
export const tripSchema = z.object({
  title: z.string().trim().min(1, 'Title is required').max(100),
  destination: z.string().trim().min(1, 'Destination is required').max(100),
  start_date: isoDate,
  end_date: isoDate,
  budget: z.number().min(0, 'Budget cannot be negative'),
  currency: currency.default('LKR'),
  cover_image: z.string().url().nullable().optional(),
});

export const stopSchema = z.object({
  day_no: z.number().int().min(1, 'Day must be 1 or more'),
  title: z.string().trim().min(1, 'Title is required').max(100),
  location: optionalText(200),
  lat,
  lng,
  start_time: z.string().regex(/^([01]\d|2[0-3]):[0-5]\d$/, 'Use the format HH:mm').nullable().optional(),
  notes: optionalText(1000),
  order_index: z.number().int().min(0).default(0),
});

export const expenseSchema = z.object({
  stop_id: optionalUuid,
  amount: z.number().positive('Amount must be greater than 0'),
  currency: currency.default('LKR'),
  category: z.enum(EXPENSE_CATEGORIES),
  paid_on: isoDate,
  note: optionalText(300),
});

export const journalSchema = z.object({
  stop_id: optionalUuid,
  text: z.string().trim().min(1, 'Write something').max(5000),
  mood: z.enum(MOODS).nullable().optional(),
  photo_url: z.string().url().nullable().optional(),
  lat,
  lng,
  entry_date: z.string().datetime({ offset: true }).optional(),
});

export const packingSchema = z.object({
  name: z.string().trim().min(1, 'Name is required').max(100),
  category: z.enum(PACKING_CATEGORIES).default('other'),
  is_packed: z.boolean().default(false),
});
