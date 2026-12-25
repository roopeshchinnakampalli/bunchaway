package com.roopesh.bunchaway.data

import android.content.Context
import androidx.credentials.CredentialManager
import androidx.credentials.CustomCredential
import androidx.credentials.GetCredentialRequest
import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.credentials.exceptions.NoCredentialException
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import com.roopesh.bunchaway.BuildConfig
import io.github.jan.supabase.auth.auth
import io.github.jan.supabase.auth.providers.Google
import io.github.jan.supabase.auth.providers.builtin.IDToken
import java.security.MessageDigest
import java.util.UUID

/** A problem with wording that can be shown as it is. */
class FriendlyException(message: String) : Exception(message)

/** Google sign-in through Android's Credential Manager, exchanged for a Supabase session. */
object AuthService {
    /** Returns false if the person closed the picker. The picker opens over [activity]. */
    suspend fun signInWithGoogle(activity: Context): Boolean {
        if (BuildConfig.GOOGLE_WEB_CLIENT_ID.isBlank()) throw FriendlyException("Google sign-in isn't set up in this build yet.")

        // Google gets the hash of the nonce. Supabase gets the original and checks that they match.
        val nonce = UUID.randomUUID().toString()
        val hashed = MessageDigest.getInstance("SHA-256").digest(nonce.toByteArray()).joinToString("") { "%02x".format(it) }
        val option = GetSignInWithGoogleOption.Builder(BuildConfig.GOOGLE_WEB_CLIENT_ID).setNonce(hashed).build()

        val credential = try {
            CredentialManager.create(activity)
                .getCredential(activity, GetCredentialRequest.Builder().addCredentialOption(option).build()).credential
        } catch (e: GetCredentialCancellationException) {
            return false
        } catch (e: NoCredentialException) {
            throw FriendlyException("Add a Google account to this phone in Settings, then try again.")
        }
        if (credential !is CustomCredential || credential.type != GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL) {
            throw FriendlyException("Google didn't sign you in. Try again.")
        }
        Backend.client.auth.signInWith(IDToken) {
            idToken = GoogleIdTokenCredential.createFrom(credential.data).idToken
            provider = Google
            this.nonce = nonce
        }
        return true
    }

    /** Debug builds only. Needs anonymous sign-ins switched on in Supabase. */
    suspend fun signInForTesting() = Backend.client.auth.signInAnonymously()

    suspend fun signOut() = Backend.client.auth.signOut()
}
