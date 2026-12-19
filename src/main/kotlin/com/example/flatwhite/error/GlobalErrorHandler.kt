package com.example.flatwhite.error

import org.springframework.http.HttpStatus
import org.springframework.http.ResponseEntity
import org.springframework.web.bind.MethodArgumentNotValidException
import org.springframework.web.bind.annotation.ExceptionHandler
import org.springframework.web.bind.annotation.RestControllerAdvice
import java.time.Instant

/**
 * 전역 예외 처리기.
 *
 * - [UserNotFoundException] -> 404 Not Found
 * - 검증 실패([MethodArgumentNotValidException]) -> 400 Bad Request
 */
@RestControllerAdvice
class GlobalErrorHandler {

    data class ErrorResponse(
        val timestamp: Instant,
        val status: Int,
        val error: String,
        val message: String,
    )

    @ExceptionHandler(UserNotFoundException::class)
    fun handleNotFound(e: UserNotFoundException): ResponseEntity<ErrorResponse> =
        ResponseEntity.status(HttpStatus.NOT_FOUND).body(
            ErrorResponse(Instant.now(), 404, "NOT_FOUND", e.message ?: "사용자를 찾을 수 없습니다")
        )

    @ExceptionHandler(MethodArgumentNotValidException::class)
    fun handleValidation(e: MethodArgumentNotValidException): ResponseEntity<ErrorResponse> {
        val message = e.bindingResult.fieldErrors
            .joinToString("; ") { "${it.field}: ${it.defaultMessage}" }
        return ResponseEntity.status(HttpStatus.BAD_REQUEST).body(
            ErrorResponse(Instant.now(), 400, "BAD_REQUEST", message)
        )
    }
}