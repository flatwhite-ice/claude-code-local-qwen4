package com.example.flatwhite.user

import com.example.flatwhite.user.dto.UserRequest
import com.example.flatwhite.user.dto.UserResponse
import jakarta.validation.Valid
import org.springframework.http.ResponseEntity
import org.springframework.web.bind.annotation.*
import java.net.URI

/**
 * User CRUD REST 컨트롤러 (코루틴 기반).
 *
 * 모든 핸들러가 `suspend` 함수로, 요청 스레드를 블로킹하지 않고 처리된다.
 *
 * - POST   /api/users      : 생성 (201 Created + Location 헤더)
 * - GET    /api/users      : 전체 조회
 * - GET    /api/users/{id} : 단건 조회
 * - PUT    /api/users/{id} : 수정
 * - DELETE /api/users/{id} : 삭제 (204 No Content)
 */
@RestController
@RequestMapping("/api/users")
class UserController(private val service: UserService) {

    @PostMapping
    suspend fun create(@Valid @RequestBody request: UserRequest): ResponseEntity<UserResponse> {
        val created = service.create(request)
        return ResponseEntity.created(URI.create("/api/users/${created.id}")).body(created)
    }

    @GetMapping
    suspend fun findAll(): ResponseEntity<List<UserResponse>> =
        ResponseEntity.ok(service.findAll())

    @GetMapping("/{id}")
    suspend fun findById(@PathVariable id: Long): ResponseEntity<UserResponse> =
        ResponseEntity.ok(service.findById(id))

    @PutMapping("/{id}")
    suspend fun update(@PathVariable id: Long, @Valid @RequestBody request: UserRequest): ResponseEntity<UserResponse> =
        ResponseEntity.ok(service.update(id, request))

    @DeleteMapping("/{id}")
    suspend fun delete(@PathVariable id: Long): ResponseEntity<Unit> {
        service.delete(id)
        return ResponseEntity.noContent().build()
    }
}