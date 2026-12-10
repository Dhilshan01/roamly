import { tripSchema, stopSchema, expenseSchema, journalSchema, packingSchema } from './schemas.js';
export const resources = {
  trips: {
    table: 'trips',
    schema: tripSchema,
    parentKey: null,
    orderBy: 'start_date DESC, created_at DESC',
    searchColumns: ['title', 'destination'],
    cascadeTo: ['stops', 'expenses', 'journal_entries', 'packing_items'],
  },
  stops: {
    table: 'stops',
    schema: stopSchema,
    parentKey: 'trip_id',
    orderBy: 'day_no, order_index, start_time NULLS LAST',
    searchColumns: ['title', 'location'],
  },
  expenses: {
    table: 'expenses',
    schema: expenseSchema,
    parentKey: 'trip_id',
    orderBy: 'paid_on DESC, created_at DESC',
    searchColumns: ['note', 'category'],
  },
  journal: {
    table: 'journal_entries',
    schema: journalSchema,
    parentKey: 'trip_id',
    orderBy: 'entry_date DESC',
    searchColumns: ['text'],
  },
  packing: {
    table: 'packing_items',
    schema: packingSchema,
    parentKey: 'trip_id',
    orderBy: 'is_packed, category, name',
    searchColumns: ['name'],
  },
};
