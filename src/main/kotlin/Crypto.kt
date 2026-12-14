package com.example

import java.security.SecureRandom
import javax.crypto.Cipher
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec
import java.util.Base64

object NoteCrypto {
    private fun loadKey(): ByteArray {
        // Production path: key is read from OpenBao. AES_KEY env var is a local-dev fallback only.
        val b64 = System.getenv("AES_KEY")
            ?: OpenBao.readSecret("secure-notes", "aes_key")
            ?: error("AES key not available: configure BAO_ADDR + BAO_TOKEN_FILE (OpenBao) or AES_KEY for local dev")
        return Base64.getDecoder().decode(b64.trim()).also { require(it.size == 32) { "AES key must be 32 bytes" } }
    }
    private val secretKey = SecretKeySpec(loadKey(), "AES")

    fun encrypt(plainText: String): String {
        val iv = ByteArray(12).also { SecureRandom().nextBytes(it) }
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, secretKey, GCMParameterSpec(128, iv))
        val encrypted = cipher.doFinal(plainText.toByteArray())
        return Base64.getEncoder().encodeToString(iv + encrypted)
    }

    fun decrypt(cipherText: String): String {
        val data = Base64.getDecoder().decode(cipherText)
        val iv = data.copyOfRange(0, 12)
        val encrypted = data.copyOfRange(12, data.size)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, secretKey, GCMParameterSpec(128, iv))
        return String(cipher.doFinal(encrypted))
    }
}