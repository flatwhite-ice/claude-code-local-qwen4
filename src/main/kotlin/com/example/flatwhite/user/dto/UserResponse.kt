package com.example.flatwhite.user.dto

import com.example.flatwhite.user.User
import java.time.LocalDate

/**
 * User 응답 바디.
 */
data class UserResponse(
    val id: Long,
    val name: String,
    val email: String,
    val age: Int? = null,
    val birthday: LocalDate? = null,
) {
    companion object {
        fun from(user: User): UserResponse =
            UserResponse(id = user.id, name = user.name, email = user.email, age = user.age, birthday = user.birthday)
    }
}