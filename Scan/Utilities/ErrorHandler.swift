//
//  ErrorHandler.swift
//  Scan
//
//  Created by Claude Code on 2024-12-29.
//  Carried over from GFPriceChecker (MIT), trimmed to the errors Scan has.
//

import Foundation

/// Centralized error handling for Scan
///
/// Provides:
/// - User-friendly error messages
/// - Logging for debugging
/// - Recovery suggestions
@MainActor
final class ErrorHandler {

    // MARK: - Singleton

    static let shared = ErrorHandler()
    private init() {}

    // MARK: - Error Types

    /// Application-specific errors with user-friendly messages
    enum AppError: LocalizedError {
        case exportInsufficientStorage
        case fileAccessDenied

        var errorDescription: String? {
            switch self {
            case .exportInsufficientStorage:
                return "Not enough storage space to save the scan"
            case .fileAccessDenied:
                return "Cannot access file. Please check permissions."
            }
        }

        var recoverySuggestion: String? {
            switch self {
            case .exportInsufficientStorage:
                return "Free up storage space on your iPhone and try again."
            case .fileAccessDenied:
                return "Grant file access permissions in Settings."
            }
        }
    }

    // MARK: - Error Logging

    /// Logs an error for debugging
    ///
    /// - Parameters:
    ///   - error: The error to log
    ///   - context: Additional context about where the error occurred
    func log(_ error: Error, context: String) {
        #if DEBUG
        print("❌ ERROR [\(context)]: \(error.localizedDescription)")
        if let appError = error as? AppError, let suggestion = appError.recoverySuggestion {
            print("💡 SUGGESTION: \(suggestion)")
        }
        #endif
    }

    // MARK: - Error Handling Helpers

    /// Converts a generic error to an AppError if possible
    ///
    /// - Parameter error: The error to convert
    /// - Returns: AppError or the original error
    func convertToAppError(_ error: Error) -> Error {
        if let appError = error as? AppError {
            return appError
        }

        // Convert common error types
        let nsError = error as NSError
        switch nsError.domain {
        case NSCocoaErrorDomain:
            if nsError.code == NSFileWriteOutOfSpaceError {
                return AppError.exportInsufficientStorage
            } else if nsError.code == NSFileReadNoPermissionError {
                return AppError.fileAccessDenied
            }
        default:
            break
        }

        // Return original error if no conversion available
        return error
    }

    /// Creates a user-presentable error message
    ///
    /// - Parameter error: The error to format
    /// - Returns: User-friendly error message
    func userMessage(for error: Error) -> String {
        let convertedError = convertToAppError(error)

        if let appError = convertedError as? AppError {
            var message = appError.localizedDescription
            if let suggestion = appError.recoverySuggestion {
                message += "\n\n\(suggestion)"
            }
            return message
        }

        // Errors that describe themselves, such as OCRError
        if let described = convertedError as? LocalizedError,
           let description = described.errorDescription {
            return description
        }

        // Fallback for unknown errors
        return "An unexpected error occurred. Please try again."
    }
}
