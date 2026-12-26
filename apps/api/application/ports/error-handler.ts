/**
 * ErrorHandler application port interface.
 * 
 * This interface defines the contract for converting errors into HTTP responses
 * following RFC 9457 Problem Details format. Implementations should be provided
 * in feature-specific modules or by the transport layer.
 */

import { type ApiErrorCode } from "../../../../packages/shared/index";
import type { Logger } from "./logger";

export interface ErrorHandler {
  /**
   * Convert an error into a JSON HTTP response with RFC 9457 problem details format.
   * 
   * @param error - The error to convert (ApplicationError or generic Error)
   * @param logger - The application logger for observing errors
   * @returns A Response object with status and RFC 9457-compliant JSON body
   */
  handleServerError(error: Error, logger: Logger): Response;
}
