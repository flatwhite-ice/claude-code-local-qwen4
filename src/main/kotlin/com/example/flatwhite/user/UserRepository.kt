package com.example.flatwhite.user

import com.example.flatwhite.error.UserNotFoundException
import org.springframework.stereotype.Repository
import java.time.LocalDate
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicLong

/**
 * 인메모리 저장소.
 *
 * 프로세스가 종료되면 데이터가 사라지는 것을 전제로 한 HashMap 기반 저장소다.
 * 스레드 안전성을 위해 [ConcurrentHashMap]과 [AtomicLong]을 사용한다.
 */
@Repository
class UserRepository {

    private val storage = ConcurrentHashMap<Long, User>()
    private val idGenerator = AtomicLong(0)

    fun save(name: String, email: String, age: Int?, birthday: LocalDate?): User {
        val id = idGenerator.incrementAndGet()
        val user = User(id = id, name = name, email = email, age = age, birthday = birthday)
        storage[id] = user
        return user
    }

    fun findAll(): List<User> = storage.values.sortedBy { it.id }

    fun findById(id: Long): User =
        storage[id] ?: throw UserNotFoundException(id)

    fun update(id: Long, name: String, email: String, age: Int?, birthday: LocalDate?): User {
        if (!storage.containsKey(id)) throw UserNotFoundException(id)
        val updated = User(id = id, name = name, email = email, age = age, birthday = birthday)
        storage[id] = updated
        return updated
    }

    fun deleteById(id: Long) {
        storage.remove(id) ?: throw UserNotFoundException(id)
    }
}