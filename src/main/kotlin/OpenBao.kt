package com.example

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.slf4j.LoggerFactory
import java.io.File
import java.net.URI
import java.net.http.HttpClient
import java.net.http.HttpRequest
import java.net.http.HttpResponse
import java.time.Duration

/**
 * Minimal OpenBao (Vault-compatible) KV v2 client built on the JDK HTTP client.
 * The API never stores the AES key on disk or in its environment: it fetches it
 * from OpenBao at startup using a read-only token (policy `secure-notes-read`).
 */
object OpenBao {
    private val log = LoggerFactory.getLogger("OpenBao")

    fun readSecret(path: String, field: String): String? {
        val addr = System.getenv("BAO_ADDR") ?: return null
        val token = System.getenv("BAO_TOKEN")
            ?: System.getenv("BAO_TOKEN_FILE")?.let { File(it).readText().trim() }
            ?: return null

        val client = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(3)).build()
        val request = HttpRequest.newBuilder(URI("$addr/v1/secret/data/$path"))
            .header("X-Vault-Token", token)
            .timeout(Duration.ofSeconds(5))
            .GET()
            .build()

        repeat(30) { attempt ->
            try {
                val response = client.send(request, HttpResponse.BodyHandlers.ofString())
                if (response.statusCode() == 200) {
                    val data = Json.parseToJsonElement(response.body())
                        .jsonObject["data"]?.jsonObject?.get("data")?.jsonObject
                    return data?.get(field)?.jsonPrimitive?.content
                }
                log.warn("OpenBao answered HTTP {} (attempt {}/30)", response.statusCode(), attempt + 1)
            } catch (e: Exception) {
                log.warn("OpenBao not reachable yet (attempt {}/30): {}", attempt + 1, e.message)
            }
            Thread.sleep(2000)
        }
        return null
    }
}
