/**
 * Bounded string utilities for runtime validation.
 * These functions create Zod schemas with explicit min/max constraints,
 * ensuring all strings processed by the system are validated at every boundary.
 */

import { z } from "zod";

export const boundedString = (min: number, max: number) =>
  z.string().trim().min(min).max(max);

export const optionalBoundedString = (min: number, max: number) =>
  z.string().trim().min(min).max(max).optional();
