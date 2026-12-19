package com.example.flatwhite.error

/**
 * 지정된 id의 사용자를 찾을 수 없을 때 발생하는 예외.
 */
class UserNotFoundException(id: Long) :
    RuntimeException("사용자를 찾을 수 없습니다: id=$id")