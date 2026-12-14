package com.example

import io.ktor.server.application.*
import io.ktor.server.auth.*
import io.ktor.server.auth.jwt.*
import io.ktor.server.response.*
import io.ktor.server.request.*
import io.ktor.server.routing.*
import io.ktor.http.*
import kotlinx.serialization.Serializable
import java.util.concurrent.ConcurrentHashMap
import java.util.UUID
import java.util.concurrent.atomic.AtomicLong

@Serializable
data class NoteRequest(val content: String)

@Serializable
data class NoteResponse(val id: String, val content: String)

data class StoredNote(val ownerId: String, val encryptedContent: String)

val notesDb = ConcurrentHashMap<String, StoredNote>()
val requestsTotal = AtomicLong(0)
val startedAtMillis = System.currentTimeMillis()

fun Application.configureRouting() {
    intercept(ApplicationCallPipeline.Setup) { requestsTotal.incrementAndGet() }
    routing {
        // Operational endpoints (Lecture 12). nginx hides them from the outside; Prometheus scrapes them internally.
        get("/health/liveness") { call.respondText("OK") }
        get("/health/readiness") { call.respondText("OK") }
        get("/metrics") {
            val body = buildString {
                append("# TYPE securenotes_http_requests_total counter\n")
                append("securenotes_http_requests_total ${requestsTotal.get()}\n")
                append("# TYPE securenotes_notes_stored gauge\n")
                append("securenotes_notes_stored ${notesDb.size}\n")
                append("# TYPE securenotes_uptime_seconds gauge\n")
                append("securenotes_uptime_seconds ${(System.currentTimeMillis() - startedAtMillis) / 1000}\n")
            }
            call.respondText(body, ContentType.parse("text/plain; version=0.0.4"))
        }
        get("/") {
            call.respondText("SecureNotes API is running")
        }

        authenticate {
            post("/notes") {
                val principal = call.principal<JWTPrincipal>()!!
                val ownerId = principal.payload.subject
                val req = call.receive<NoteRequest>()
                val id = UUID.randomUUID().toString()
                val encrypted = NoteCrypto.encrypt(req.content)
                notesDb[id] = StoredNote(ownerId, encrypted)
                call.respond(HttpStatusCode.Created, NoteResponse(id, req.content))
            }

            get("/notes/{id}") {
                val principal = call.principal<JWTPrincipal>()!!
                val ownerId = principal.payload.subject
                val id = call.parameters["id"]!!
                val note = notesDb[id]
                if (note == null) {
                    call.respond(HttpStatusCode.NotFound)
                    return@get
                }
                if (note.ownerId != ownerId) {
                    call.respond(HttpStatusCode.Forbidden) // IDOR fix
                    return@get
                }
                call.respond(NoteResponse(id, NoteCrypto.decrypt(note.encryptedContent)))
            }
            get("/notes") {
                val principal = call.principal<JWTPrincipal>()!!
                val ownerId = principal.payload.subject
                val myNotes = notesDb.filter { it.value.ownerId == ownerId }
                    .map { (id, note) -> NoteResponse(id, NoteCrypto.decrypt(note.encryptedContent)) }
                call.respond(myNotes)
            }
        }
    }
}