package org.turingpath.android

import android.app.Activity
import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import android.util.Log
import android.view.View
import androidx.credentials.CredentialManager
import androidx.credentials.CustomCredential
import androidx.credentials.GetCredentialRequest
import androidx.credentials.exceptions.GetCredentialCancellationException
import com.google.android.gms.games.PlayGames
import com.google.android.gms.games.PlayGamesSdk
import com.google.android.gms.games.achievement.Achievement
import com.google.android.libraries.identity.googleid.GetGoogleIdOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot
import org.json.JSONArray
import org.json.JSONObject
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class TuringAndroidPlugin(godot: Godot) : GodotPlugin(godot) {

    companion object {
        private const val TAG = "TuringAndroid"
        private const val PLUGIN_NAME = "TuringAndroid"
        private const val RC_ACHIEVEMENTS_UI = 9003
        private const val KEYSTORE_PROVIDER = "AndroidKeyStore"
        private const val KEY_ALIAS = "org.turingpath.game.session_aes_v1"
        private const val PREFS_NAME = "org.turingpath.game.secure_store"
        private const val GCM_TAG_BITS = 128
        private const val GCM_IV_BYTES = 12
    }

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    @Volatile
    private var pgsInitialized = false

    override fun getPluginName(): String = PLUGIN_NAME

    override fun getPluginSignals(): MutableSet<SignalInfo> = mutableSetOf(
        SignalInfo("pgs_auth_changed", Boolean::class.javaObjectType),
        SignalInfo("pgs_server_auth_code", String::class.java, String::class.java),
        SignalInfo("pgs_achievements_loaded", String::class.java),
        SignalInfo("google_id_token_result", String::class.java, String::class.java),
    )

    override fun onMainCreate(activity: Activity?): View? {
        if (activity != null && !pgsInitialized) {
            try {
                PlayGamesSdk.initialize(activity.applicationContext)
                pgsInitialized = true
            } catch (t: Throwable) {
                Log.w(TAG, "PlayGamesSdk.initialize failed: ${t.message}")
            }
        }
        return super.onMainCreate(activity)
    }

    override fun onMainDestroy() {
        scope.cancel()
        super.onMainDestroy()
    }

    @UsedByGodot
    fun initialize() {
        val act = activity ?: return
        if (!pgsInitialized) {
            try {
                PlayGamesSdk.initialize(act.applicationContext)
                pgsInitialized = true
            } catch (t: Throwable) {
                Log.w(TAG, "PlayGamesSdk.initialize failed: ${t.message}")
            }
        }
    }

    @UsedByGodot
    fun isAuthenticated() {
        val act = activity ?: run {
            emitSignal("pgs_auth_changed", false)
            return
        }
        runOnUiThread {
            try {
                PlayGames.getGamesSignInClient(act).isAuthenticated.addOnCompleteListener { task ->
                    val authed = task.isSuccessful && task.result?.isAuthenticated == true
                    emitSignal("pgs_auth_changed", authed)
                }
            } catch (t: Throwable) {
                Log.w(TAG, "isAuthenticated failed: ${t.message}")
                emitSignal("pgs_auth_changed", false)
            }
        }
    }

    @UsedByGodot
    fun signIn() {
        val act = activity ?: run {
            emitSignal("pgs_auth_changed", false)
            return
        }
        runOnUiThread {
            try {
                PlayGames.getGamesSignInClient(act).signIn().addOnCompleteListener { task ->
                    val authed = task.isSuccessful && task.result?.isAuthenticated == true
                    emitSignal("pgs_auth_changed", authed)
                }
            } catch (t: Throwable) {
                Log.w(TAG, "signIn failed: ${t.message}")
                emitSignal("pgs_auth_changed", false)
            }
        }
    }

    @UsedByGodot
    fun requestServerSideAccess(serverClientId: String, forceRefreshToken: Boolean) {
        val act = activity
        if (act == null || serverClientId.isBlank()) {
            emitSignal("pgs_server_auth_code", "", "Missing activity or serverClientId.")
            return
        }
        runOnUiThread {
            try {
                PlayGames.getGamesSignInClient(act)
                    .requestServerSideAccess(serverClientId, forceRefreshToken)
                    .addOnCompleteListener { task ->
                        if (task.isSuccessful && !task.result.isNullOrEmpty()) {
                            emitSignal("pgs_server_auth_code", task.result, "")
                        } else {
                            emitSignal(
                                "pgs_server_auth_code",
                                "",
                                task.exception?.message ?: "Server auth code unavailable."
                            )
                        }
                    }
            } catch (t: Throwable) {
                emitSignal("pgs_server_auth_code", "", t.message ?: "requestServerSideAccess error.")
            }
        }
    }

    @UsedByGodot
    fun unlockAchievement(achievementId: String) {
        val act = activity ?: return
        if (achievementId.isBlank()) return
        runOnUiThread {
            try {
                PlayGames.getAchievementsClient(act).unlock(achievementId)
            } catch (t: Throwable) {
                Log.w(TAG, "unlockAchievement($achievementId) failed: ${t.message}")
            }
        }
    }

    @UsedByGodot
    fun setAchievementSteps(achievementId: String, numSteps: Int) {
        val act = activity ?: return
        if (achievementId.isBlank() || numSteps <= 0) return
        runOnUiThread {
            try {
                PlayGames.getAchievementsClient(act).setSteps(achievementId, numSteps)
            } catch (t: Throwable) {
                Log.w(TAG, "setAchievementSteps($achievementId, $numSteps) failed: ${t.message}")
            }
        }
    }

    @UsedByGodot
    fun loadAchievements(forceReload: Boolean) {
        val act = activity ?: run {
            emitSignal("pgs_achievements_loaded", "[]")
            return
        }
        runOnUiThread {
            try {
                PlayGames.getAchievementsClient(act).load(forceReload).addOnCompleteListener { task ->
                    if (!task.isSuccessful) {
                        emitSignal("pgs_achievements_loaded", "[]")
                        return@addOnCompleteListener
                    }
                    val buffer = task.result?.get()
                    val array = JSONArray()
                    try {
                        if (buffer != null) {
                            for (i in 0 until buffer.count) {
                                val ach = buffer.get(i)
                                val obj = JSONObject()
                                obj.put("id", ach.achievementId)
                                obj.put("state", ach.state)
                                obj.put("unlocked", ach.state == Achievement.STATE_UNLOCKED)
                                if (ach.type == Achievement.TYPE_INCREMENTAL) {
                                    obj.put("current_steps", ach.currentSteps)
                                    obj.put("total_steps", ach.totalSteps)
                                }
                                array.put(obj)
                            }
                        }
                    } finally {
                        buffer?.release()
                    }
                    emitSignal("pgs_achievements_loaded", array.toString())
                }
            } catch (t: Throwable) {
                Log.w(TAG, "loadAchievements failed: ${t.message}")
                emitSignal("pgs_achievements_loaded", "[]")
            }
        }
    }

    @UsedByGodot
    fun showAchievements() {
        val act = activity ?: return
        runOnUiThread {
            try {
                PlayGames.getAchievementsClient(act).achievementsIntent.addOnSuccessListener { intent ->
                    try {
                        act.startActivityForResult(intent, RC_ACHIEVEMENTS_UI)
                    } catch (t: Throwable) {
                        Log.w(TAG, "startActivityForResult(achievements) failed: ${t.message}")
                    }
                }
            } catch (t: Throwable) {
                Log.w(TAG, "showAchievements failed: ${t.message}")
            }
        }
    }

    @UsedByGodot
    fun signInWithGoogle(webClientId: String, hashedNonce: String) {
        val act = activity
        if (act == null || webClientId.isBlank()) {
            emitSignal("google_id_token_result", "", "Missing Google Web Client ID.")
            return
        }
        scope.launch {
            try {
                val googleIdOption = GetGoogleIdOption.Builder()
                    .setFilterByAuthorizedAccounts(false)
                    .setServerClientId(webClientId)
                    .setAutoSelectEnabled(false)
                    .apply {
                        if (hashedNonce.isNotBlank()) {
                            setNonce(hashedNonce)
                        }
                    }
                    .build()

                val request = GetCredentialRequest.Builder()
                    .addCredentialOption(googleIdOption)
                    .build()

                val credentialManager = CredentialManager.create(act)
                val result = credentialManager.getCredential(act, request)
                val credential = result.credential
                if (credential is CustomCredential &&
                    credential.type == GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL
                ) {
                    val tokenCred = GoogleIdTokenCredential.createFrom(credential.data)
                    emitSignal("google_id_token_result", tokenCred.idToken, "")
                } else {
                    emitSignal("google_id_token_result", "", "Unexpected credential type.")
                }
            } catch (_: GetCredentialCancellationException) {
                emitSignal("google_id_token_result", "", "Sign-in cancelled.")
            } catch (t: Throwable) {
                Log.w(TAG, "signInWithGoogle failed: ${t.message}")
                emitSignal("google_id_token_result", "", t.message ?: "Google Sign-In failed.")
            }
        }
    }

    @UsedByGodot
    fun writeSecret(key: String, value: String): Boolean {
        val act = activity ?: return false
        if (key.isBlank()) return false
        return try {
            val secretKey = getOrCreateAesKey()
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.ENCRYPT_MODE, secretKey)
            val iv = cipher.iv
            val ciphertext = cipher.doFinal(value.toByteArray(Charsets.UTF_8))
            val combined = ByteArray(iv.size + ciphertext.size)
            System.arraycopy(iv, 0, combined, 0, iv.size)
            System.arraycopy(ciphertext, 0, combined, iv.size, ciphertext.size)
            val encoded = Base64.encodeToString(combined, Base64.NO_WRAP)
            act.applicationContext
                .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(key, encoded)
                .apply()
            true
        } catch (t: Throwable) {
            Log.w(TAG, "writeSecret failed: ${t.message}")
            false
        }
    }

    @UsedByGodot
    fun readSecret(key: String): String {
        val act = activity ?: return ""
        if (key.isBlank()) return ""
        return try {
            val encoded = act.applicationContext
                .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getString(key, null) ?: return ""
            val combined = Base64.decode(encoded, Base64.NO_WRAP)
            if (combined.size <= GCM_IV_BYTES) return ""
            val iv = combined.copyOfRange(0, GCM_IV_BYTES)
            val ciphertext = combined.copyOfRange(GCM_IV_BYTES, combined.size)
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.DECRYPT_MODE, getOrCreateAesKey(), GCMParameterSpec(GCM_TAG_BITS, iv))
            String(cipher.doFinal(ciphertext), Charsets.UTF_8)
        } catch (t: Throwable) {
            Log.w(TAG, "readSecret failed: ${t.message}")
            ""
        }
    }

    @UsedByGodot
    fun deleteSecret(key: String) {
        val act = activity ?: return
        if (key.isBlank()) return
        act.applicationContext
            .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .remove(key)
            .apply()
    }

    private fun getOrCreateAesKey(): SecretKey {
        val keyStore = KeyStore.getInstance(KEYSTORE_PROVIDER).apply { load(null) }
        val existing = keyStore.getKey(KEY_ALIAS, null) as? SecretKey
        if (existing != null) return existing
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE_PROVIDER)
        val spec = KeyGenParameterSpec.Builder(
            KEY_ALIAS,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .build()
        generator.init(spec)
        return generator.generateKey()
    }
}
