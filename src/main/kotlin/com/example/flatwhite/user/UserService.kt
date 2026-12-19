package com.example.flatwhite.user

import com.example.flatwhite.user.dto.UserRequest
import com.example.flatwhite.user.dto.UserResponse
import org.springframework.stereotype.Service

/**
 * User 유스케이스 계층.
 */
@Service
class UserService(private val repository: UserRepository) {

    fun create(request: UserRequest): UserResponse =
        UserResponse.from(repository.save(request.name, request.email, request.age, request.birthday))

    fun findAll(): List<UserResponse> =
        repository.findAll().map(UserResponse::from)

    fun findById(id: Long): UserResponse =
        UserResponse.from(repository.findById(id))

    fun update(id: Long, request: UserRequest): UserResponse =
        UserResponse.from(repository.update(id, request.name, request.email, request.age, request.birthday))

    fun delete(id: Long) = repository.deleteById(id)
}