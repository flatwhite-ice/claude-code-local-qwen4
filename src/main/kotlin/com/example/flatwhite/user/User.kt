package com.example.flatwhite.user

import java.time.LocalDate

/**
 * User 도메인 모델. 내부 저장소(HashMap)에 보관되는 엔티티.
 */
data class User(
    val id: Long,
    val name: String,
    val email: String,
    val age: Int? = null,
    val birthday: LocalDate? = null,
)