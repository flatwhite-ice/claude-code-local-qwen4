package com.example.flatwhite.user

import com.example.flatwhite.user.dto.UserRequest
import tools.jackson.databind.ObjectMapper
import org.junit.jupiter.api.BeforeEach
import org.junit.jupiter.api.MethodOrderer
import org.junit.jupiter.api.Order
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.TestMethodOrder
import org.springframework.beans.factory.annotation.Autowired
import org.springframework.boot.test.context.SpringBootTest
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.MockMvc
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder
import org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*
import org.springframework.test.web.servlet.ResultActions
import org.springframework.test.web.servlet.result.MockMvcResultMatchers.*
import org.springframework.test.web.servlet.setup.MockMvcBuilders
import org.springframework.web.context.WebApplicationContext
import java.time.LocalDate

@SpringBootTest
@TestMethodOrder(MethodOrderer.OrderAnnotation::class)
class UserControllerTest {

    @Autowired
    private lateinit var webApplicationContext: WebApplicationContext

    @Autowired
    private lateinit var objectMapper: ObjectMapper

    private lateinit var mockMvc: MockMvc

    @BeforeEach
    fun setUp() {
        mockMvc = MockMvcBuilders.webAppContextSetup(webApplicationContext).build()
    }

    private fun request(
        name: String = "홍길동",
        email: String = "hong@example.com",
        age: Int? = 20,
        birthday: LocalDate? = LocalDate.of(1990, 1, 1),
    ): String =
        objectMapper.writeValueAsString(UserRequest(name, email, age, birthday))

    /**
     * suspend 핸들러는 비동기(DeferredResult)로 처리되므로
     * 명시적인 asyncDispatch가 필요하다.
     */
    private fun asyncPerform(request: MockHttpServletRequestBuilder): ResultActions {
        val mvcResult = mockMvc.perform(request)
            .andExpect(
                org.springframework.test.web.servlet.result.MockMvcResultMatchers
                    .request().asyncStarted()
            )
            .andReturn()
        return mockMvc.perform(asyncDispatch(mvcResult))
    }

    @Test
    @Order(1)
    fun `사용자를 생성하면 201과 Location 헤더를 반환한다`() {
        asyncPerform(
            post("/api/users")
                .contentType(MediaType.APPLICATION_JSON)
                .content(request())
        )
            .andExpect(status().isCreated)
            .andExpect(header().string("Location", org.hamcrest.Matchers.startsWith("/api/users/")))
            .andExpect(jsonPath("$.id").value(1))
            .andExpect(jsonPath("$.name").value("홍길동"))
            .andExpect(jsonPath("$.birthday").value("1990-01-01"))
    }

    @Test
    @Order(2)
    fun `검증에 실패하면 400을 반환한다`() {
        mockMvc.perform(
            post("/api/users")
                .contentType(MediaType.APPLICATION_JSON)
                .content(request(name = "", email = "not-an-email"))
        )
            .andExpect(status().isBadRequest)
            .andExpect(jsonPath("$.status").value(400))
    }

    @Test
    @Order(3)
    fun `사용자 목록을 조회한다`() {
        asyncPerform(get("/api/users"))
            .andExpect(status().isOk)
            .andExpect(jsonPath("$[0].id").exists())
    }

    @Test
    @Order(4)
    fun `사용자를 수정한다`() {
        asyncPerform(
            put("/api/users/1")
                .contentType(MediaType.APPLICATION_JSON)
                .content(request(name = "김철수", email = "kim@example.com", age = 30))
        )
            .andExpect(status().isOk)
            .andExpect(jsonPath("$.name").value("김철수"))
    }

    @Test
    @Order(5)
    fun `사용자를 삭제하면 204를 반환한다`() {
        asyncPerform(delete("/api/users/1"))
            .andExpect(status().isNoContent)
    }

    @Test
    @Order(6)
    fun `없는 사용자를 조회하면 404를 반환한다`() {
        asyncPerform(get("/api/users/999"))
            .andExpect(status().isNotFound)
            .andExpect(jsonPath("$.status").value(404))
    }
}