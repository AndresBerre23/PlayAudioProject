package andres.dev.musicnative.ui.viewmodels

import android.content.Context
import android.util.Log
import androidx.credentials.CredentialManager
import androidx.credentials.GetCredentialRequest
import androidx.credentials.exceptions.GetCredentialException
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.google.android.libraries.identity.googleid.GetGoogleIdOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch

class AuthViewModel : ViewModel() {
    private val _isLoggedIn = MutableStateFlow(false)
    val isLoggedIn: StateFlow<Boolean> = _isLoggedIn

    private val _userName = MutableStateFlow<String?>(null)
    val userName: StateFlow<String?> = _userName

    private val _userAvatar = MutableStateFlow<String?>(null)
    val userAvatar: StateFlow<String?> = _userAvatar

    // Lee el Client ID seguro desde las variables de entorno inyectadas por Gradle (.env)
    private val WEB_CLIENT_ID = andres.dev.musicnative.BuildConfig.WEB_CLIENT_ID

    fun signInWithGoogle(context: Context, onLoginRequired: () -> Unit = {}) {
        viewModelScope.launch {
            val credentialManager = CredentialManager.create(context)

            val googleIdOption =
                    GetGoogleIdOption.Builder()
                            .setFilterByAuthorizedAccounts(false)
                            .setServerClientId(WEB_CLIENT_ID)
                            .setAutoSelectEnabled(true)
                            .build()

            val request = GetCredentialRequest.Builder().addCredentialOption(googleIdOption).build()

            try {
                val result = credentialManager.getCredential(context, request)
                val credential = result.credential

                if (credential is GoogleIdTokenCredential) {
                    val idToken = credential.idToken
                    val displayName = credential.displayName
                    val profilePictureUri = credential.profilePictureUri?.toString()

                    Log.d("AuthViewModel", "Google Login Success: Nombre: $displayName")
                    _isLoggedIn.value = true
                    _userName.value = displayName
                    _userAvatar.value = profilePictureUri
                } else {
                    Log.e("AuthViewModel", "Unexpected credential type")
                }
            } catch (e: GetCredentialException) {
                Log.e("AuthViewModel", "Google Sign in failed", e)
                onLoginRequired() // Dispara un listener para mostrar errores si sdeseas
            }
        }
    }
}
