package com.example.flatwhite.user.dto

import jakarta.validation.constraints.Email
import jakarta.validation.constraints.Min
import jakarta.validation.constraints.NotBlank
import jakarta.validation.constraints.Past
import java.time.LocalDate

/**
 * User 생성/수정 요청 바디.
 */
data class UserRequest(
    @field:NotBlank(message = "이름은 필수입니다")
    val name: String,

    @field:NotBlank(message = "이메일은 필수입니다")
    @field:Email(message = "이메일 형식이 올바르지 않습니다")
    val email: String,

    @field:Min(value = 0, message = "나이는 0 이상이어야 합니다")
    val age: Int? = null,

    @field:Past(message = "생일은 과거 날짜여야 합니다")
    val birthday: LocalDate? = null,
)