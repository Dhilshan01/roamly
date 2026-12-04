import { tripSchema, stopSchema, expenseSchema, journalSchema, packingSchema } from './schemas.js';

// One entry per syncable resource. The generic repository and router read this config,
// so adding a new entity is: a migration + a schema + one entry here.
//   table         – database table (fixed strings only, never user input)
//   schema        – zod schema; its keys are the writable columns
//   parentKey     – foreign key to the owning trip (null for trips themselves)
//   orderBy       – default sort for list endpoints
//   searchColumns – columns matched by ?q= on list endpoints
//   cascadeTo     – child tables soft-deleted together with this record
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
